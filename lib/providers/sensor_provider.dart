// lib/providers/sensor_provider.dart

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/ble_gateway_service.dart';
import '../services/ble_protocol.dart';
import '../services/notification_service.dart';
import 'connection_service.dart';
import 'history_provider.dart';
import 'threshold_provider.dart';

class SensorProvider extends ChangeNotifier {
  final ThresholdProvider thresholdProvider;
  final HistoryProvider historyProvider;

  // ============================================================
  // SENSOR VALUES
  // ============================================================

  double soilMoisture1 = 0.0;
  double soilMoisture2 = 0.0;
  double soilMoisture3 = 0.0;
  double humidity = 0.0;
  double temperature = 0.0; // degrees Celsius

  // ============================================================
  // ACTUAL PUMP STATES
  //
  // READ FROM sensors/{deviceId}:
  // pump1_active, pump2_active, pump3_active
  // ============================================================

  bool pump1Active = false;
  bool pump2Active = false;
  bool pump3Active = false;

  // ============================================================
  // CONNECTION
  // ============================================================

  bool isConnected = false;
  bool _hasEverConnected = false;

  bool get hasEverConnected => _hasEverConnected;

  /// Waiting for the first data from the current source.
  bool get isLoading => _awaitingFirstData;

  DateTime lastUpdated = DateTime.now();

  // ============================================================
  // DATA SOURCE / FRESHNESS
  //
  // 'remote'    = Firestore (a field is valid only once it has been received)
  // 'bluetooth' = local BLE link to the gateway
  // A sensor that is not reporting is invalid (shown as "--"), never a
  // fake 0 %. isStale is only ever true for the Bluetooth source.
  // ============================================================

  String dataSource = 'none';

  // Nothing is valid until a source actually delivers a value.
  bool sensor1Valid = false;
  bool sensor2Valid = false;
  bool sensor3Valid = false;
  bool humidityValid = false;
  bool temperatureValid = false;
  bool isStale = false;

  bool get isBluetoothSource => dataSource == 'bluetooth';

  /// Remote source only: Firestore cannot reach the server (no internet), so
  /// the dashboard shows no data instead of cached values.
  bool isOffline = false;
  Timer? _offlineTimer;

  /// Remote source only: the server IS reachable, but the device is not
  /// delivering usable data (document missing / empty, or listener error).
  /// Drives the "Device disconnected" status bar.
  bool remoteNoData = false;

  /// True from the moment a data source is chosen until it delivers its first
  /// answer: a server reading, "no data" or "offline" (remote), or the first
  /// live snapshot (Bluetooth, which is also true again while the link is
  /// being re-established). Drives the dashboard's skeleton loading. Never
  /// true while no device is connected.
  bool _awaitingFirstData = false;

  /// Firestore must stay on its cache this long before we call it "offline",
  /// so the brief cache-first snapshot at start-up does not flash the banner.
  static const Duration _offlineGrace = Duration(seconds: 3);

  bool _bleListening = false;

  /// Device the Firestore listener is currently attached to (remote source).
  String? _remoteDeviceId;
  StreamSubscription<LiveSnapshot>? _bleLiveSub;
  StreamSubscription<List<MoistureRecord>>? _bleHistorySub;
  Timer? _bleFreshTimer;

  // ============================================================
  // CALCULATED SENSOR INFORMATION
  // ============================================================

  // Average over the sensors that are actually reporting. With the remote
  // source all three are always valid, so this equals the old /3 average.
  double get averageMoisture {
    var sum = 0.0;
    var n = 0;
    if (sensor1Valid) {
      sum += soilMoisture1;
      n++;
    }
    if (sensor2Valid) {
      sum += soilMoisture2;
      n++;
    }
    if (sensor3Valid) {
      sum += soilMoisture3;
      n++;
    }
    return n == 0 ? 0.0 : sum / n;
  }

  bool get anyPumpActive => pump1Active || pump2Active || pump3Active;

  // ============================================================
  // FIRESTORE
  // ============================================================

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _firestoreSubscription;

  // ============================================================
  // NOTIFICATION
  // ============================================================

  String? _lastNotificationDate;

  final NotificationService _notificationService = NotificationService();

