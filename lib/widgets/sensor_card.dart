import 'package:flutter/material.dart';

class SensorCard extends StatelessWidget {
  final String title;
  final double moisture;
  final IconData icon;
  final bool isHumidity;
  final bool isTemperature;
  final bool pumpActive;

  /// True when the sensor is not reporting: shows "--" instead of a value.
  final bool unavailable;

  const SensorCard({
    super.key,
    required this.title,
    required this.moisture,
    required this.icon,
    this.isHumidity = false,
    this.isTemperature = false,
    this.pumpActive = false,
    this.unavailable = false,
  });

  String _getStatus(double value) {
    if (isTemperature) {
      if (value < 15) return 'Cold';
      if (value < 30) return 'Comfortable';
      if (value < 35) return 'Warm';
      return 'Hot';
    }
    if (isHumidity) {
      if (value < 30) return 'Dry Air';
      if (value < 60) return 'Comfortable';
      return 'Humid';
    }
    if (value < 30) return 'Dry';
    if (value < 70) return 'Moist';
    return 'Wet';
  }

  Color _getStatusColor(double value) {
    if (isTemperature) {
      if (value < 15) return Colors.lightBlueAccent;
      if (value < 30) return Colors.green;
      if (value < 35) return Colors.orange;
      return Colors.red;
    }
    if (isHumidity) {
      if (value < 30) return Colors.orange;
      if (value < 60) return Colors.green;
      return Colors.blue;
    }
    if (value < 30) return Colors.orange;
    if (value < 70) return Colors.green;
    return Colors.blue;
  }

  @override
  Widget build(BuildContext context) {
    // Temperature is a real reading in deg C (can be negative / above 100 is
    // impossible but not clamped to a percentage); the others are percentages.
    final double value =
        isTemperature ? moisture : moisture.clamp(0.0, 100.0).toDouble();
    final statusColor = unavailable ? Colors.grey : _getStatusColor(value);
    final statusText = unavailable ? 'No data' : _getStatus(value);
    final displayValue = value.toInt();

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.teal, Colors.black],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child:
            (isHumidity || isTemperature)
                ? _buildHumidityContent(
                  value,
                  displayValue,
                  statusColor,
                  statusText,
                )
                : _buildSoilContent(
                  value,
                  displayValue,
                  statusColor,
                  statusText,
                ),
      ),
    );
  }

  // Soil moisture: circular gauge with animated progress and percentage
  Widget _buildSoilContent(
    double value,
    int displayValue,
    Color statusColor,
    String statusText,
  ) {
    return Column(
      children: [
        // Title row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: Colors.white70, size: 18),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white70,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Animated circular gauge + percentage
        TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: 0.0,
            end: unavailable ? 0.0 : value / 100,
          ),
          duration: const Duration(milliseconds: 500),
          builder: (context, animatedValue, child) {
            final animatedPercent = (animatedValue * 100).toInt();
            return Stack(
              alignment: Alignment.center,
              children: [
                Transform.rotate(
                  angle: 180 * 3.14159 / 180,
                  child: SizedBox(
                    width: 70,
                    height: 70,
                    child: CircularProgressIndicator(
                      value: animatedValue,
                      strokeWidth: 6,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                    ),
                  ),
                ),
                Column(
                  children: [
                    Text(
                      (unavailable ? '--' : '$animatedPercent'),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        // Status row (pump dot + status text)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: pumpActive ? Colors.green : Colors.grey.shade600,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  fontSize: 10,
                  color: statusColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Humidity card: animated horizontal bar and percentage
  Widget _buildHumidityContent(
    double value,
    int displayValue,
    Color statusColor,
    String statusText,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white70, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  fontSize: 10,
                  color: statusColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Animated percentage + progress bar
        TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: 0.0,
            end:
                unavailable
                    ? 0.0
                    : isTemperature
                    ? (value / 50).clamp(0.0, 1.0).toDouble()
                    : value / 100,
          ),
          duration: const Duration(milliseconds: 500),
          builder: (context, animatedValue, child) {
            final animatedPercent = (animatedValue * 100).toInt();
            return Row(
              children: [
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text:
                            unavailable
                                ? '--'
                                : isTemperature
                                ? value.toStringAsFixed(1)
                                : '$animatedPercent',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      TextSpan(
                        text: isTemperature ? '°C' : '%',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.normal,
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                      if (!isTemperature)
                        TextSpan(
                          text: ' RH',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.normal,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: animatedValue,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                      minHeight: 10,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
