import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:irriguage/providers/connection_service.dart';
import 'package:irriguage/services/ble_gateway_service.dart';

import '../config/app_messages.dart';
import '../screens/qr_scanner_screen.dart';
import 'app_notice.dart';
import 'gradient_background.dart';

/// Design tokens shared by this screen. Keep in sync with the rest of the app.
class _T {
  static const rField = 16.0;
  static const rCard = 16.0;
  static const rButton = 12.0;
  static const rSheet = 20.0;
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
      _showError('Select a Bluetooth device.');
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
      _showError('Enter a Device ID.');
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
        _showError(AppMessages.noInternetRetry);
        return;
      }

      final result = await _validateDeviceInFirestore(deviceId);
      if (!mounted) return;

      switch (result) {
        case _DeviceCheck.unreachable:
          _showError(AppMessages.serverUnreachable);
          return;
        case _DeviceCheck.notFound:
          _showError('Device not found. Check the ID and try again.');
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

  void _showInfo(String msg) => AppNotice.info(msg);

  void _showError(String msg) => AppNotice.error(msg);

  void _showSuccessDialog(String deviceId, String detail) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => Dialog(
            backgroundColor: AppPalette.of(context).surface,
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
                    decoration: BoxDecoration(
                      color: AppPalette.of(
                        context,
                      ).accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      color: AppPalette.of(context).accent,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Connected',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.of(context).ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your device is ready to use.',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppPalette.of(context).muted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppPalette.of(context).surface,
                      borderRadius: BorderRadius.circular(_T.rCard),
                      border: Border.all(color: AppPalette.of(context).border),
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
                        backgroundColor: AppPalette.of(context).accent,
                        foregroundColor: AppPalette.of(context).onAccent,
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
                  decoration: BoxDecoration(
                    color: AppPalette.of(context).surface,
                    borderRadius: const BorderRadius.only(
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
              icon: Icon(Icons.arrow_back, color: AppPalette.of(context).ink),
              onPressed: _isConnecting ? null : () => Navigator.pop(context),
            )
          else
            const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Connect Device',
                  style: TextStyle(
                    color: AppPalette.of(context).ink,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Link your Irrigauge to monitor and control it',
                  style: TextStyle(
                    color: AppPalette.of(context).ink.withValues(alpha: 0.85),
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
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: AppPalette.of(context).ink,
          ),
          decoration: InputDecoration(
            hintText: 'e.g., IRR-02026',
            hintStyle: const TextStyle(
              color: Color(0xFF9AA5AE),
              fontWeight: FontWeight.normal,
              letterSpacing: 0,
            ),
            prefixIcon: Icon(
              Icons.qr_code_2,
              color: AppPalette.of(context).muted,
            ),
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                tooltip: 'Scan QR code',
                onPressed: _isConnecting ? null : _scanQr,
                style: IconButton.styleFrom(
                  backgroundColor: AppPalette.of(
                    context,
                  ).accent.withValues(alpha: 0.12),
                  foregroundColor: AppPalette.of(context).accent,
                  disabledBackgroundColor: AppPalette.of(context).surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            filled: true,
            fillColor: AppPalette.of(context).surface,
            border: _fieldBorder(AppPalette.of(context).border),
            enabledBorder: _fieldBorder(AppPalette.of(context).border),
            disabledBorder: _fieldBorder(AppPalette.of(context).border),
            focusedBorder: _fieldBorder(AppPalette.of(context).accent, 2),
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
              side: WidgetStatePropertyAll(
                BorderSide(color: AppPalette.of(context).border),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(_T.rField),
                ),
              ),
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) =>
                    s.contains(WidgetState.selected)
                        ? AppPalette.of(context).accent
                        : AppPalette.of(context).surface,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (s) =>
                    s.contains(WidgetState.selected)
                        ? AppPalette.of(context).onAccent
                        : AppPalette.of(context).muted,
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
        color: AppPalette.of(context).accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(_T.rCard),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cloud_queue, color: AppPalette.of(context).accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Control your device from anywhere using its Device ID. No local network needed.',
              style: TextStyle(
                color: AppPalette.of(context).ink,
                fontSize: 13.5,
                height: 1.4,
              ),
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
            Expanded(
              child: Text(
                'Nearby gateways',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppPalette.of(context).ink,
                ),
              ),
            ),
            TextButton.icon(
              onPressed:
                  (_isScanning || _isConnecting) ? null : _startBluetoothScan,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(_availableDevices.isEmpty ? 'Scan' : 'Rescan'),
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.of(context).accent,
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_isScanning && _availableDevices.isEmpty)
          _EmptyState(
            leading: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: AppPalette.of(context).accent,
              ),
            ),
            title: 'Looking for gateways...',
            subtitle: 'Keep your phone close to the device.',
          )
        else if (_availableDevices.isEmpty)
          _EmptyState(
            leading: Icon(
              Icons.bluetooth_searching,
              color: AppPalette.of(context).muted,
              size: 32,
            ),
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
                Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    color: AppPalette.of(context).accent,
                    backgroundColor: AppPalette.of(
                      context,
                    ).accent.withValues(alpha: 0.12),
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
        color: AppPalette.of(context).surface,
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
            backgroundColor: AppPalette.of(context).accent,
            foregroundColor: AppPalette.of(context).onAccent,
            disabledBackgroundColor: AppPalette.of(
              context,
            ).accent.withValues(alpha: 0.7),
            disabledForegroundColor: AppPalette.of(context).ink,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_T.rButton),
            ),
          ),
          icon:
              _isConnecting
                  ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppPalette.of(context).ink,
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
          decoration: BoxDecoration(
            color: AppPalette.of(context).accent,
            shape: BoxShape.circle,
          ),
          child: Text(
            step,
            style: TextStyle(
              color: AppPalette.of(context).ink,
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
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.of(context).ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
                  color: AppPalette.of(context).muted,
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
      color:
          selected
              ? AppPalette.of(context).accent.withValues(alpha: 0.12)
              : AppPalette.of(context).surface,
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
              color:
                  selected
                      ? AppPalette.of(context).accent
                      : AppPalette.of(context).border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.bluetooth,
                color:
                    selected
                        ? AppPalette.of(context).accent
                        : AppPalette.of(context).muted,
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
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.of(context).ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      device.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppPalette.of(context).muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(_signalIcon, size: 18, color: AppPalette.of(context).muted),
              const SizedBox(width: 4),
              Text(
                '${device.rssi}',
                style: TextStyle(
                  fontSize: 12,
                  color: AppPalette.of(context).muted,
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                color:
                    selected
                        ? AppPalette.of(context).accent
                        : const Color(0xFFC3CBD1),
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
        color: AppPalette.of(context).surface,
        borderRadius: BorderRadius.circular(_T.rCard),
        border: Border.all(color: AppPalette.of(context).border),
      ),
      child: Column(
        children: [
          leading,
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppPalette.of(context).ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppPalette.of(context).muted),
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
            style: TextStyle(fontSize: 13, color: AppPalette.of(context).muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppPalette.of(context).ink,
            ),
          ),
        ),
      ],
    );
  }
}
