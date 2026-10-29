// lib/screens/device_qr_screen.dart
//
// Generates a QR code containing the Device ID and connection info.
// Scan it with the app's "Scan QR" button on another phone, or print it
// and stick it on the device enclosure.

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/device_qr_payload.dart';
import '../widgets/app_notice.dart';
import '../widgets/gradient_background.dart';

class DeviceQrScreen extends StatefulWidget {
  final String initialDeviceId;
  final String initialMethod; // 'internet' | 'bluetooth'

  const DeviceQrScreen({
    super.key,
    this.initialDeviceId = '',
    this.initialMethod = 'internet',
  });

  @override
  State<DeviceQrScreen> createState() => _DeviceQrScreenState();
}

class _DeviceQrScreenState extends State<DeviceQrScreen> {
  late final TextEditingController _idCtrl;
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _bleCtrl = TextEditingController();
  late String _method;

  @override
  void initState() {
    super.initState();
    _idCtrl = TextEditingController(text: widget.initialDeviceId);
    _method = widget.initialMethod;
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _nameCtrl.dispose();
    _bleCtrl.dispose();
    super.dispose();
  }

  DeviceQrPayload? get _payload {
    final id = _idCtrl.text.trim();
    if (!DeviceQrPayload.isValidId(id)) return null;
    return DeviceQrPayload(
      id: id,
      name: _nameCtrl.text.trim(),
      method: _method,
      bleName: _method == 'bluetooth' ? _bleCtrl.text.trim() : null,
    );
  }

  InputDecoration _dec(String label, IconData icon, {String? hint}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        filled: true,
        fillColor: AppPalette.of(context).surface,
      );

  @override
  Widget build(BuildContext context) {
    final payload = _payload;

    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 24, 0),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back,
                        color: AppPalette.of(context).ink,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Text(
                      'Device QR Code',
                      style: TextStyle(
                        color: AppPalette.of(context).ink,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppPalette.of(context).surface,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(40),
                      topRight: Radius.circular(40),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 28, 28, 32),
                    child: Column(
                      children: [
                        // QR
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppPalette.of(context).surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppPalette.of(context).border,
                            ),
                          ),
                          child:
                              payload == null
                                  ? SizedBox(
                                    width: 220,
                                    height: 220,
                                    child: Center(
                                      child: Text(
                                        'Enter a valid Device ID\n(letters, numbers, - or _)',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppPalette.of(context).muted,
                                        ),
                                      ),
                                    ),
                                  )
                                  : QrImageView(
                                    data: payload.encode(),
                                    version: QrVersions.auto,
                                    size: 220,
                                    backgroundColor: Colors.white,
                                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          payload?.id ?? '',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 24),

                        TextField(
                          controller: _idCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: _dec(
                            'Device ID',
                            Icons.qr_code_2,
                            hint: 'e.g., IRR-12345',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _nameCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: _dec(
                            'Name (optional)',
                            Icons.label,
                            hint: 'e.g., North Field',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<String>(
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
                            selected: {_method},
                            onSelectionChanged:
                                (s) => setState(() => _method = s.first),
                            style: ButtonStyle(
                              backgroundColor: WidgetStateProperty.resolveWith(
                                (st) =>
                                    st.contains(WidgetState.selected)
                                        ? AppPalette.of(context).accent
                                        : AppPalette.of(context).surface,
                              ),
                              foregroundColor: WidgetStateProperty.resolveWith(
                                (st) =>
                                    st.contains(WidgetState.selected)
                                        ? AppPalette.of(context).onAccent
                                        : AppPalette.of(context).accent,
                              ),
                            ),
                          ),
                        ),
                        if (_method == 'bluetooth') ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _bleCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: _dec(
                              'Bluetooth name (optional)',
                              Icons.bluetooth,
                              hint: 'Name the gateway advertises',
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed:
                                payload == null
                                    ? null
                                    : () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: payload.encode()),
                                      );
                                      if (!context.mounted) return;
                                      AppNotice.success('QR data copied');
                                    },
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy QR data'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppPalette.of(context).accent,
                              side: BorderSide(
                                color: AppPalette.of(context).accent,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(26),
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
}
