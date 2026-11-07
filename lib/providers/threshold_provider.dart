import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/pump_limits.dart';
import '../services/ble_gateway_service.dart';
import '../services/ble_protocol.dart';
import 'connection_service.dart';

class CustomPreset {
  final String name;
  final int threshold;
  final int duration;

  CustomPreset({
    required this.name,
    required this.threshold,
    required this.duration,
  });

  Map<String, dynamic> toJson() {
    return {'name': name, 'threshold': threshold, 'duration': duration};
  }

  factory CustomPreset.fromJson(Map<String, dynamic> json) {
    return CustomPreset(
      name: json['name']?.toString() ?? '',
      threshold: (json['threshold'] as num?)?.toInt() ?? 45,
      duration: (json['duration'] as num?)?.toInt() ?? 30,
    );
  }
}

class ThresholdProvider extends ChangeNotifier {

  static const String _irrigationKey = 'irrigation_threshold';

  static const String _pumpDurationKey = 'pump_duration_seconds';

  static const String _irrigationModeKey = 'irrigation_mode';

  static const String _customPresetsKey = 'custom_presets';

  // Firestore collection for settings keyed by device ID.
  static const String settingsCollection = 'thresholds';

  static const String durationField = 'duration';

  static const String thresholdPercentageField = 'thresholdPercentage';

  static const String irrigationModeField = 'irrigationMode';

  static const double defaultThreshold = 45.0;
  static const int defaultDuration = 30;
  static const String defaultMode = 'auto';

  final SharedPreferences _prefs;

  double _irrigationThreshold = defaultThreshold;

  int _pumpDuration = defaultDuration;

  String _irrigationMode = defaultMode;

  List<CustomPreset> _customPresets = [];

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _firestoreSubscription;

  String? _listeningDeviceId;

  // The gateway accepts threshold and duration changes. Irrigation mode is
  // stored by the app.

  StreamSubscription<GatewaySettings>? _bleSettingsSub;
  StreamSubscription<CommandResult>? _bleResultSub;
  CommandResult? _lastCommandResult;
  String? _lastBleError;
  bool _commandInFlight = false;
  Timer? _cmdTimeout; // Release the pending command if the pump never replies.
  Timer? _bleDebounce; // Combine rapid control changes into one transmission.
  static const Duration _cmdTimeoutAfter = Duration(seconds: 45);
  static const Duration _bleDebounceFor = Duration(milliseconds: 400);

  /// Progress of the latest Bluetooth settings command.
  CommandResult? get lastCommandResult => _lastCommandResult;

  /// Error from the last Bluetooth settings command, if any.
  String? get lastBleError => _lastBleError;

  bool get usingBluetooth =>
      ConnectionService().isConnected && ConnectionService().isBluetooth;

  /// Whether settings can be sent to the paired device.
  bool get hasDevice =>
      ConnectionService().isConnected &&
      ConnectionService().connectedDeviceId.isNotEmpty;

  ThresholdProvider(this._prefs) {
    _loadLocalSettings();
    _loadCustomPresets();

    ConnectionService().addListener(_onConnectionChanged);

    _onConnectionChanged();
  }

  void _loadLocalSettings() {
    _irrigationThreshold = _prefs.getDouble(_irrigationKey) ?? defaultThreshold;

    _pumpDuration = _prefs.getInt(_pumpDurationKey) ?? defaultDuration;

    _irrigationMode = _prefs.getString(_irrigationModeKey) ?? defaultMode;

    _irrigationThreshold = _irrigationThreshold.clamp(0.0, 100.0);

    _pumpDuration = _pumpDuration.clamp(PumpLimits.min, PumpLimits.max);

    _irrigationMode = _normalizeMode(_irrigationMode);
  }

