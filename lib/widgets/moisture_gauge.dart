import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class MoistureGauge extends StatelessWidget {
  final double averageMoisture;

  /// Gauge radius. Smaller values make the card more compact.
  final double radius;

  const MoistureGauge({
    super.key,
    required this.averageMoisture,
    this.radius = 70,
  });

  Color _gaugeColor(BuildContext context, double value) {
    if (value < 30) return AppPalette.of(context).warning;
    if (value < 70) return AppPalette.of(context).success;
    return AppPalette.of(context).info;
  }

  @override
  Widget build(BuildContext context) {
    final value = averageMoisture.clamp(0.0, 100.0);
    final gaugeColor = _gaugeColor(context, value);
    final strokeWidth = radius * 0.12;

    return Container(
      decoration: AppPalette.of(context).panel,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Average Soil Moisture',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppPalette.of(context).muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Circular Gauge – rotated to start from bottom
            Stack(
              alignment: Alignment.center,
              children: [
                Transform.rotate(
                  angle: 180 * 3.14159 / 180,
                  // -90 degrees (clockwise from bottom)
                  child: SizedBox(
                    width: radius * 2,
                    height: radius * 2,
                    child: CircularProgressIndicator(
                      value: value / 100,
                      strokeWidth: strokeWidth,
                      backgroundColor: AppPalette.of(
                        context,
                      ).surface.withValues(alpha: 0.3),
                      valueColor: AlwaysStoppedAnimation<Color>(gaugeColor),
                    ),
                  ),
                ),
                Column(
                  children: [
                    Text(
                      '${value.toInt()}',
                      style: TextStyle(
                        fontSize: radius * 0.71,
                        fontWeight: FontWeight.bold,
                        color: AppPalette.of(context).ink,
                      ),
                    ),
                    Text(
                      '%',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppPalette.of(
                          context,
                        ).ink.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
