// lib/services/ble_gateway_service.dart
//
// Real BLE link to the Irrigauge gateway (flutter_reactive_ble + permission_handler).
// Singleton, like ConnectionService. Owns scan / connect / verify / subscribe /
// reconnect / cleanup. It never touches Firestore.

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';

import '../providers/connection_service.dart';
import '../providers/history_provider.dart' show MoistureRecord;
import 'ble_protocol.dart';

enum BleLinkState {
  idle,
  connecting,
  verifying,
  pairing, // waiting for the user to type the gateway passkey
  ready,
  reconnecting,
  failed,
}

enum BleFailure {
  bluetoothOff,
  permissionDenied,
  scanFailed,
  timeout,
  notAGateway,
  wrongGateway,
  incompatibleProtocol,
  pairingFailed,
  disconnected,
  unknown,
}

class BleException implements Exception {
  final BleFailure kind;
  final String message;

  const BleException(this.kind, this.message);

  @override
  String toString() => message;
}

class BleScanResult {
  final String id; // platform BLE id (MAC on Android, UUID on iOS)
  final String name;
  final int rssi;

  const BleScanResult(this.id, this.name, this.rssi);
}

class BleGatewayService extends ChangeNotifier {
  static final BleGatewayService _instance = BleGatewayService._();

  factory BleGatewayService() => _instance;

  BleGatewayService._();

  // Timeouts / bounds (all retries are bounded).
  static const Duration scanDuration = Duration(seconds: 8);
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration readTimeout = Duration(seconds: 10);
  static const Duration pairingTimeout = Duration(seconds: 60);
  static const Duration quietAfter = Duration(seconds: 25);
  static const Duration historyRefresh = Duration(minutes: 5);
  static const int maxReconnectAttempts = 3;
  static const int maxHistoryRecords = 150;

  final FlutterReactiveBle _ble = FlutterReactiveBle();

  // ---------------------------------------------------------------- state
  BleLinkState _state = BleLinkState.idle;

  BleLinkState get state => _state;

  String? _lastError;

  String? get lastError => _lastError;

  String? _deviceId; // platform id
  String? _gatewayId; // verified, reported by the gateway
  String? get gatewayId => _gatewayId;
  GatewayInfo? _info;

  GatewayInfo? get info => _info;

  LiveSnapshot? _latestLive;

  LiveSnapshot? get latestLive => _latestLive;
  DateTime? _lastLiveAt;

  DateTime? get lastLiveAt => _lastLiveAt;
  GatewaySettings? _latestSettings;

  GatewaySettings? get latestSettings => _latestSettings;
  GatewayStatus? _status;

  GatewayStatus? get status => _status;

  /// True when the link is up but the gateway has not sent data for too long.
  bool get gatewayQuiet =>
      _state == BleLinkState.ready &&
      (_lastLiveAt == null ||
          DateTime.now().difference(_lastLiveAt!) > quietAfter);

  bool get isReady => _state == BleLinkState.ready;

  final _liveCtl = StreamController<LiveSnapshot>.broadcast();
  final _settingsCtl = StreamController<GatewaySettings>.broadcast();
  final _resultCtl = StreamController<CommandResult>.broadcast();
  final _historyCtl = StreamController<List<MoistureRecord>>.broadcast();
  final _histPagesCtl = StreamController<List<int>>.broadcast();

  Stream<LiveSnapshot> get liveStream => _liveCtl.stream;

  Stream<GatewaySettings> get settingsStream => _settingsCtl.stream;

  Stream<CommandResult> get resultStream => _resultCtl.stream;

  Stream<List<MoistureRecord>> get historyStream => _historyCtl.stream;

  StreamSubscription<ConnectionStateUpdate>? _connSub;
  final List<StreamSubscription<List<int>>> _notifySubs = [];
  Timer? _watchdog;
  Timer? _historyTimer;
  int _reqCounter = 0;
  bool _userDisconnect = false;
  bool _reconnecting = false;
  int _generation = 0; // invalidates callbacks of an older connection

  // ---------------------------------------------------------------- helpers
  Uuid _u(String s) => Uuid.parse(s);

  QualifiedCharacteristic _q(String chr) => QualifiedCharacteristic(
    serviceId: _u(BleUuids.service),
    characteristicId: _u(chr),
    deviceId: _deviceId!,
  );

  void _setState(BleLinkState s, {String? error}) {
    _state = s;
    if (error != null) _lastError = error;
    notifyListeners();
  }

