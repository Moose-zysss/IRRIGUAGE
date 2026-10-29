// lib/screens/qr_scanner_screen.dart
//
// Full-screen camera scanner used only to read a Device ID.
// Pops with the Device ID [String] on a valid Irrigauge QR, or null if the
// user backs out.

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../config/app_messages.dart';
import '../services/device_qr_payload.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  static const _teal = Color(0xFF2E9E9E);
  static const _errorColor = Color(0xFFFF8A8A);

  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _handled = false;
  bool _torchOn = false;
  String? _error;
  DateTime _lastErrorAt = DateTime.fromMillisecondsSinceEpoch(0);

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;

    for (final barcode in capture.barcodes) {
      final payload = DeviceQrPayload.tryParse(barcode.rawValue);
      if (payload != null) {
        _handled = true;
        Navigator.of(context).pop(payload.id);
        return;
      }
    }

    // Valid QR, but not ours: tell the user (throttled).
    final now = DateTime.now();
    if (capture.barcodes.isNotEmpty &&
        now.difference(_lastErrorAt) > const Duration(seconds: 2)) {
      _lastErrorAt = now;
      setState(() => _error = AppMessages.notIrrigaugeQr);
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _error = null);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final box = size.width * 0.7;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder:
                (context, error, child) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.no_photography_outlined,
                          color: Colors.white70,
                          size: 48,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          error.errorCode ==
                                  MobileScannerErrorCode.permissionDenied
                              ? 'Camera permission denied.\nEnable it in system settings to scan QR codes.'
                              : 'Camera unavailable (${error.errorCode.name}).',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ),

          // Dimmed overlay with a cut-out and teal corner brackets
          IgnorePointer(
            child: CustomPaint(
              size: Size.infinite,
              painter: _ScanOverlayPainter(box: box, color: _teal),
            ),
          ),

          // Top bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  _RoundIconButton(
                    tooltip: 'Back',
                    icon: Icons.arrow_back,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'Scan Device QR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  _RoundIconButton(
                    tooltip: _torchOn ? 'Turn flash off' : 'Turn flash on',
                    icon: _torchOn ? Icons.flash_on : Icons.flash_off,
                    active: _torchOn,
                    onPressed: () async {
                      await _controller.toggleTorch();
                      if (mounted) setState(() => _torchOn = !_torchOn);
                    },
                  ),
                  const SizedBox(width: 8),
                  _RoundIconButton(
                    tooltip: 'Switch camera',
                    icon: Icons.cameraswitch_outlined,
                    onPressed: () => _controller.switchCamera(),
                  ),
                ],
              ),
            ),
          ),

          // Hint / error pill under the frame
          Positioned(
            left: 24,
            right: 24,
            top: size.height / 2 + box / 2 + 28,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Container(
                  key: ValueKey(_error),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _error == null
                            ? Icons.qr_code_scanner
                            : Icons.error_outline,
                        size: 18,
                        color: _error == null ? Colors.white70 : _errorColor,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _error ??
                              'Point the camera at the QR code on your device',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _error == null ? Colors.white : _errorColor,
                            fontSize: 14,
                            fontWeight:
                                _error == null
                                    ? FontWeight.normal
                                    : FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor:
            active
                ? const Color(0xFF2E9E9E)
                : Colors.black.withValues(alpha: 0.45),
        foregroundColor: Colors.white,
        fixedSize: const Size(44, 44),
      ),
    );
  }
}

class _ScanOverlayPainter extends CustomPainter {
  final double box;
  final Color color;

  _ScanOverlayPainter({required this.box, required this.color});

  static const _radius = 24.0;
  static const _arm = 32.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: box,
      height: box,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(_radius));

    // Dimmed backdrop with a transparent cut-out
    final dim =
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addRRect(rrect);
    canvas.drawPath(dim, Paint()..color = Colors.black.withValues(alpha: 0.6));

    // Corner brackets
    final p =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
    const r = _radius;

    final path =
        Path()
          // top-left
          ..moveTo(rect.left, rect.top + _arm)
          ..lineTo(rect.left, rect.top + r)
          ..arcToPoint(
            Offset(rect.left + r, rect.top),
            radius: const Radius.circular(r),
          )
          ..lineTo(rect.left + _arm, rect.top)
          // top-right
          ..moveTo(rect.right - _arm, rect.top)
          ..lineTo(rect.right - r, rect.top)
          ..arcToPoint(
            Offset(rect.right, rect.top + r),
            radius: const Radius.circular(r),
          )
          ..lineTo(rect.right, rect.top + _arm)
          // bottom-right
          ..moveTo(rect.right, rect.bottom - _arm)
          ..lineTo(rect.right, rect.bottom - r)
          ..arcToPoint(
            Offset(rect.right - r, rect.bottom),
            radius: const Radius.circular(r),
          )
          ..lineTo(rect.right - _arm, rect.bottom)
          // bottom-left
          ..moveTo(rect.left + _arm, rect.bottom)
          ..lineTo(rect.left + r, rect.bottom)
          ..arcToPoint(
            Offset(rect.left, rect.bottom - r),
            radius: const Radius.circular(r),
          )
          ..lineTo(rect.left, rect.bottom - _arm);

    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _ScanOverlayPainter old) =>
      old.box != box || old.color != color;
}
