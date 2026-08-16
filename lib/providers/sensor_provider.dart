// lib/providers/sensor_provider.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import 'connection_service.dart';
import 'history_provider.dart';
import 'threshold_provider.dart';

class SensorProvider extends ChangeNotifier {
  final ThresholdProvider thresholdProvider;
  final HistoryProvider historyProvider;

  // Sensor values (0-100)
  double soilMoisture1 = 55.0;
  double soilMoisture2 = 52.0;
  double soilMoisture3 = 58.0;
  double humidity = 45.0;

  // Pump states
  bool pump1Active = false;
  bool pump2Active = false;
  bool pump3Active = false;

  double get averageMoisture =>
      (soilMoisture1 + soilMoisture2 + soilMoisture3) / 3;
  DateTime lastUpdated = DateTime.now();

  // Firestore subscription
  StreamSubscription<DocumentSnapshot>? _firestoreSubscription;
  Timer? _timer;
  bool _isSimulationRunning = false;

  // Notification tracking
  String? _lastNotificationDate;
  final NotificationService _notificationService = NotificationService();

  SensorProvider({
    required this.thresholdProvider,
    required this.historyProvider,
  }) {
    // Listen to connection changes to start/stop Firestore listener
    ConnectionService().addListener(_onConnectionChanged);
    _onConnectionChanged();
    _initNotificationTracker();
  }

  // ========== CONNECTION CHANGE HANDLER ==========
  void _onConnectionChanged() {
    final isConnected = ConnectionService().isConnected;
    final deviceId = ConnectionService().connectedDeviceId;

    if (isConnected && deviceId.isNotEmpty) {
      _startFirestoreListener(deviceId);
    } else {
      _stopFirestoreListener();
      _startSimulation();
    }
  }

  // ========== FIRESTORE LISTENER ==========
  void _startFirestoreListener(String deviceId) {
    _stopFirestoreListener();
    _stopSimulation(); // ensure simulation stops when real data arrives

    final docRef = FirebaseFirestore.instance
        .collection('sensors')
        .doc(deviceId);

    _firestoreSubscription = docRef.snapshots().listen(
      (snapshot) {
        if (snapshot.exists) {
          final data = snapshot.data()!;
          final newMoisture1 = (data['sensor1_moisture'] ?? 0).toDouble();
          final newMoisture2 = (data['sensor2_moisture'] ?? 0).toDouble();
          final newMoisture3 = (data['sensor3_moisture'] ?? 0).toDouble();
          final newHumidity = (data['humidity'] ?? 45.0).toDouble();

          // Only update if values changed (avoid duplicate history)
          if (newMoisture1 != soilMoisture1 ||
              newMoisture2 != soilMoisture2 ||
              newMoisture3 != soilMoisture3 ||
              newHumidity != humidity) {
            soilMoisture1 = newMoisture1;
            soilMoisture2 = newMoisture2;
            soilMoisture3 = newMoisture3;
            humidity = newHumidity;

            _updatePumpStates();
            lastUpdated = DateTime.now();
            notifyListeners();
            _addHistoryRecord();
            _checkAndNotifyFirstPumpOfDay();
          }
        }
      },
      onError: (e) {
        print('Firestore listener error: $e');
        // Fallback to simulation on error
        _startSimulation();
      },
    );
  }

  void _stopFirestoreListener() {
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;
  }

  // ========== SIMULATION FALLBACK ==========
  void _startSimulation() {
    if (_isSimulationRunning) return;
    _isSimulationRunning = true;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      final newMoisture1 = _clamp(soilMoisture1 + _randomDelta());
      final newMoisture2 = _clamp(soilMoisture2 + _randomDelta());
      final newMoisture3 = _clamp(soilMoisture3 + _randomDelta());
      final newHumidity = _clamp(
        humidity + _randomDelta(humidityRange: 8.0),
        20,
        80,
      );

      if (newMoisture1 != soilMoisture1 ||
          newMoisture2 != soilMoisture2 ||
          newMoisture3 != soilMoisture3 ||
          newHumidity != humidity) {
        soilMoisture1 = newMoisture1;
        soilMoisture2 = newMoisture2;
        soilMoisture3 = newMoisture3;
        humidity = newHumidity;

        _updatePumpStates();
        lastUpdated = DateTime.now();
        notifyListeners();
        _addHistoryRecord();
        _checkAndNotifyFirstPumpOfDay();
      }
    });
  }

  void _stopSimulation() {
    _timer?.cancel();
    _timer = null;
    _isSimulationRunning = false;
  }

  // ========== COMMON HELPERS ==========
  void _updatePumpStates() {
    final shouldPumpBeActive =
        averageMoisture < thresholdProvider.irrigationThreshold;
    pump1Active = shouldPumpBeActive;
    pump2Active = shouldPumpBeActive;
    pump3Active = shouldPumpBeActive;
  }

  void _addHistoryRecord() {
    final record = MoistureRecord(
      timestamp: DateTime.now(),
      averageMoisture: averageMoisture,
      humidity: humidity,
      pumpActive: pump1Active,
    );
    historyProvider.addRecord(record);
  }

  Future<void> _initNotificationTracker() async {
    final prefs = await SharedPreferences.getInstance();
    _lastNotificationDate = prefs.getString('lastPumpNotificationDate') ?? '';
  }

  Future<void> _checkAndNotifyFirstPumpOfDay() async {
    final anyPumpActive = pump1Active || pump2Active || pump3Active;
    if (!anyPumpActive) return;

    final today = DateTime.now().toLocal().toString().substring(0, 10);
    if (_lastNotificationDate == today) return;

    await _notificationService.showPumpActivationNotification();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastPumpNotificationDate', today);
    _lastNotificationDate = today;
  }

  double _randomDelta({double humidityRange = 4.0}) {
    return (DateTime.now().millisecondsSinceEpoch % 7 - 3).toDouble() *
        (humidityRange / 10);
  }

  double _clamp(double value, [double minVal = 0, double maxVal = 100]) {
    return value.clamp(minVal, maxVal);
  }

  void updateSensorManually(int sensorIndex, double newValue) {
    switch (sensorIndex) {
      case 1:
        soilMoisture1 = _clamp(newValue);
        break;
      case 2:
        soilMoisture2 = _clamp(newValue);
        break;
      case 3:
        soilMoisture3 = _clamp(newValue);
        break;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stopFirestoreListener();
    ConnectionService().removeListener(_onConnectionChanged);
    super.dispose();
  }
}