  int _nextReqId() {
    _reqCounter = (_reqCounter % 255) + 1; // 1..255, never 0
    return _reqCounter;
  }

  // ---------------------------------------------------------------- readiness
  /// Requests the runtime permissions and checks that Bluetooth is on.
  Future<void> ensureReady() async {
    if (Platform.isAndroid) {
      final scan = await Permission.bluetoothScan.request();
      final connect = await Permission.bluetoothConnect.request();
      // Android <= 11 needs location for scanning; on 12+ it is not declared
      // (maxSdkVersion=30), the request is a harmless no-op there.
      await Permission.locationWhenInUse.request();
      if (!scan.isGranted || !connect.isGranted) {
        throw const BleException(
          BleFailure.permissionDenied,
          'Bluetooth permission denied. Allow "Nearby devices" in the app settings.',
        );
      }
    } else if (Platform.isIOS) {
      final bt = await Permission.bluetooth.request();
      if (!bt.isGranted) {
        throw const BleException(
          BleFailure.permissionDenied,
          'Bluetooth permission denied. Enable it in Settings > Irrigauge.',
        );
      }
    }

    var status = _ble.status;
    if (status == BleStatus.unknown) {
      status = await _ble.statusStream
          .firstWhere((s) => s != BleStatus.unknown)
          .timeout(
            const Duration(seconds: 3),
            onTimeout: () => BleStatus.unknown,
          );
    }
    switch (status) {
      case BleStatus.ready:
        return;
      case BleStatus.poweredOff:
        throw const BleException(
          BleFailure.bluetoothOff,
          'Bluetooth is turned off. Turn it on and try again.',
        );
      case BleStatus.unauthorized:
        throw const BleException(
          BleFailure.permissionDenied,
          'Bluetooth permission is missing.',
        );
      case BleStatus.locationServicesDisabled:
        throw const BleException(
          BleFailure.scanFailed,
          'Turn on Location services (required for Bluetooth scanning on this Android version).',
        );
      case BleStatus.unsupported:
        throw const BleException(
          BleFailure.scanFailed,
          'This device does not support Bluetooth Low Energy.',
        );
      default:
        throw const BleException(
          BleFailure.scanFailed,
          'Bluetooth is not ready.',
        );
    }
  }

  // ---------------------------------------------------------------- scan
  /// Scans for gateways advertising the Irrigauge service. Emits the de-duplicated
  /// list on every change and completes after [scanDuration].
  Stream<List<BleScanResult>> scanForGateways() {
    final found = <String, BleScanResult>{};
    late StreamController<List<BleScanResult>> ctl;
    StreamSubscription<DiscoveredDevice>? sub;
    Timer? timer;

    Future<void> stop() async {
      timer?.cancel();
      await sub?.cancel();
      if (!ctl.isClosed) await ctl.close();
    }

    ctl = StreamController<List<BleScanResult>>(
      onListen: () {
        sub = _ble
            .scanForDevices(
              withServices: [_u(BleUuids.service)],
              scanMode: ScanMode.lowLatency,
              requireLocationServicesEnabled: false,
            )
            .listen(
              (d) {
                final name = d.name.isNotEmpty ? d.name : 'Irrigauge gateway';
                found[d.id] = BleScanResult(d.id, name, d.rssi);
                if (!ctl.isClosed) {
                  final list =
                      found.values.toList()
                        ..sort((a, b) => b.rssi.compareTo(a.rssi));
                  ctl.add(list);
                }
              },
              onError: (Object e) {
                if (!ctl.isClosed) {
                  ctl.addError(
                    BleException(BleFailure.scanFailed, 'Scan failed: $e'),
                  );
                }
                stop();
              },
            );
        timer = Timer(scanDuration, stop);
      },
      onCancel: stop,
    );
    return ctl.stream;
  }

  // ---------------------------------------------------------------- connect
  /// Connects, verifies identity + protocol, pairs, reads the first snapshot.
  /// Throws [BleException]. On success the link is `ready`.
  Future<GatewayInfo> connectAndVerify({
    required String bleDeviceId,
    required String expectedGatewayId,
  }) async {
    await disconnect(); // clean slate, no duplicate subscriptions
    _userDisconnect = false;
    _deviceId = bleDeviceId;
    _lastError = null;
    final gen = ++_generation;
    _setState(BleLinkState.connecting);

    try {
      await _openLink(bleDeviceId, gen);
      _setState(BleLinkState.verifying);
      final info = await _verify(expectedGatewayId, gen);
      _info = info;
      _gatewayId = info.id;
      await _pairAndSubscribe(gen);
      _setState(BleLinkState.ready);
      _startWatchdog();
      _scheduleHistory(immediate: true);
      return info;
    } on BleException catch (e) {
      await _teardown();
      _setState(BleLinkState.failed, error: e.message);
      rethrow;
    } catch (e) {
      await _teardown();
      final ex = BleException(BleFailure.unknown, 'Bluetooth error: $e');
      _setState(BleLinkState.failed, error: ex.message);
      throw ex;
    }
  }