  void _loadCustomPresets() {
    final stored = _prefs.getString(_customPresetsKey);

    if (stored == null) {
      _customPresets = [];
      return;
    }

    try {
      final List<dynamic> list = jsonDecode(stored);

      _customPresets =
          list
              .map(
                (item) =>
                    CustomPreset.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList();
    } catch (e) {
      debugPrint('Failed to load custom presets: $e');

      _customPresets = [];
    }
  }

  void _saveCustomPresets() {
    final json = jsonEncode(
      _customPresets.map((preset) => preset.toJson()).toList(),
    );

    _prefs.setString(_customPresetsKey, json);
  }

  double get irrigationThreshold => _irrigationThreshold;

  int get pumpDuration => _pumpDuration;

  String get irrigationMode => _irrigationMode;

  bool get isAutoMode => _irrigationMode == 'auto';

  bool get isManualMode => _irrigationMode == 'manual';

  List<CustomPreset> get customPresets => List.unmodifiable(_customPresets);

  set irrigationThreshold(double value) {
    final clamped = value.clamp(0.0, 100.0);

    if (_irrigationThreshold == clamped) {
      return;
    }

    _irrigationThreshold = clamped;

    _prefs.setDouble(_irrigationKey, _irrigationThreshold);

    notifyListeners();
  }

  set pumpDuration(int value) {
    final clamped = value.clamp(PumpLimits.min, PumpLimits.max);

    if (_pumpDuration == clamped) {
      return;
    }

    _pumpDuration = clamped;

    _prefs.setInt(_pumpDurationKey, _pumpDuration);

    notifyListeners();
  }

  void setIrrigationMode(String mode, {bool syncToFirestore = true}) {
    final normalized = _normalizeMode(mode);

    if (_irrigationMode == normalized) {
      if (syncToFirestore) {
        syncSettingsToFirestore();
      }

      return;
    }

    _irrigationMode = normalized;

    _prefs.setString(_irrigationModeKey, _irrigationMode);

    notifyListeners();

    if (syncToFirestore) {
      syncSettingsToFirestore();
    }
  }

  void toggleIrrigationMode() {
    if (isAutoMode) {
      setIrrigationMode('manual');
    } else {
      setIrrigationMode('auto');
    }
  }

  String _normalizeMode(String mode) {
    final normalized = mode.trim().toLowerCase();

    if (normalized == 'manual') {
      return 'manual';
    }

    return 'auto';
  }

  void _onConnectionChanged() {
    final connection = ConnectionService();

    final connected = connection.isConnected;

    final deviceId = connection.connectedDeviceId;

    if (connected && deviceId.isNotEmpty) {
      if (connection.connectionMethod == 'bluetooth') {
        _stopFirestoreListener();
        _startBleSettings();
      } else {
        _stopBleSettings();
        _startFirestoreListener(deviceId);
      }
    } else {
      _stopBleSettings();
      _stopFirestoreListener();
    }
    // Update the settings screen when the connection changes.
    notifyListeners();
  }

  // Listen for changes to thresholds/{deviceId}.

  void _startFirestoreListener(String deviceId) {
    if (_listeningDeviceId == deviceId && _firestoreSubscription != null) {
      return;
    }

    _stopFirestoreListener();

    _listeningDeviceId = deviceId;

    final docRef = FirebaseFirestore.instance
        .collection(settingsCollection)
        .doc(deviceId);

    _firestoreSubscription = docRef.snapshots().listen(
      (snapshot) {
        if (!snapshot.exists) {
          debugPrint(
            'Threshold document does not exist: '
            '$settingsCollection/$deviceId',
          );
          return;
        }

        final data = snapshot.data();

        if (data == null) {
          return;
        }

        _updateFromFirestore(data);
      },
      onError: (error) {
        debugPrint(
          'Firestore threshold listener error: '
          '$error',
        );
      },
    );

    debugPrint('Listening to $settingsCollection/$deviceId');
  }

  void _updateFromFirestore(Map<String, dynamic> data) {
    bool changed = false;

    if (data.containsKey(thresholdPercentageField)) {
      final value = _parseInt(data[thresholdPercentageField]);

      final clamped = value.clamp(0, 100);

      if (_irrigationThreshold != clamped.toDouble()) {
        _irrigationThreshold = clamped.toDouble();

        _prefs.setDouble(_irrigationKey, _irrigationThreshold);

        changed = true;
      }
    }

    if (data.containsKey(durationField)) {
      final value = _parseInt(data[durationField]);

      final clamped = value.clamp(PumpLimits.min, PumpLimits.max);

      if (_pumpDuration != clamped) {
        _pumpDuration = clamped;

        _prefs.setInt(_pumpDurationKey, _pumpDuration);

        changed = true;
      }
    }

    if (data.containsKey(irrigationModeField)) {
      final mode = _normalizeMode(
        data[irrigationModeField]?.toString() ?? defaultMode,
      );

      if (_irrigationMode != mode) {
        _irrigationMode = mode;

        _prefs.setString(_irrigationModeKey, _irrigationMode);

        changed = true;
      }
    }

    if (changed) {
      notifyListeners();
    }
  }

  // Save this device's settings to thresholds/{deviceId}.

  Future<void> syncSettingsToFirestore() async {
    // Send local changes through the connected gateway.
    if (usingBluetooth) {
      _bleDebounce?.cancel();
      _bleDebounce = Timer(_bleDebounceFor, _sendSettingsOverBle);
      return;
    }

    final connection = ConnectionService();

    final deviceId = connection.connectedDeviceId;

    if (!connection.isConnected || deviceId.isEmpty) {
      debugPrint(
        'Cannot sync threshold settings: '
        'no connected device.',
      );

      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection(settingsCollection)
          .doc(deviceId)
          .set({
            durationField: _pumpDuration,

            thresholdPercentageField: _irrigationThreshold.round(),

            irrigationModeField: _irrigationMode,
          }, SetOptions(merge: true));

      debugPrint(
        'Threshold settings synced to '
        '$settingsCollection/$deviceId',
      );
    } catch (e) {
      debugPrint('Failed to sync threshold settings: $e');
    }
  }

  Future<void> resetToDefaults() async {
    _irrigationThreshold = defaultThreshold;

    _pumpDuration = defaultDuration;

    _irrigationMode = defaultMode;

    await _prefs.setDouble(_irrigationKey, _irrigationThreshold);

    await _prefs.setInt(_pumpDurationKey, _pumpDuration);

    await _prefs.setString(_irrigationModeKey, _irrigationMode);

    notifyListeners();

    await syncSettingsToFirestore();
  }

  void addCustomPreset(CustomPreset preset) {
    _customPresets.add(preset);

    _saveCustomPresets();

    notifyListeners();
  }

  void removeCustomPreset(int index) {
    if (index < 0 || index >= _customPresets.length) {
      return;
    }

    _customPresets.removeAt(index);

    _saveCustomPresets();

    notifyListeners();
  }

  int _parseInt(dynamic value) {
    if (value == null) {
      return 0;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value) ?? 0;
    }

    return 0;
  }

