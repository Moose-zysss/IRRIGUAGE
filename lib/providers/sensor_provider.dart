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

  double soilMoisture1 = 0.0;
  double soilMoisture2 = 0.0;
  double soilMoisture3 = 0.0;
  double humidity = 0.0;
  double temperature = 0.0; // Degrees Celsius.

  // Pump states reported by the gateway in sensors/{deviceId}.

  bool pump1Active = false;
  bool pump2Active = false;
  bool pump3Active = false;

  bool isConnected = false;
  bool _hasEverConnected = false;

  bool get hasEverConnected => _hasEverConnected;

  /// Waiting for a reading from the selected source.
  bool get isLoading => _awaitingFirstData;

  DateTime lastUpdated = DateTime.now();

  // Readings come from Firestore or the local Bluetooth link. Track
  // availability separately so zero remains a valid reading.

  String dataSource = 'none';

  bool sensor1Valid = false;
  bool sensor2Valid = false;
  bool sensor3Valid = false;
  bool humidityValid = false;
  bool temperatureValid = false;
  bool isStale = false;

  bool get isBluetoothSource => dataSource == 'bluetooth';

  /// Whether the dashboard is withholding cached readings because Firestore is
  /// offline.
  bool isOffline = false;
  Timer? _offlineTimer;

  /// Whether the remote source failed to provide usable readings.
  bool remoteNoData = false;

  /// Loading ends when the remote source answers or reports a failure, or when
  /// the first Bluetooth snapshot arrives.
  bool _awaitingFirstData = false;

  /// Allow time for a server response after Firestore sends its initial cached
  /// snapshot.
  static const Duration _offlineGrace = Duration(seconds: 3);

  bool _bleListening = false;

  /// Device watched by the current Firestore subscription.
  String? _remoteDeviceId;
  StreamSubscription<LiveSnapshot>? _bleLiveSub;
  StreamSubscription<List<MoistureRecord>>? _bleHistorySub;
  Timer? _bleFreshTimer;

  // Average moisture across sensors with valid readings.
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

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _firestoreSubscription;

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

  void _onConnectionChanged() {
    final connectionService = ConnectionService();

    final connected = connectionService.isConnected;
    final deviceId = connectionService.connectedDeviceId;

    if (connected && deviceId.isNotEmpty) {
      if (connectionService.connectionMethod == 'bluetooth') {
        _stopFirestoreListener();
        _startBleSource(deviceId);
      } else {
        // Other connection events can arrive while watching the same device.
        // Keep its subscription and readings.
        if (_remoteDeviceId == deviceId && _firestoreSubscription != null) {
          return;
        }
        _stopBleSource(disconnectLink: true);
        _enterRemoteSource();
        _startFirestoreListener(deviceId);
        _remoteDeviceId = deviceId; // Starting the listener clears the previous ID.
      }
    } else {
      // Notify after stopping the listener so the dashboard clears its
      // connection and pump indicators.
      _stopBleSource(disconnectLink: true);
      _stopFirestoreListener();
      dataSource = 'none';
      _awaitingFirstData = false;
      _markAllUnavailable(stale: false);
      notifyListeners();
    }
  }

  // The gateway writes history. This listener reads the current values from
  // sensors/{deviceId}.

  void _startFirestoreListener(String deviceId) {
    _stopFirestoreListener();

    // Defer the history update because creating this provider during a build
    // can notify other widgets.
    Future.microtask(() => historyProvider.setDevice(deviceId));

    final docRef = FirebaseFirestore.instance
        .collection('sensors')
        .doc(deviceId);

    // Include metadata changes so a switch between cache and server triggers an
    // update.
    _firestoreSubscription = docRef
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) {
            if (snapshot.metadata.isFromCache) {
              _offlineTimer ??= Timer(_offlineGrace, _enterOffline);
              if (isOffline) return;
              if (!snapshot.exists) return; // Wait for a server response if the cache is empty.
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

            // A cached snapshot can arrive before the server responds. Keep
            // loading until the server answers or the offline timer expires.
            final endsLoading =
                _awaitingFirstData && !snapshot.metadata.isFromCache;
            if (endsLoading) _awaitingFirstData = false;
            _updateFromSnapshot(data);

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
              // The server confirmed the cached values. Update the loading
              // indicator even if the readings match.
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

  void _stopFirestoreListener() {
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;
    _remoteDeviceId = null;
    _offlineTimer?.cancel();
    _offlineTimer = null;
    isOffline = false;
    remoteNoData = false;

    isConnected = false;

    // Keep the last readings but clear pump states until the device confirms
    // them again.
    pump1Active = false;
    pump2Active = false;
    pump3Active = false;
  }

  // Mark readings unavailable when the document is missing, empty or
  // unreadable.

  void _enterOffline() {
    _offlineTimer = null;
    if (dataSource != 'remote' || _firestoreSubscription == null) return;
    isOffline = true;
    _showNoRemoteData();
  }

  void _showNoRemoteData() {
    _markAllUnavailable(stale: false); // Only Bluetooth readings can be marked stale.
    isConnected = false;
    // The dashboard reports a lost internet connection separately from missing
    // device data.
    remoteNoData = !isOffline;
    _awaitingFirstData = false;
    notifyListeners();
  }

  void _updateFromSnapshot(Map<String, dynamic> data) {
    // Treat missing or invalid fields as unavailable. Zero is a valid reading.
    final raw1 = _parseDoubleOrNull(data['sensor1_moisture']);
    final raw2 = _parseDoubleOrNull(data['sensor2_moisture']);
    final raw3 = _parseDoubleOrNull(data['sensor3_moisture']);
    final rawHum = _parseDoubleOrNull(data['humidity']);
    // Older documents may use a lowercase temperature field.
    final rawTemp = _parseDoubleOrNull(
      data['Temperature'] ?? data['temperature'],
    );

    final newMoisture1 = raw1 ?? 0.0;
    final newMoisture2 = raw2 ?? 0.0;
    final newMoisture3 = raw3 ?? 0.0;
    final newHumidity = rawHum ?? 0.0;
    final newTemperature = rawTemp ?? 0.0;

    // Use the pump states reported by the device.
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

    if (!sensorChanged && !pumpChanged) {
      return;
    }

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

  double? _parseDoubleOrNull(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(value);
    }

    return null;
  }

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

  Future<void> _initNotificationTracker() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      _lastNotificationDate = prefs.getString('lastPumpNotificationDate') ?? '';
    } catch (e) {
      debugPrint('Notification initialization error: $e');
    }
  }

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

  // Test readings affect the display only. Pump states and history come from
  // the gateway.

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

  // Stop the remote listener before accepting Bluetooth readings.

  void _enterRemoteSource() {
    if (dataSource == 'bluetooth') {
      // Clear local readings when switching back to Firestore.
      soilMoisture1 = 0.0;
      soilMoisture2 = 0.0;
      soilMoisture3 = 0.0;
      humidity = 0.0;
      temperature = 0.0;
    }
    dataSource = 'remote';
    // Wait for the first remote snapshot before displaying any values.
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

    // Clear readings when the selected gateway changes.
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
    // Show placeholders while connecting and until the first live snapshot
    // arrives.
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
    // Hide the last readings when the Bluetooth link drops.
    if (!ble.isReady && _hasAnyValidReading) {
      _markAllUnavailable();
      changed = true;
    }
    if (_recomputeBleStale()) changed = true;
    if (changed) notifyListeners();
  }

  /// Whether this update changed [isStale].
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

  @override
  void dispose() {
    _stopBleSource(disconnectLink: false);
    _stopFirestoreListener();

    ConnectionService().removeListener(_onConnectionChanged);

    super.dispose();
  }
}
