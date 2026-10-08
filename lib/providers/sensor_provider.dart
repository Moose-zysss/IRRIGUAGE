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

  // ============================================================
  // SENSOR VALUES
  // ============================================================

  double soilMoisture1 = 0.0;
  double soilMoisture2 = 0.0;
  double soilMoisture3 = 0.0;
  double humidity = 0.0;

  // ============================================================
  // ACTUAL PUMP STATES
  //
  // These are READ FROM:
  // sensors/{deviceId}
  //
  // pump1_active
  // pump2_active
  // pump3_active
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

  DateTime lastUpdated = DateTime.now();

  // ============================================================
  // CALCULATED SENSOR INFORMATION
  // ============================================================

  double get averageMoisture =>
      (soilMoisture1 + soilMoisture2 + soilMoisture3) / 3;

  bool get anyPumpActive =>
      pump1Active || pump2Active || pump3Active;

  // ============================================================
  // FIRESTORE
  // ============================================================

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _firestoreSubscription;

  // ============================================================
  // NOTIFICATION
  // ============================================================

  String? _lastNotificationDate;

  final NotificationService _notificationService =
  NotificationService();

  SensorProvider({
    required this.thresholdProvider,
    required this.historyProvider,
  }) {
    ConnectionService().addListener(
      _onConnectionChanged,
    );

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
      _startFirestoreListener(deviceId);
    } else {
      _stopFirestoreListener();

      if (isConnected) {
        isConnected = false;
        notifyListeners();
      } else {
        isConnected = false;
      }
    }
  }

  // ============================================================
  // FIRESTORE LISTENER
  //
  // READS ONLY SENSOR DATA FROM:
  //
  // sensors/{deviceId}
  //
  // Settings such as duration, thresholdPercentage,
  // and irrigationMode are NOT read here.
  // ============================================================

  void _startFirestoreListener(String deviceId) {
    _stopFirestoreListener();

    final docRef = FirebaseFirestore.instance
        .collection('sensors')
        .doc(deviceId);

    _firestoreSubscription = docRef.snapshots().listen(
          (snapshot) {
        if (!snapshot.exists) {
          debugPrint(
            'Sensor document does not exist: '
                'sensors/$deviceId',
          );

          if (isConnected) {
            isConnected = false;
            notifyListeners();
          }

          return;
        }

        final data = snapshot.data();

        if (data == null) {
          return;
        }

        _updateFromSnapshot(data);

        if (!isConnected) {
          isConnected = true;
          _hasEverConnected = true;
          notifyListeners();
        }
      },
      onError: (error) {
        debugPrint(
          'Firestore sensor listener error: $error',
        );

        _stopFirestoreListener();

        isConnected = false;
        notifyListeners();
      },
    );

    debugPrint(
      'Listening to sensors/$deviceId',
    );
  }

  // ============================================================
  // STOP FIRESTORE LISTENER
  // ============================================================

  void _stopFirestoreListener() {
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;

    isConnected = false;

    // Keep last known sensor values.
    // Pump values are reset because the app no longer has
    // current confirmation of the physical pump state.
    pump1Active = false;
    pump2Active = false;
    pump3Active = false;
  }

  // ============================================================
  // UPDATE SENSOR DATA
  // ============================================================

  void _updateFromSnapshot(Map<String, dynamic> data,) {
    final newMoisture1 =
    _parseDouble(data['sensor1_moisture']);

    final newMoisture2 =
    _parseDouble(data['sensor2_moisture']);

    final newMoisture3 =
    _parseDouble(data['sensor3_moisture']);

    final newHumidity =
    _parseDouble(data['humidity']);

    // ==========================================================
    // ACTUAL PUMP STATUS FROM FIRESTORE
    // ==========================================================
    //
    // Confirmed field:
    //
    // pump1_active
    //
    // Optional:
    //
    // pump2_active
    // pump3_active
    //
    // These are NOT calculated from soil moisture.
    // ==========================================================

    final newPump1 =
    _parseBool(data['pump1_active']);

    final newPump2 =
    _parseBool(data['pump2_active']);

    final newPump3 =
    _parseBool(data['pump3_active']);

    final sensorChanged =
        soilMoisture1 != newMoisture1 ||
            soilMoisture2 != newMoisture2 ||
            soilMoisture3 != newMoisture3 ||
            humidity != newHumidity;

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

    // ==========================================================
    // UPDATE SENSOR VALUES
    // ==========================================================

    soilMoisture1 = newMoisture1;
    soilMoisture2 = newMoisture2;
    soilMoisture3 = newMoisture3;
    humidity = newHumidity;

    // ==========================================================
    // UPDATE ACTUAL PUMP VALUES
    // ==========================================================

    pump1Active = newPump1;
    pump2Active = newPump2;
    pump3Active = newPump3;

    lastUpdated = DateTime.now();

    _hasEverConnected = true;

    // ==========================================================
    // HISTORY
    // ==========================================================

    if (sensorChanged || pumpChanged) {
      _addHistoryRecord();
    }

    // ==========================================================
    // NOTIFICATION
    // ==========================================================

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

  double _parseDouble(dynamic value) {
    if (value == null) {
      return 0.0;
    }

    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(value) ?? 0.0;
    }

    return 0.0;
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
      final normalized =
      value.trim().toLowerCase();

      return normalized == 'true' ||
          normalized == '1' ||
          normalized == 'on' ||
          normalized == 'active' ||
          normalized == 'yes';
    }

    return false;
  }

  // ============================================================
  // HISTORY
  // ============================================================

  void _addHistoryRecord() {
    final record = MoistureRecord(
      timestamp: DateTime.now(),
      averageMoisture: averageMoisture,
      humidity: humidity,
      pumpActive: anyPumpActive,
    );

    historyProvider.addRecord(record);
  }

  // ============================================================
  // NOTIFICATION TRACKER
  // ============================================================

  Future<void> _initNotificationTracker() async {
    try {
      final prefs =
      await SharedPreferences.getInstance();

      _lastNotificationDate =
          prefs.getString(
            'lastPumpNotificationDate',
          ) ??
              '';
    } catch (e) {
      debugPrint(
        'Notification initialization error: $e',
      );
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

    final today =
    DateTime.now()
        .toLocal()
        .toString()
        .substring(0, 10);

    if (_lastNotificationDate == today) {
      return;
    }

    try {
      await _notificationService
          .showPumpActivationNotification();

      final prefs =
      await SharedPreferences.getInstance();

      await prefs.setString(
        'lastPumpNotificationDate',
        today,
      );

      _lastNotificationDate = today;
    } catch (e) {
      debugPrint(
        'Pump notification error: $e',
      );
    }
  }

  // ============================================================
  // MANUAL SENSOR TESTING
  //
  // IMPORTANT:
  // Changing sensor values here does NOT change pump status.
  //
  // Pump status always comes from Firestore.
  // ============================================================

  void updateSensorManually(int sensorIndex,
      double newValue,) {
    final value =
    newValue.clamp(0.0, 100.0);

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

    _addHistoryRecord();
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _stopFirestoreListener();

    ConnectionService().removeListener(
      _onConnectionChanged,
    );

    super.dispose();
  }
}