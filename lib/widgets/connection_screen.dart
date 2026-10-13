import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:irriguage/providers/connection_service.dart';
import 'package:irriguage/services/ble_gateway_service.dart';

import 'gradient_background.dart';

class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key});

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  // Remote is the default method
  String _connectionMethod = 'internet';
  final TextEditingController _deviceIdController = TextEditingController();

  bool _isScanning = false;
  final List<BleScanResult> _availableDevices = [];
  String? _selectedDevice; // BLE platform id of the chosen gateway
  bool _isConnecting = false;
  String? _bleStatusText;
  StreamSubscription<List<BleScanResult>>? _scanSub;

  @override
  void initState() {
    super.initState();
    BleGatewayService().addListener(_onBleState);
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    BleGatewayService().removeListener(_onBleState);
    _deviceIdController.dispose();
    super.dispose();
  }

  void _onBleState() {
    if (!mounted || !_isConnecting || _connectionMethod != 'bluetooth') return;
    final text = switch (BleGatewayService().state) {
      BleLinkState.connecting => 'Connecting...',
      BleLinkState.verifying => 'Verifying gateway...',
      BleLinkState.pairing => 'Pairing - enter PIN',
      _ => null,
    };
    if (text != null && text != _bleStatusText) {
      setState(() => _bleStatusText = text);
    }
  }

  // Check internet connectivity
  Future<bool> _hasInternet() async {
    final connectivity = Connectivity();
    final result = await connectivity.checkConnectivity();
    return result != ConnectivityResult.none;
  }

  Future<void> _startBluetoothScan() async {
    setState(() {
      _isScanning = true;
      _availableDevices.clear();
      _selectedDevice = null;
    });

    try {
      await BleGatewayService().ensureReady();
    } on BleException catch (e) {
      if (!mounted) return;
      setState(() => _isScanning = false);
      _showSnackBar(e.message);
      return;
    }

    await _scanSub?.cancel();
    _scanSub = BleGatewayService().scanForGateways().listen(
          (list) {
        if (!mounted) return;
        setState(() {
          _availableDevices
            ..clear()
            ..addAll(list);
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() => _isScanning = false);
        _showSnackBar(e.toString());
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _isScanning = false);
      },
    );
  }

  // Bluetooth is a local, independent flow: no internet and no Firestore.
  // It succeeds only after the gateway itself reported the entered Device ID.
  Future<void> _connectBluetooth(String deviceId) async {
    final bleId = _selectedDevice;
    if (bleId == null) {
      _showSnackBar('Please select a Bluetooth device');
      return;
    }

    await _scanSub?.cancel();
    _scanSub = null;
    setState(() {
      _isScanning = false;
      _isConnecting = true;
      _bleStatusText = 'Connecting...';
    });

    final name =
        _availableDevices
            .where((d) => d.id == bleId)
            .map((d) => d.name)
            .firstOrNull ??
            'Irrigauge gateway';

    try {
      await BleGatewayService().ensureReady();
      final info = await BleGatewayService().connectAndVerify(
        bleDeviceId: bleId,
        expectedGatewayId: deviceId,
      );
      // Only now is the link real and the identity verified.
      ConnectionService().connect(info.id, 'bluetooth');
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _bleStatusText = null;
      });
      _showSuccessDialog(
          info.id, 'Bluetooth: $name (firmware ${info.firmware})');
    } on BleException catch (e) {
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _bleStatusText = null;
      });
      _showSnackBar(e.message);
    }
  }

  // Validate the device ID in Firestore
  // Returns: 0 = not found, 1 = found, -1 = error (network)
  Future<int> _validateDeviceInFirestore(String deviceId) async {
    try {
      final docRef = FirebaseFirestore.instance
          .collection('sensors')
          .doc(deviceId);
      final doc = await docRef.get();
      return doc.exists ? 1 : 0;
    } catch (e) {
      debugPrint('Firestore check error: $e');
      return -1; // network or other error
    }
  }

  Future<void> _connect() async {
    final deviceId = _deviceIdController.text.trim();
    if (deviceId.isEmpty) {
      _showSnackBar('Please enter a Device ID');
      return;
    }

    if (_connectionMethod == 'bluetooth') {
      await _connectBluetooth(deviceId);
      return;
    }

    setState(() => _isConnecting = true);

    // 1. Check internet
    final hasInternet = await _hasInternet();
    if (!hasInternet) {
      setState(() => _isConnecting = false);
      _showSnackBar('No internet connection. Please check your network.');
      return;
    }

    // 2. Validate device in Firestore
    final validationResult = await _validateDeviceInFirestore(deviceId);
    if (validationResult == -1) {
      setState(() => _isConnecting = false);
      _showSnackBar('Network error. Please try again.');
      return;
    } else if (validationResult == 0) {
      setState(() => _isConnecting = false);
      _showSnackBar('Device not found. Please check the ID and try again.');
      return;
    }

    // 3. Proceed with connection (device exists and we're online)
    final identifier = 'Remote access via ID: $deviceId';

    // Save connection state globally
    ConnectionService().connect(deviceId, _connectionMethod);

    setState(() => _isConnecting = false);
    _showSuccessDialog(deviceId, identifier);
  }

  void _showSuccessDialog(String deviceId, String identifier) {
    showDialog(
      context: context,
      builder:
          (ctx) =>
          AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text('Connected Successfully'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Device ID: $deviceId'),
                const SizedBox(height: 8),
                Text('Method: $_connectionMethod'),
                const SizedBox(height: 8),
                Text('Identifier: $identifier'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                },
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 20),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Connect Device',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(40),
                      topRight: Radius.circular(40),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 32, 28, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _StepHeader(
                          step: '1',
                          title: 'Enter Device ID',
                          subtitle: 'Find this on your device label',
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _deviceIdController,
                          decoration: InputDecoration(
                            hintText: 'e.g., IRR-12345',
                            prefixIcon: const Icon(Icons.qr_code_2),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                          ),
                        ),
                        const SizedBox(height: 32),

                        const _StepHeader(
                          step: '2',
                          title: 'Choose Connection Method',
                          subtitle:
                          'Remote works anywhere; Bluetooth works near the gateway, without internet',
                        ),
                        const SizedBox(height: 12),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'internet',
                              label: Text('Remote'),
                              icon: Icon(Icons.cloud),
                            ),
                            ButtonSegment(
                              value: 'bluetooth',
                              label: Text('Bluetooth'),
                              icon: Icon(Icons.bluetooth),
                            ),
                          ],
                          selected: {_connectionMethod},
                          onSelectionChanged: (Set<String> newSelection) {
                            setState(() {
                              _connectionMethod = newSelection.first;
                            });
                          },
                          style: ButtonStyle(
                            backgroundColor: WidgetStateProperty.resolveWith(
                                  (states) =>
                              states.contains(WidgetState.selected)
                                  ? const Color(0xFF2E9E9E)
                                  : Colors.white,
                            ),
                            foregroundColor: WidgetStateProperty.resolveWith(
                                  (states) =>
                              states.contains(WidgetState.selected)
                                  ? Colors.white
                                  : const Color(0xFF2E9E9E),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        if (_connectionMethod == 'bluetooth')
                          _buildBluetoothSection()
                        else
                          _buildRemoteInfo(),

                        const SizedBox(height: 40),

                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton.icon(
                            onPressed: _isConnecting ? null : _connect,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2E9E9E),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(28),
                              ),
                              elevation: 4,
                              shadowColor: const Color(
                                0xFF2E9E9E,
                              ).withOpacity(0.4),
                            ),
                            icon:
                            _isConnecting
                                ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                                : const Icon(Icons.link),
                            label: Text(
                              _isConnecting ? (_bleStatusText ??
                                  'Connecting...') : 'CONNECT',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRemoteInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_queue, color: Colors.green.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Remote access: Control your device from anywhere using its Device ID.\nNo local network needed.',
              style: TextStyle(color: Colors.green.shade800, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBluetoothSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _isScanning ? 'Scanning...' : 'Available Bluetooth Devices',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            if (!_isScanning)
              TextButton.icon(
                onPressed: _startBluetoothScan,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Scan'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF2E9E9E),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child:
          _isScanning
              ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Column(
                children: [
                  CircularProgressIndicator(color: Color(0xFF2E9E9E)),
                  SizedBox(height: 12),
                  Text('Looking for devices...'),
                ],
              ),
            ),
          )
              : _availableDevices.isEmpty
              ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Text('No devices found. Tap "Scan".')),
          )
              : Column(
            children:
            _availableDevices.map((device) {
              return RadioListTile<String>(
                title: Text(device.name),
                subtitle: Text('${device.id}  (${device.rssi} dBm)'),
                value: device.id,
                groupValue: _selectedDevice,
                onChanged:
                    (value) =>
                    setState(() => _selectedDevice = value),
                activeColor: const Color(0xFF2E9E9E),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _StepHeader extends StatelessWidget {
  final String step;
  final String title;
  final String subtitle;

  const _StepHeader({
    required this.step,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: const Color(0xFF2E9E9E),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            step,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}