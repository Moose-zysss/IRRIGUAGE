import 'package:flutter/material.dart';
import 'package:irriguage/providers/connection_service.dart';

import 'gradient_background.dart';

class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key});

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  String _connectionMethod = 'bluetooth';
  final TextEditingController _deviceIdController = TextEditingController();

  bool _isScanning = false;
  final List<String> _availableDevices = [];
  String? _selectedDevice;
  bool _isConnecting = false;

  @override
  void dispose() {
    _deviceIdController.dispose();
    super.dispose();
  }

  Future<void> _startBluetoothScan() async {
    setState(() {
      _isScanning = true;
      _availableDevices.clear();
    });
    await Future.delayed(const Duration(seconds: 2));
    setState(() {
      _availableDevices.addAll([
        'Irrigation-AB12 (78:9A:BC:DE:F0:12)',
        'SmartValve-XY34 (56:78:90:AB:CD:EF)',
        'WaterSense-GH56 (12:34:56:78:90:AB)',
      ]);
      _isScanning = false;
    });
  }

  Future<void> _connect() async {
    final deviceId = _deviceIdController.text.trim();
    if (deviceId.isEmpty) {
      _showSnackBar('Please enter a Device ID');
      return;
    }

    String identifier;
    if (_connectionMethod == 'bluetooth') {
      if (_selectedDevice == null) {
        _showSnackBar('Please select a Bluetooth device');
        return;
      }
      identifier = _selectedDevice!;
    } else {
      identifier = 'Remote access via ID: $deviceId';
      setState(() => _isConnecting = true);
      await Future.delayed(const Duration(seconds: 1)); // simulate saving
      setState(() => _isConnecting = false);
    }

    // Save connection state globally
    ConnectionService().connect(deviceId, _connectionMethod);
    _showSuccessDialog(deviceId, identifier);
  }

  void _showSuccessDialog(String deviceId, String identifier) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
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
                  Navigator.pop(context); // return to previous screen
                },
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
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
              // Header
              const Center(
                child: Text(
                  'Connect Device',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Card content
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
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Device ID field
                        const Text(
                          'Device ID',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _deviceIdController,
                          decoration: InputDecoration(
                            hintText: 'e.g., IRR-12345',
                            prefixIcon: const Icon(Icons.qr_code),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Connection method switcher
                        const Text(
                          'Connection Method',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'bluetooth',
                              label: Text('Bluetooth'),
                              icon: Icon(Icons.bluetooth),
                            ),
                            ButtonSegment(
                              value: 'internet',
                              label: Text('Remote'),
                              icon: Icon(Icons.wifi),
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
                        const SizedBox(height: 32),

                        // Dynamic content
                        if (_connectionMethod == 'bluetooth')
                          _buildBluetoothSection()
                        else
                          _buildInternetSection(),

                        const SizedBox(height: 40),

                        // Connect button
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: _isConnecting ? null : _connect,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2E9E9E),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(28),
                              ),
                            ),
                            child:
                                _isConnecting
                                    ? const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                    : const Text(
                                      'CONNECT',
                                      style: TextStyle(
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
                            title: Text(device),
                            value: device,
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

  Widget _buildInternetSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(16),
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
}