  Future<void> _openLink(String id, int gen) async {
    final connected = Completer<void>();
    await _connSub?.cancel();
    _connSub = _ble
        .connectToDevice(id: id, connectionTimeout: connectTimeout)
        .listen(
          (u) {
            if (gen != _generation) return;
            if (u.connectionState == DeviceConnectionState.connected) {
              if (!connected.isCompleted) connected.complete();
            } else if (u.connectionState ==
                DeviceConnectionState.disconnected) {
              if (!connected.isCompleted) {
                connected.completeError(
                  const BleException(
                    BleFailure.timeout,
                    'Could not connect to the gateway.',
                  ),
                );
              } else {
                _onLinkLost(gen);
              }
            }
          },
          onError: (Object e) {
            if (gen != _generation) return;
            if (!connected.isCompleted) {
              connected.completeError(
                BleException(BleFailure.timeout, 'Connection failed: $e'),
              );
            } else {
              _onLinkLost(gen);
            }
          },
        );

    await connected.future.timeout(
      connectTimeout + const Duration(seconds: 2),
      onTimeout:
          () =>
              throw const BleException(
                BleFailure.timeout,
                'Connection timed out. Move closer to the gateway.',
              ),
    );

    if (Platform.isAndroid) {
      try {
        await _ble.requestMtu(deviceId: id, mtu: 247);
      } catch (e) {
        debugPrint('BLE MTU request failed (continuing): $e');
      }
    }
    await _ble.discoverAllServices(id);
    final services = await _ble.getDiscoveredServices(id);
    final svc = services.where((s) => s.id == _u(BleUuids.service)).toList();
    if (svc.isEmpty) {
      throw const BleException(
        BleFailure.notAGateway,
        'This is not an Irrigauge gateway (service missing).',
      );
    }
    final have = svc.first.characteristics.map((c) => c.id).toSet();
    for (final c in BleUuids.required) {
      if (!have.contains(_u(c))) {
        throw const BleException(
          BleFailure.incompatibleProtocol,
          'Gateway firmware is incompatible (characteristic missing). Update the gateway.',
        );
      }
    }
  }

  Future<GatewayInfo> _verify(String expectedId, int gen) async {
    final raw = await _ble
        .readCharacteristic(_q(BleUuids.devInfo))
        .timeout(
          readTimeout,
          onTimeout:
              () =>
                  throw const BleException(
                    BleFailure.timeout,
                    'The gateway did not answer.',
                  ),
        );
    if (gen != _generation)
      throw const BleException(BleFailure.disconnected, 'Cancelled');
    final GatewayInfo info;
    try {
      info = GatewayInfo.parse(raw);
    } on BleProtocolException catch (e) {
      throw BleException(
        BleFailure.notAGateway,
        'Invalid gateway response: ${e.message}',
      );
    }
    if (info.protocol != BleProto.version) {
      throw BleException(
        BleFailure.incompatibleProtocol,
        'Gateway protocol v${info.protocol} is not supported (app expects v${BleProto.version}).',
      );
    }
    if (info.id.trim().toLowerCase() != expectedId.trim().toLowerCase()) {
      throw BleException(
        BleFailure.wrongGateway,
        'This gateway reports ID "${info.id}", not "$expectedId".',
      );
    }
    return info;
  }

  Future<List<int>> _readSecure(String chr, int gen) async {
    Object? lastErr;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await _ble.readCharacteristic(_q(chr)).timeout(pairingTimeout);
      } catch (e) {
        lastErr = e;
        if (gen != _generation) break;
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    throw BleException(
      BleFailure.pairingFailed,
      'Pairing failed or was cancelled. Enter the gateway passkey when asked. ($lastErr)',
    );
  }