  SensorProvider({
    required this.thresholdProvider,
    required this.historyProvider,
  }) {
    ConnectionService().addListener(_onConnectionChanged);

    _initNotificationTracker();

    _onConnectionChanged();
  }

  // ============================================================
  // CONNECTION CHANGE
  // ============================================================

  void _onConnectionChanged() {
    final connectionService = ConnectionService();

    final connected = connectionService.isConnected;
    final deviceId = connectionService.connectedDeviceId;

    if (connected && deviceId.isNotEmpty) {
      if (connectionService.connectionMethod == 'bluetooth') {
        _stopFirestoreListener();
        _startBleSource(deviceId);
      } else {
        // ConnectionService notifies for unrelated reasons too. Without this
        // guard every notification reset the sensors to "--" and re-subscribed.
        if (_remoteDeviceId == deviceId && _firestoreSubscription != null) {
          return;
        }
        _stopBleSource(disconnectLink: true);
        _enterRemoteSource();
        _startFirestoreListener(deviceId);
        _remoteDeviceId = deviceId; // after start: stop() clears it
      }
    } else {
      // _stopFirestoreListener() clears isConnected and the pump flags, so
      // always notify; checking isConnected afterwards would never fire.
      _stopBleSource(disconnectLink: true);
      _stopFirestoreListener();
      // Not connected to a gateway or a remote device: no data to show.
      dataSource = 'none';
      _awaitingFirstData = false;
      _markAllUnavailable(stale: false);
      notifyListeners();
    }
  }

  // ============================================================
  // FIRESTORE LISTENER
  //
  // READS ONLY LIVE SENSOR DATA FROM sensors/{deviceId}.
  // History is NOT written from the app any more: the gateway
  // writes 10-minute averages to history/{deviceId}/records and
  // HistoryProvider reads them.
  // ============================================================

