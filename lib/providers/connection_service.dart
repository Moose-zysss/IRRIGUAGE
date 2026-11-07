import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConnectionService extends ChangeNotifier {
  static final ConnectionService _instance = ConnectionService._internal();

  factory ConnectionService() => _instance;

  ConnectionService._internal();

  bool _isConnected = false;
  String _connectedDeviceId = '';
  String _connectionMethod = '';

  /// Whether the user disconnected or signed out. The status bar only warns
  /// about unexpected disconnects.
  bool _userDisconnected = false;

  bool get userDisconnected => _userDisconnected;

  bool get isConnected => _isConnected;

  bool get isBluetooth => _connectionMethod == 'bluetooth';

  String get connectedDeviceId => _connectedDeviceId;

  String get connectionMethod => _connectionMethod;

  SharedPreferences? _prefs;

  // Load the saved connection before reading its settings.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _loadFromPrefs();
  }

  void _loadFromPrefs() {
    _isConnected = _prefs?.getBool('isConnected') ?? false;
    _connectedDeviceId = _prefs?.getString('connectedDeviceId') ?? '';
    _connectionMethod = _prefs?.getString('connectionMethod') ?? '';
    // After a restart, the user must connect again so the app can verify the
    // gateway.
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

  /// Set [byUser] when the user chooses to disconnect.
  void disconnect({bool byUser = false}) {
    _userDisconnected = byUser;
    _isConnected = false;
    _connectedDeviceId = '';
    _connectionMethod = '';
    _saveToPrefs();
    notifyListeners();
  }
}