  Future<void> _pairAndSubscribe(int gen) async {
    _setState(BleLinkState.pairing);
    // The first access to an authenticated characteristic makes the OS show the
    // pairing dialog (passkey printed by the gateway on its serial console).
    final settingsRaw = await _readSecure(BleUuids.settings, gen);
    _latestSettings = _parse(() => GatewaySettings.parse(settingsRaw));
    if (_latestSettings != null) _settingsCtl.add(_latestSettings!);

    final statusRaw = await _readSecure(BleUuids.status, gen);
    _status = _parse(() => GatewayStatus.parse(statusRaw));

    // Subscribe BEFORE the first read so no snapshot is missed.
    _subscribe(BleUuids.live, gen, (d) {
      final s = _parse(() => LiveSnapshot.parse(d));
      if (s != null) {
        _latestLive = s;
        _lastLiveAt = DateTime.now();
        _liveCtl.add(s);
        notifyListeners();
      }
    });
    _subscribe(BleUuids.result, gen, (d) {
      final r = _parse(() => CommandResult.parse(d));
      if (r == null) return;
      _resultCtl.add(r);
      if (r.stage == CommandStage.accepted ||
          r.stage == CommandStage.pumpAcked) {
        _refreshSettings(); // reflect the new revision / ack state
      }
    });
    _subscribe(BleUuids.histData, gen, (d) => _histPagesCtl.add(d));

    final liveRaw = await _readSecure(BleUuids.live, gen);
    final live = _parse(() => LiveSnapshot.parse(liveRaw));
    if (live != null) {
      _latestLive = live;
      _lastLiveAt = DateTime.now();
      _liveCtl.add(live);
    }
  }

  T? _parse<T>(T Function() f) {
    try {
      return f();
    } on BleProtocolException catch (e) {
      debugPrint('BLE payload rejected: ${e.message}');
      return null;
    }
  }

  void _subscribe(String chr, int gen, void Function(List<int>) onData) {
    final sub = _ble.subscribeToCharacteristic(_q(chr)).listen((d) {
      if (gen == _generation) onData(d);
    }, onError: (Object e) => debugPrint('BLE notify error ($chr): $e'));
    _notifySubs.add(sub);
  }

  Future<void> _refreshSettings() async {
    if (!isReady) return;
    try {
      final raw = await _ble
          .readCharacteristic(_q(BleUuids.settings))
          .timeout(readTimeout);
      final s = _parse(() => GatewaySettings.parse(raw));
      if (s != null) {
        _latestSettings = s;
        _settingsCtl.add(s);
      }
    } catch (e) {
      debugPrint('BLE settings refresh failed: $e');
    }
  }

