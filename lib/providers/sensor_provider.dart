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

  // Sensor values (0-100) – initialised to 0, will be overwritten by Firestore
  double soilMoisture1 = 0.0;
  double soilMoisture2 = 0.0;
  double soilMoisture3 = 0.0;
  double humidity = 0.0;

  // Pump states
  bool pump1Active = false;
  bool pump2Active = false;
  bool pump3Active = false;

  // Indicates whether we are currently connected to Firestore and receiving data
  bool isConnected = false;

  // Tracks whether we have ever successfully received data (to avoid showing the
  // disconnected dialog on app start before any connection attempt)
  bool _hasEverConnected = false;

  bool get hasEverConnected => _hasEverConnected;

  double get averageMoisture =>
      (soilMoisture1 + soilMoisture2 + soilMoisture3) / 3;
  DateTime lastUpdated = DateTime.now();

  // Firestore subscription
  StreamSubscription<DocumentSnapshot>? _firestoreSubscription;

  // Notification tracking
  String? _lastNotificationDate;
  final NotificationService _notificationService = NotificationService();

  SensorProvider({
    required this.thresholdProvider,
    required this.historyProvider,
  }) {
    // Listen to connection changes
    ConnectionService().addListener(_onConnectionChanged);
    _onConnectionChanged(); // initial check
    _initNotificationTracker();
  }

  // ========== CONNECTION CHANGE HANDLER ==========
  void _onConnectionChanged() {
    final isConnectedNow = ConnectionService().isConnected;
    final deviceId = ConnectionService().connectedDeviceId;

    if (isConnectedNow && deviceId.isNotEmpty) {
      _startFirestoreListener(deviceId);
    } else {
      _stopFirestoreListener();
      // No simulation – just mark as disconnected
      isConnected = false;
      notifyListeners();
    }
  }

  // ========== FIRESTORE LISTENER ==========
  void _startFirestoreListener(String deviceId) {
    _stopFirestoreListener(); // cancel any existing listener

    final docRef = FirebaseFirestore.instance
        .collection('sensors')
        .doc(deviceId);

    // 1) Fetch once to get the last reading immediately (optional)
    docRef
        .get()
        .then((snapshot) {
          if (snapshot.exists) {
            _updateFromSnapshot(snapshot);
          }
        })
        .catchError((e) {
          debugPrint('Initial fetch error: $e');
          // Even if initial fetch fails, the stream may still work – we don't disconnect yet.
        });

    // 2) Listen for real‑time updates
    _firestoreSubscription = docRef.snapshots().listen(
      (snapshot) {
        if (snapshot.exists) {
          _updateFromSnapshot(snapshot);
          // Mark as connected only after receiving at least one valid snapshot
          if (!isConnected) {
            isConnected = true;
            notifyListeners();
          }
        } else {
          // Document doesn't exist – maybe handle this case
          isConnected = false;
          notifyListeners();
        }
      },
      onError: (e) {
        debugPrint('Firestore listener error: $e');
        _stopFirestoreListener();
        isConnected = false;
        notifyListeners();
      },
    );
  }

  void _stopFirestoreListener() {
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;
    isConnected = false;
    // Do NOT clear sensor values – keep the last known ones.
    // Do NOT reset _hasEverConnected – it stays true once set.
  }

  // ========== COMMON UPDATE LOGIC ==========
  void _updateFromSnapshot(DocumentSnapshot snapshot) {
    // Mark that we have successfully received data at least once
    if (!_hasEverConnected) {
      _hasEverConnected = true;
      // No notify needed for this flag alone – UI will react to isConnected.
    }

    final data = snapshot.data() as Map<String, dynamic>;
    final newMoisture1 = (data['sensor1_moisture'] ?? 0).toDouble();
    final newMoisture2 = (data['sensor2_moisture'] ?? 0).toDouble();
    final newMoisture3 = (data['sensor3_moisture'] ?? 0).toDouble();
    final newHumidity = (data['humidity'] ?? 0).toDouble();

    // Avoid duplicate history entries if values haven't changed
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

  // ========== NOTIFICATIONS ==========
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

  // ========== MANUAL OVERRIDE (optional, keep if needed) ==========
  void updateSensorManually(int sensorIndex, double newValue) {
    switch (sensorIndex) {
      case 1:
        soilMoisture1 = newValue.clamp(0, 100);
        break;
      case 2:
        soilMoisture2 = newValue.clamp(0, 100);
        break;
      case 3:
        soilMoisture3 = newValue.clamp(0, 100);
        break;
    }
    _updatePumpStates();
    notifyListeners();
    _addHistoryRecord(); // optional: record manual changes
  }

  @override
  void dispose() {
    _stopFirestoreListener();
    ConnectionService().removeListener(_onConnectionChanged);
    super.dispose();
  }
}
