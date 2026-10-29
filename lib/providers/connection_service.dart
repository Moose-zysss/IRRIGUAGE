// lib/providers/connection_service.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConnectionService extends ChangeNotifier {
  static final ConnectionService _instance = ConnectionService._internal();

  factory ConnectionService() => _instance;

  ConnectionService._internal();

  bool _isConnected = false;
  String _connectedDeviceId = '';
  String _connectionMethod = '';

  /// True when the last disconnect was the user's own action (Disconnect
  /// button, sign-out). Used to avoid showing a "connection lost" warning.
  bool _userDisconnected = false;

  bool get userDisconnected => _userDisconnected;

  bool get isConnected => _isConnected;

  bool get isBluetooth => _connectionMethod == 'bluetooth';

  String get connectedDeviceId => _connectedDeviceId;

  String get connectionMethod => _connectionMethod;

  SharedPreferences? _prefs;

  // Call this before using the service (e.g., in main())
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _loadFromPrefs();
  }

  void _loadFromPrefs() {
    _isConnected = _prefs?.getBool('isConnected') ?? false;
    _connectedDeviceId = _prefs?.getString('connectedDeviceId') ?? '';
    _connectionMethod = _prefs?.getString('connectionMethod') ?? '';
    // A Bluetooth link cannot survive an app restart. It must be re-established
    // and re-verified on the connection screen, so never restore it as connected.
    if (_connectionMethod == 'bluetooth') {
      _isConnected = false;
      _connectedDeviceId = '';
      _connectionMethod = '';
      _saveToPrefs();
    }
    if (_isConnected) {
      notifyListeners();
    }
  }

  void _saveToPrefs() {
    _prefs?.setBool('isConnected', _isConnected);
    _prefs?.setString('connectedDeviceId', _connectedDeviceId);
    _prefs?.setString('connectionMethod', _connectionMethod);
  }

  void connect(String deviceId, String method) {
    _isConnected = true;
    _connectedDeviceId = deviceId;
    _connectionMethod = method;
    _userDisconnected = false;
    _saveToPrefs();
    notifyListeners();
  }

  /// [byUser] = true for deliberate disconnects. Unexpected losses (for
  /// example the Bluetooth link failing) keep the default false.
  void disconnect({bool byUser = false}) {
    _userDisconnected = byUser;
    _isConnected = false;
    _connectedDeviceId = '';
    _connectionMethod = '';
    _saveToPrefs();
    notifyListeners();
  }
}
