import 'package:flutter/material.dart';

class MoistureGauge extends StatelessWidget {
  final double averageMoisture;

  /// Gauge radius. Smaller values make the card more compact.
  final double radius;

  const MoistureGauge({
    super.key,
    required this.averageMoisture,
    this.radius = 70,
  });

  Color _gaugeColor(double value) {
    if (value < 30) return Colors.orange;
    if (value < 70) return Colors.green;
    return Colors.blue;
  }

  @override
  Widget build(BuildContext context) {
    final value = averageMoisture.clamp(0.0, 100.0);
    final gaugeColor = _gaugeColor(value);
    final strokeWidth = radius * 0.12;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.teal.withOpacity(1.00),
            Colors.black.withOpacity(0.50),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.teal.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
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
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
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
                      backgroundColor: Colors.white.withOpacity(0.3),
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
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.7),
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