  void _stopFirestoreListener() {
    _firestoreSubscription?.cancel();

    _firestoreSubscription = null;

    _listeningDeviceId = null;
  }

  void _startBleSettings() {
    _stopBleSettings();
    final ble = BleGatewayService();
    _bleSettingsSub = ble.settingsStream.listen(_applyGatewaySettings);
    _bleResultSub = ble.resultStream.listen((r) {
      _lastCommandResult = r;
      _lastBleError = null;
      if (r.isTerminal) {
        _commandInFlight = false;
        _cmdTimeout?.cancel();
      }
      notifyListeners();
    });
    final current = ble.latestSettings;
    if (current != null) _applyGatewaySettings(current);
  }

  void _stopBleSettings() {
    _bleSettingsSub?.cancel();
    _bleSettingsSub = null;
    _bleResultSub?.cancel();
    _bleResultSub = null;
    _cmdTimeout?.cancel();
    _bleDebounce?.cancel();
    _commandInFlight = false;
  }

  /// Wait for the current command to finish before applying reported settings.
  /// An earlier response may still contain the old values.
  void _applyGatewaySettings(GatewaySettings s) {
    if (!s.known || _commandInFlight) return;

    var changed = false;
    final thr = s.thresholdPct.toDouble().clamp(0.0, 100.0);
    if (_irrigationThreshold != thr) {
      _irrigationThreshold = thr;
      _prefs.setDouble(_irrigationKey, _irrigationThreshold);
      changed = true;
    }
    final dur = s.durationS.clamp(PumpLimits.min, PumpLimits.max);
    if (_pumpDuration != dur) {
      _pumpDuration = dur;
      _prefs.setInt(_pumpDurationKey, _pumpDuration);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> _sendSettingsOverBle() async {
    final ble = BleGatewayService();
    _lastBleError = null;
    _lastCommandResult = null;

    if (!ble.isReady) {
      _lastBleError = 'Not connected to the gateway over Bluetooth.';
      notifyListeners();
      return;
    }

    try {
      _commandInFlight = true;
      _cmdTimeout?.cancel();
      _cmdTimeout = Timer(_cmdTimeoutAfter, () {
        if (!_commandInFlight) return;
        _commandInFlight = false;
        _lastBleError =
            'The pump node did not confirm in time. Check that it is powered and in range.';
        notifyListeners();
      });
      await ble.sendSettings(
        thresholdPct: _irrigationThreshold.round().clamp(0, 100),
        durationS: _pumpDuration.clamp(PumpLimits.min, PumpLimits.max),
      );
      notifyListeners();
    } on BleException catch (e) {
      debugPrint('BLE settings send failed: ${e.message}');
      _failCommand(e.message);
    } on ArgumentError catch (e) {
      _failCommand('Invalid settings: ${e.message}');
    }
  }

  void _failCommand(String message) {
    _cmdTimeout?.cancel();
    _commandInFlight = false;
    _lastBleError = message;
    notifyListeners();
  }

  @override
  void dispose() {
    ConnectionService().removeListener(_onConnectionChanged);

    _stopFirestoreListener();
    _stopBleSettings();

    super.dispose();
  }
}