  void _startFirestoreListener(String deviceId) {
    _stopFirestoreListener();

    // Point the history screen at the same device. Deferred: this can run
    // while the widget tree is building (SensorProvider is created lazily),
    // and setDevice() notifies listeners.
    Future.microtask(() => historyProvider.setDevice(deviceId));

    final docRef = FirebaseFirestore.instance
        .collection('sensors')
        .doc(deviceId);

    // Metadata changes tell us when Firestore loses / regains the server.
    _firestoreSubscription = docRef
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) {
            if (snapshot.metadata.isFromCache) {
              // Answered from the on-device cache: the server is not reachable.
              _offlineTimer ??= Timer(_offlineGrace, _enterOffline);
              if (isOffline) return; // never show cached values while offline
              if (!snapshot.exists) return; // empty cache, wait for the server
            } else {
              _offlineTimer?.cancel();
              _offlineTimer = null;
              isOffline = false;
            }

            if (!snapshot.exists) {
              debugPrint('Sensor document does not exist: sensors/$deviceId');
              _showNoRemoteData();
              return;
            }

            final data = snapshot.data();

            if (data == null) {
              _showNoRemoteData();
              return;
            }

            // A cached answer does not end loading: it can arrive within
            // milliseconds and may be stale. Only the server's answer does
            // (or the offline / no-data paths, which clear the flag).
            final endsLoading =
                _awaitingFirstData && !snapshot.metadata.isFromCache;
            if (endsLoading) _awaitingFirstData = false;
            _updateFromSnapshot(data);

            // The server answered; is there anything usable in the document?
            final noData = !_hasAnyValidReading;
            final noDataChanged = remoteNoData != noData;
            remoteNoData = noData;

            if (!isConnected) {
              isConnected = true;
              _hasEverConnected = true;
              notifyListeners();
            } else if (noDataChanged) {
              notifyListeners();
            } else if (endsLoading) {
              // Same data as the cached copy: still tell the dashboard that
              // loading is over.
              notifyListeners();
            }
          },
          onError: (error) {
            debugPrint('Firestore sensor listener error: $error');

            _stopFirestoreListener();
            _showNoRemoteData();
          },
        );

    debugPrint('Listening to sensors/$deviceId');
  }

  // ============================================================
  // STOP FIRESTORE LISTENER
  // ============================================================

  void _stopFirestoreListener() {
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;
    _remoteDeviceId = null;
    _offlineTimer?.cancel();
    _offlineTimer = null;
    isOffline = false;
    remoteNoData = false;

    isConnected = false;

    // Keep last known sensor values.
    // Pump values are reset because the app no longer has
    // current confirmation of the physical pump state.
    pump1Active = false;
    pump2Active = false;
    pump3Active = false;
  }

  // ============================================================
  // NO REMOTE DATA
  //
  // Firestore gave nothing usable (document missing, empty, or the listener
  // failed, e.g. permission denied). Show "--" / "No data" on the dashboard,
  // exactly like the Bluetooth source does, instead of old or zero values.
  // ============================================================

  void _enterOffline() {
    _offlineTimer = null;
    if (dataSource != 'remote' || _firestoreSubscription == null) return;
    isOffline = true;
    _showNoRemoteData();
  }

  void _showNoRemoteData() {
    _markAllUnavailable(stale: false); // isStale is Bluetooth-only
    isConnected = false;
    // Offline is its own status; "no data" means the server was reachable.
    remoteNoData = !isOffline;
    _awaitingFirstData = false;
    notifyListeners();
  }

  // ============================================================
  // UPDATE SENSOR DATA
  // ============================================================

  void _updateFromSnapshot(Map<String, dynamic> data) {
    // A missing / unparsable field is "not reporting" (shown as "--"),
    // never a fake 0 %.
    final raw1 = _parseDoubleOrNull(data['sensor1_moisture']);
    final raw2 = _parseDoubleOrNull(data['sensor2_moisture']);
    final raw3 = _parseDoubleOrNull(data['sensor3_moisture']);
    final rawHum = _parseDoubleOrNull(data['humidity']);
    // Firestore field is "Temperature" (capital T); fall back to lower case.
    final rawTemp = _parseDoubleOrNull(
      data['Temperature'] ?? data['temperature'],
    );

    final newMoisture1 = raw1 ?? 0.0;
    final newMoisture2 = raw2 ?? 0.0;
    final newMoisture3 = raw3 ?? 0.0;
    final newHumidity = rawHum ?? 0.0;
    final newTemperature = rawTemp ?? 0.0;

    // Actual pump status from Firestore (never calculated from moisture).
    final newPump1 = _parseBool(data['pump1_active']);
    final newPump2 = _parseBool(data['pump2_active']);
    final newPump3 = _parseBool(data['pump3_active']);

    final validityChanged =
        sensor1Valid != (raw1 != null) ||
        sensor2Valid != (raw2 != null) ||
        sensor3Valid != (raw3 != null) ||
        humidityValid != (rawHum != null) ||
        temperatureValid != (rawTemp != null);

    final sensorChanged =
        validityChanged ||
        soilMoisture1 != newMoisture1 ||
        soilMoisture2 != newMoisture2 ||
        soilMoisture3 != newMoisture3 ||
        humidity != newHumidity ||
        temperature != newTemperature;

    final pumpChanged =
        pump1Active != newPump1 ||
        pump2Active != newPump2 ||
        pump3Active != newPump3;

    // Nothing changed.
    if (!sensorChanged && !pumpChanged) {
      return;
    }

    // Save previous pump states before updating.
    final previousPump1 = pump1Active;
    final previousPump2 = pump2Active;
    final previousPump3 = pump3Active;

    soilMoisture1 = newMoisture1;
    soilMoisture2 = newMoisture2;
    soilMoisture3 = newMoisture3;
    humidity = newHumidity;
    temperature = newTemperature;
    sensor1Valid = raw1 != null;
    sensor2Valid = raw2 != null;
    sensor3Valid = raw3 != null;
    humidityValid = rawHum != null;
    temperatureValid = rawTemp != null;

    pump1Active = newPump1;
    pump2Active = newPump2;
    pump3Active = newPump3;

    lastUpdated = DateTime.now();

    _hasEverConnected = true;

    if (pumpChanged) {
      _checkPumpNotifications(
        previousPump1: previousPump1,
        previousPump2: previousPump2,
        previousPump3: previousPump3,
      );
    }

    notifyListeners();
  }

  // ============================================================
  // DOUBLE PARSER
  // ============================================================

  double? _parseDoubleOrNull(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(value);
    }

    return null;
  }

  // ============================================================
  // BOOLEAN PARSER
  // ============================================================

  bool _parseBool(dynamic value) {
    if (value == null) {
      return false;
    }

    if (value is bool) {
      return value;
    }

    if (value is num) {
      return value != 0;
    }

    if (value is String) {
      final normalized = value.trim().toLowerCase();

      return normalized == 'true' ||
          normalized == '1' ||
          normalized == 'on' ||
          normalized == 'active' ||
          normalized == 'yes';
    }

    return false;
  }

  // ============================================================
  // NOTIFICATION TRACKER
  // ============================================================

  Future<void> _initNotificationTracker() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      _lastNotificationDate = prefs.getString('lastPumpNotificationDate') ?? '';
    } catch (e) {
      debugPrint('Notification initialization error: $e');
    }
  }

  // ============================================================
  // PUMP NOTIFICATION
  // ============================================================

  Future<void> _checkPumpNotifications({
    required bool previousPump1,
    required bool previousPump2,
    required bool previousPump3,
  }) async {
    final anyPumpJustActivated =
        (!previousPump1 && pump1Active) ||
        (!previousPump2 && pump2Active) ||
        (!previousPump3 && pump3Active);

    if (!anyPumpJustActivated) {
      return;
    }

    final today = DateTime.now().toLocal().toString().substring(0, 10);

    if (_lastNotificationDate == today) {
      return;
    }

    try {
      await _notificationService.showPumpActivationNotification();

      final prefs = await SharedPreferences.getInstance();

      await prefs.setString('lastPumpNotificationDate', today);

      _lastNotificationDate = today;
    } catch (e) {
      debugPrint('Pump notification error: $e');
    }
  }

  // ============================================================
  // MANUAL SENSOR TESTING
  //
  // Changes the on-screen values only. It does not change pump
  // status and does not write history.
  // ============================================================

  void updateSensorManually(int sensorIndex, double newValue) {
    final value = newValue.clamp(0.0, 100.0);

    switch (sensorIndex) {
      case 1:
        soilMoisture1 = value;
        break;

      case 2:
        soilMoisture2 = value;
        break;

      case 3:
        soilMoisture3 = value;
        break;

      default:
        return;
    }

    lastUpdated = DateTime.now();

    notifyListeners();
  }

  // ============================================================
  // BLUETOOTH SOURCE
  //
  // Live values come from the gateway over BLE. Firestore is not used while
  // this source is active, so a stale remote document can never overwrite it.
  // ============================================================

  void _enterRemoteSource() {
    if (dataSource == 'bluetooth') {
      // Do not carry one gateway's readings into the remote view.
      soilMoisture1 = 0.0;
      soilMoisture2 = 0.0;
      soilMoisture3 = 0.0;
      humidity = 0.0;
      temperature = 0.0;
    }
    dataSource = 'remote';
    // Invalid until the first Firestore snapshot arrives, so the UI shows
    // "--" instead of 0 %.
    sensor1Valid = false;
    sensor2Valid = false;
    sensor3Valid = false;
    humidityValid = false;
    temperatureValid = false;
    isStale = false;
    remoteNoData = false;
    _awaitingFirstData = true;
  }

  bool get _hasAnyValidReading =>
      sensor1Valid ||
      sensor2Valid ||
      sensor3Valid ||
      humidityValid ||
      temperatureValid;

  void _markAllUnavailable({bool stale = true}) {
    soilMoisture1 = 0.0;
    soilMoisture2 = 0.0;
    soilMoisture3 = 0.0;
    humidity = 0.0;
    temperature = 0.0;
    sensor1Valid = false;
    sensor2Valid = false;
    sensor3Valid = false;
    humidityValid = false;
    temperatureValid = false;
    pump1Active = false;
    pump2Active = false;
    pump3Active = false;
    isStale = stale;
  }

  void _startBleSource(String deviceId) {
    _stopBleSource(disconnectLink: false);

    final ble = BleGatewayService();
    dataSource = 'bluetooth';
    _markAllUnavailable();

    // Never show another gateway's data under this device's identity.
    final verified = ble.gatewayId;
    if (verified == null || verified.toLowerCase() != deviceId.toLowerCase()) {
      debugPrint('BLE source rejected: link is not verified for $deviceId');
      isConnected = false;
      _awaitingFirstData = false;
      notifyListeners();
      return;
    }

    _bleListening = true;
    _awaitingFirstData = true;
    Future.microtask(() => historyProvider.setDevice(deviceId));

    ble.addListener(_onBleStateChanged);
    _bleLiveSub = ble.liveStream.listen(_updateFromBle);
    _bleHistorySub = ble.historyStream.listen(historyProvider.setBleRecords);
    _bleFreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _onBleStateChanged(),
    );

    isConnected = ble.isReady;
    final live = ble.latestLive;
    if (live != null) {
      _updateFromBle(live);
    } else {
      notifyListeners();
    }
    debugPrint('Using Bluetooth data source for $deviceId');
  }

  void _stopBleSource({required bool disconnectLink}) {
    if (!_bleListening) return;
    _bleListening = false;
    _bleFreshTimer?.cancel();
    _bleFreshTimer = null;
    _bleLiveSub?.cancel();
    _bleLiveSub = null;
    _bleHistorySub?.cancel();
    _bleHistorySub = null;
    final ble = BleGatewayService();
    ble.removeListener(_onBleStateChanged);
    if (disconnectLink) {
      ble.disconnect();
    }
  }

  void _onBleStateChanged() {
    if (!_bleListening) return;
    final ble = BleGatewayService();
    var changed = false;

    if (isConnected != ble.isReady) {
      isConnected = ble.isReady;
      changed = true;
    }
    // Skeleton loading for the Bluetooth source:
    //  - while the link is being (re)established there is nothing to show yet;
    //  - once the link is ready and a live snapshot exists, loading is over;
    //  - if the link is down for good (failed / idle), show "--" instead.
    final linking =
        ble.state == BleLinkState.reconnecting ||
        ble.state == BleLinkState.connecting ||
        ble.state == BleLinkState.verifying ||
        ble.state == BleLinkState.pairing;
    if (linking) {
      if (!_awaitingFirstData) {
        _awaitingFirstData = true;
        changed = true;
      }
    } else if (_awaitingFirstData && (!ble.isReady || ble.latestLive != null)) {
      _awaitingFirstData = false;
      changed = true;
    }
    // Link to the gateway is down: show no data instead of old values.
    if (!ble.isReady && _hasAnyValidReading) {
      _markAllUnavailable();
      changed = true;
    }
    if (_recomputeBleStale()) changed = true;
    if (changed) notifyListeners();
  }

  /// Returns true when [isStale] changed.
  bool _recomputeBleStale() {
    final ble = BleGatewayService();
    final live = ble.latestLive;
    final stale =
        !ble.isReady || ble.gatewayQuiet || live == null || !live.fresh;
    if (stale == isStale) return false;
    isStale = stale;
    return true;
  }

  void _updateFromBle(LiveSnapshot s) {
    final previousPump1 = pump1Active;
    final previousPump2 = pump2Active;
    final previousPump3 = pump3Active;

    soilMoisture1 = (s.moisture1 ?? 0).toDouble();
    soilMoisture2 = (s.moisture2 ?? 0).toDouble();
    soilMoisture3 = (s.moisture3 ?? 0).toDouble();
    humidity = (s.humidity ?? 0).toDouble();
    temperature = s.temperature ?? 0.0;
    sensor1Valid = s.moisture1 != null;
    sensor2Valid = s.moisture2 != null;
    sensor3Valid = s.moisture3 != null;
    humidityValid = s.humidity != null;
    temperatureValid = s.temperature != null;

    pump1Active = s.pump1;
    pump2Active = s.pump2;
    pump3Active = s.pump3;

    final age = s.ageSec;
    if (s.haveData && age != null) {
      lastUpdated = DateTime.now().subtract(Duration(seconds: age));
    }

    _awaitingFirstData = false;
    isConnected = true;
    _hasEverConnected = true;
    _recomputeBleStale();

    final pumpChanged =
        previousPump1 != pump1Active ||
        previousPump2 != pump2Active ||
        previousPump3 != pump3Active;
    if (pumpChanged) {
      _checkPumpNotifications(
        previousPump1: previousPump1,
        previousPump2: previousPump2,
        previousPump3: previousPump3,
      );
    }

    notifyListeners();
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _stopBleSource(disconnectLink: false);
    _stopFirestoreListener();

    ConnectionService().removeListener(_onConnectionChanged);

    super.dispose();
  }
}