  // ---------------------------------------------------------------- watchdog / reconnect
  void _startWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_state == BleLinkState.ready)
        notifyListeners(); // re-evaluates gatewayQuiet
    });
  }

  void _onLinkLost(int gen) {
    if (gen != _generation || _userDisconnect) return;
    if (_state != BleLinkState.ready && _state != BleLinkState.reconnecting)
      return;
    if (_reconnecting) return;
    _reconnect(gen);
  }

  Future<void> _reconnect(int gen) async {
    _reconnecting = true;
    final id = _deviceId;
    final expected = _gatewayId;
    if (id == null || expected == null) {
      _reconnecting = false;
      return;
    }
    _setState(BleLinkState.reconnecting, error: 'Bluetooth link lost');

    // Every attempt opens a NEW generation. Always compare against the latest
    // generation this method created, never against the original [gen]
    // (that made attempts 2 and 3 exit immediately and left the UI stuck on
    // "reconnecting").
    var current = gen;
    for (var attempt = 1; attempt <= maxReconnectAttempts; attempt++) {
      if (_userDisconnect || current != _generation) {
        _reconnecting = false;
        return;
      }
      await Future<void>.delayed(Duration(seconds: 3 * attempt));
      if (_userDisconnect || current != _generation) {
        _reconnecting = false;
        return;
      }
      try {
        await _teardown(keepIdentity: true);
        if (_userDisconnect) {
          _reconnecting = false;
          return;
        }
        current = ++_generation;
        await _openLink(id, current);
        final info = await _verify(expected, current);
        _info = info;
        await _pairAndSubscribe(current);
        _lastError = null;
        _setState(BleLinkState.ready);
        _startWatchdog();
        _scheduleHistory(immediate: true);
        _reconnecting = false;
        return;
      } catch (e) {
        debugPrint('BLE reconnect $attempt/$maxReconnectAttempts failed: $e');
      }
    }

    _reconnecting = false;
    // The user disconnected, or a brand-new connection took over: not ours.
    if (_userDisconnect || current != _generation) return;
    await _teardown();
    _setState(BleLinkState.failed, error: 'Bluetooth connection lost.');
    // The app-level connection is no longer valid.
    ConnectionService().disconnect();
  }

  // ---------------------------------------------------------------- settings command
  /// Writes new threshold/duration. Progress (received, accepted, sent to the
  /// pump node, acknowledged, failed) arrives on [resultStream]. A completed
  /// write only means the gateway received the bytes.
  Future<int> sendSettings({
    required int thresholdPct,
    required int durationS,
  }) async {
    if (!isReady) {
      throw const BleException(
        BleFailure.disconnected,
        'Not connected to the gateway.',
      );
    }
    final id = _nextReqId();
    final bytes = encodeSettingsCommand(
      requestId: id,
      thresholdPct: thresholdPct,
      durationS: durationS,
    );
    try {
      await _ble.writeCharacteristicWithResponse(
        _q(BleUuids.command),
        value: bytes,
      );
    } catch (e) {
      throw BleException(
        BleFailure.disconnected,
        'Could not send settings: $e',
      );
    }
    return id;
  }

  // ---------------------------------------------------------------- history
  void _scheduleHistory({bool immediate = false}) {
    _historyTimer?.cancel();
    Future<void> run() async {
      if (!isReady) return;
      try {
        final recs = await fetchPendingHistory();
        _historyCtl.add(recs);
      } catch (e) {
        debugPrint('BLE history fetch failed: $e');
      }
    }

    if (immediate) run();
    _historyTimer = Timer.periodic(historyRefresh, (_) => run());
  }

  /// Reads the records still waiting in the gateway's upload queue (read-only).
  Future<List<MoistureRecord>> fetchPendingHistory({
    int maxRecords = maxHistoryRecords,
  }) async {
    if (!isReady) {
      throw const BleException(
        BleFailure.disconnected,
        'Not connected to the gateway.',
      );
    }
    final out = <GatewayHistoryRecord>[];
    var offset = 0;
    var stalls = 0;
    while (out.length < maxRecords && stalls < 2) {
      final id = _nextReqId();
      final asm = HistoryAssembler(id);
      final done = Completer<void>();
      final sub = _histPagesCtl.stream.listen((d) {
        try {
          if (asm.add(d) && !done.isCompleted) done.complete();
        } on BleProtocolException catch (e) {
          if (!done.isCompleted) done.completeError(e);
        }
      });
      try {
        await _ble.writeCharacteristicWithResponse(
          _q(BleUuids.histReq),
          value: encodeHistoryRequest(
            requestId: id,
            offset: offset,
            count: BleProto.maxHistoryRequest,
          ),
        );
        await done.future.timeout(const Duration(seconds: 10));
      } on TimeoutException {
        stalls++;
        await sub.cancel();
        continue; // bounded retry of the same page
      } finally {
        await sub.cancel();
      }
      out.addAll(asm.records);
      if (asm.next <= offset || asm.next >= asm.total) break;
      offset = asm.next;
    }
    // De-duplicate by window start (queue can shift between pages).
    final byStart = <int, GatewayHistoryRecord>{};
    for (final r in out) {
      byStart[r.windowStart] = r;
    }
    return byStart.values
        .map(
          (r) => MoistureRecord(
            id: r.windowStart.toString(),
            // same id as the Firestore document
            timestamp: r.windowEnd,
            averageMoisture: r.averageMoisture.toDouble(),
            humidity: r.averageHumidity?.toDouble(),
            temperature: r.averageTemperature,
            pumpActive: r.pumpOn,
          ),
        )
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  }

  // ---------------------------------------------------------------- disconnect
  Future<void> disconnect() async {
    if (_state == BleLinkState.idle && _connSub == null) return;
    _userDisconnect = true;
    _generation++;
    await _teardown();
    _setState(BleLinkState.idle);
  }

  Future<void> _teardown({bool keepIdentity = false}) async {
    _watchdog?.cancel();
    _watchdog = null;
    _historyTimer?.cancel();
    _historyTimer = null;
    for (final s in _notifySubs) {
      await s.cancel();
    }
    _notifySubs.clear();
    await _connSub
        ?.cancel(); // cancelling the stream closes the GATT connection
    _connSub = null;
    if (!keepIdentity) {
      _gatewayId = null;
      _info = null;
      _latestLive = null;
      _lastLiveAt = null;
      _latestSettings = null;
      _status = null;
      _deviceId = null;
    }
  }
}
