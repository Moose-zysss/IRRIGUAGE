import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:irriguage/providers/connection_service.dart';
import 'package:irriguage/services/ble_gateway_service.dart';

import '../screens/qr_scanner_screen.dart';
import 'gradient_background.dart';

/// Design tokens shared by this screen. Keep in sync with the rest of the app.
class _T {
  static const teal = Color(0xFF2E9E9E);
  static const tealTint = Color(0xFFE8F5F5);
  static const ink = Color(0xFF1F2933);
  static const muted = Color(0xFF6B7782);
  static const surface = Color(0xFFF7F9FA);
  static const border = Color(0xFFE3E8EB);

  static const rField = 16.0;
  static const rCard = 16.0;
  static const rButton = 28.0;
  static const rSheet = 40.0;
}

/// Outcome of validating a Device ID against Firestore.
enum _DeviceCheck { found, notFound, unreachable }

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

  // ───────────────────────────── Logic ─────────────────────────────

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

  /// Cheap pre-check that a network interface is up. This is only a fast-fail
  /// for the UX: it cannot tell Wi-Fi-without-internet apart from real
  /// connectivity, so the server round-trip in [_validateDeviceInFirestore]
  /// remains the source of truth.
  ///
  /// connectivity_plus 6.x returns a List, older versions a single value;
  /// handle both so the check can never silently pass.
  Future<bool> _hasInternet() async {
    final dynamic result = await Connectivity().checkConnectivity();
    if (result is List) {
      return result.isNotEmpty && !result.contains(ConnectivityResult.none);
    }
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
      _showError(e.message);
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
        _showError(e.toString());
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
      _showError('Please select a Bluetooth device');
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
        info.id,
        'Bluetooth: $name (firmware ${info.firmware})',
      );
    } on BleException catch (e) {
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _bleStatusText = null;
      });
      _showError(e.message);
    }
  }

  /// Verifies the Device ID against Firestore using the *server* only.
  ///
  /// A default `get()` silently falls back to the local cache when offline,
  /// which made previously-seen IDs "validate" without any connection.
  /// `Source.server` forces a real round-trip and throws when unreachable.
  Future<_DeviceCheck> _validateDeviceInFirestore(String deviceId) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('sensors')
          .doc(deviceId)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 8));

      // Defensive: never trust cached data for an auth-style check.
      if (doc.metadata.isFromCache) return _DeviceCheck.unreachable;

      return doc.exists ? _DeviceCheck.found : _DeviceCheck.notFound;
    } on TimeoutException {
      debugPrint('Firestore check timed out');
      return _DeviceCheck.unreachable;
    } on FirebaseException catch (e) {
      debugPrint('Firestore check error [${e.code}]: ${e.message}');
      return _DeviceCheck.unreachable;
    } catch (e) {
      debugPrint('Firestore check error: $e');
      return _DeviceCheck.unreachable;
    }
  }

  Future<void> _connect() async {
    if (_isConnecting) return; // ignore double taps / repeated submits
    FocusScope.of(context).unfocus();

    final deviceId = _deviceIdController.text.trim();
    if (deviceId.isEmpty) {
      _showError('Please enter a Device ID');
      return;
    }

    if (_connectionMethod == 'bluetooth') {
      await _connectBluetooth(deviceId);
      return;
    }

    setState(() => _isConnecting = true);

    try {
      if (!await _hasInternet()) {
        if (!mounted) return;
        _showError('No internet connection. Please check your network.');
        return;
      }

      final result = await _validateDeviceInFirestore(deviceId);
      if (!mounted) return;

      switch (result) {
        case _DeviceCheck.unreachable:
          _showError(
            'Could not reach the server. Check your connection and try again.',
          );
          return;
        case _DeviceCheck.notFound:
          _showError('Device not found. Please check the ID and try again.');
          return;
        case _DeviceCheck.found:
          ConnectionService().connect(deviceId, _connectionMethod);
          _showSuccessDialog(deviceId, 'Remote access via Device ID');
      }
    } finally {
      // Single place that always clears the busy state.
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  /// The scanner only supplies the Device ID. The connection method and
  /// gateway are always chosen by the user below.
  Future<void> _scanQr() async {
    FocusScope.of(context).unfocus();
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (id == null || !mounted) return;

    setState(() {
      _deviceIdController.value = TextEditingValue(
        text: id,
        selection: TextSelection.collapsed(offset: id.length),
      );
    });
    _showInfo('Device ID filled in: $id');
  }

  // ───────────────────────────── Feedback ─────────────────────────────

  void _showInfo(String msg) => _snack(msg, _T.teal, Icons.check_circle);

  void _showError(String msg) =>
      _snack(msg, const Color(0xFFD64545), Icons.error_outline);

  void _snack(String msg, Color color, IconData icon) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(msg)),
            ],
          ),
        ),
      );
  }

  void _showSuccessDialog(String deviceId, String detail) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => Dialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(horizontal: 32),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: _T.tealTint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: _T.teal,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Connected',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: _T.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Your device is ready to use.',
                    style: TextStyle(fontSize: 14, color: _T.muted),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _T.surface,
                      borderRadius: BorderRadius.circular(_T.rCard),
                      border: Border.all(color: _T.border),
                    ),
                    child: Column(
                      children: [
                        _DetailRow(label: 'Device ID', value: deviceId),
                        const SizedBox(height: 10),
                        _DetailRow(
                          label: 'Method',
                          value:
                              _connectionMethod == 'bluetooth'
                                  ? 'Bluetooth'
                                  : 'Remote',
                        ),
                        const SizedBox(height: 10),
                        _DetailRow(label: 'Details', value: detail),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _T.teal,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text(
                        'Done',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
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

  // ───────────────────────────── UI ─────────────────────────────

  InputBorder _fieldBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(_T.rField),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final bluetooth = _connectionMethod == 'bluetooth';

    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(_T.rSheet),
                      topRight: Radius.circular(_T.rSheet),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(_T.rSheet),
                      topRight: Radius.circular(_T.rSheet),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildDeviceIdSection(),
                                const SizedBox(height: 32),
                                _buildMethodSection(),
                                const SizedBox(height: 20),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child:
                                      bluetooth
                                          ? _buildBluetoothSection()
                                          : _buildRemoteInfo(),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _buildBottomBar(),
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

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 24, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (Navigator.of(context).canPop())
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: _isConnecting ? null : () => Navigator.pop(context),
            )
          else
            const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Connect Device',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Link your Irrigauge to monitor and control it',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceIdSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHeader(
          step: '1',
          title: 'Device ID',
          subtitle: 'Type the ID from your device label, or scan its QR code',
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _deviceIdController,
          enabled: !_isConnecting,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _connect(),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_\-]')),
          ],
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: _T.ink,
          ),
          decoration: InputDecoration(
            hintText: 'e.g., IRR-12345',
            hintStyle: const TextStyle(
              color: Color(0xFF9AA5AE),
              fontWeight: FontWeight.normal,
              letterSpacing: 0,
            ),
            prefixIcon: const Icon(Icons.qr_code_2, color: _T.muted),
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                tooltip: 'Scan QR code',
                onPressed: _isConnecting ? null : _scanQr,
                style: IconButton.styleFrom(
                  backgroundColor: _T.tealTint,
                  foregroundColor: _T.teal,
                  disabledBackgroundColor: _T.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
            filled: true,
            fillColor: _T.surface,
            border: _fieldBorder(_T.border),
            enabledBorder: _fieldBorder(_T.border),
            disabledBorder: _fieldBorder(_T.border),
            focusedBorder: _fieldBorder(_T.teal, 2),
          ),
        ),
      ],
    );
  }

  Widget _buildMethodSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHeader(
          step: '2',
          title: 'Connection method',
          subtitle:
              'Remote works anywhere. Bluetooth works near the gateway, without internet.',
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: 'internet',
                label: Text('Remote'),
                icon: Icon(Icons.cloud_outlined),
              ),
              ButtonSegment(
                value: 'bluetooth',
                label: Text('Bluetooth'),
                icon: Icon(Icons.bluetooth),
              ),
            ],
            selected: {_connectionMethod},
            onSelectionChanged:
                _isConnecting
                    ? null
                    : (s) => setState(() => _connectionMethod = s.first),
            style: ButtonStyle(
              minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
              textStyle: const WidgetStatePropertyAll(
                TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              side: const WidgetStatePropertyAll(BorderSide(color: _T.border)),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(_T.rField),
                ),
              ),
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) =>
                    s.contains(WidgetState.selected) ? _T.teal : Colors.white,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (s) =>
                    s.contains(WidgetState.selected) ? Colors.white : _T.muted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRemoteInfo() {
    return Container(
      key: const ValueKey('remote'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _T.tealTint,
        borderRadius: BorderRadius.circular(_T.rCard),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cloud_queue, color: _T.teal),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Control your device from anywhere using its Device ID. No local network needed.',
              style: TextStyle(color: _T.ink, fontSize: 13.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBluetoothSection() {
    return Column(
      key: const ValueKey('bluetooth'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Nearby gateways',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _T.ink,
                ),
              ),
            ),
            TextButton.icon(
              onPressed:
                  (_isScanning || _isConnecting) ? null : _startBluetoothScan,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(_availableDevices.isEmpty ? 'Scan' : 'Rescan'),
              style: TextButton.styleFrom(
                foregroundColor: _T.teal,
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_isScanning && _availableDevices.isEmpty)
          const _EmptyState(
            leading: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3, color: _T.teal),
            ),
            title: 'Looking for gateways...',
            subtitle: 'Keep your phone close to the device.',
          )
        else if (_availableDevices.isEmpty)
          const _EmptyState(
            leading: Icon(Icons.bluetooth_searching, color: _T.muted, size: 32),
            title: 'No gateways found',
            subtitle: 'Tap Scan to search for nearby gateways.',
          )
        else
          Column(
            children: [
              for (final device in _availableDevices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _GatewayTile(
                    device: device,
                    selected: device.id == _selectedDevice,
                    onTap:
                        _isConnecting
                            ? null
                            : () => setState(() => _selectedDevice = device.id),
                  ),
                ),
              if (_isScanning)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    color: _T.teal,
                    backgroundColor: _T.tealTint,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SizedBox(
        height: 56,
        child: ElevatedButton.icon(
          onPressed: _isConnecting ? null : _connect,
          style: ElevatedButton.styleFrom(
            backgroundColor: _T.teal,
            foregroundColor: Colors.white,
            disabledBackgroundColor: _T.teal.withValues(alpha: 0.7),
            disabledForegroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_T.rButton),
            ),
          ),
          icon:
              _isConnecting
                  ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                  : const Icon(Icons.link),
          label: Text(
            _isConnecting ? (_bleStatusText ?? 'Connecting...') : 'CONNECT',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Components ─────────────────────────────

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
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: _T.teal,
            shape: BoxShape.circle,
          ),
          child: Text(
            step,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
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
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _T.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13,
                  color: _T.muted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GatewayTile extends StatelessWidget {
  final BleScanResult device;
  final bool selected;
  final VoidCallback? onTap;

  const _GatewayTile({
    required this.device,
    required this.selected,
    required this.onTap,
  });

  IconData get _signalIcon {
    final rssi = device.rssi;
    if (rssi >= -60) return Icons.signal_cellular_alt;
    if (rssi >= -80) return Icons.signal_cellular_alt_2_bar;
    return Icons.signal_cellular_alt_1_bar;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _T.tealTint : _T.surface,
      borderRadius: BorderRadius.circular(_T.rCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(_T.rCard),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_T.rCard),
            border: Border.all(
              color: selected ? _T.teal : _T.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.bluetooth,
                color: selected ? _T.teal : _T.muted,
                size: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.name.isEmpty ? 'Unnamed gateway' : device.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _T.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      device.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: _T.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(_signalIcon, size: 18, color: _T.muted),
              const SizedBox(width: 4),
              Text(
                '${device.rssi}',
                style: const TextStyle(fontSize: 12, color: _T.muted),
              ),
              const SizedBox(width: 12),
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                color: selected ? _T.teal : const Color(0xFFC3CBD1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;

  const _EmptyState({
    required this.leading,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(_T.rCard),
        border: Border.all(color: _T.border),
      ),
      child: Column(
        children: [
          leading,
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _T.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _T.muted),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: _T.muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _T.ink,
            ),
          ),
        ),
      ],
    );
  }
}
