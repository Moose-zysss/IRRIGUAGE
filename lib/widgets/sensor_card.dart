import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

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

  Color _getStatusColor(BuildContext context, double value) {
    if (isTemperature) {
      if (value < 15) return AppPalette.of(context).info;
      if (value < 30) return AppPalette.of(context).success;
      if (value < 35) return AppPalette.of(context).warning;
      return AppPalette.of(context).danger;
    }
    if (isHumidity) {
      if (value < 30) return AppPalette.of(context).warning;
      if (value < 60) return AppPalette.of(context).success;
      return AppPalette.of(context).info;
    }
    if (value < 30) return AppPalette.of(context).warning;
    if (value < 70) return AppPalette.of(context).success;
    return AppPalette.of(context).info;
  }

  @override
  Widget build(BuildContext context) {
    // Temperature is a real reading in deg C (can be negative / above 100 is
    // impossible but not clamped to a percentage); the others are percentages.
    final double value =
        isTemperature ? moisture : moisture.clamp(0.0, 100.0).toDouble();
    final statusColor =
        unavailable ? Colors.grey : _getStatusColor(context, value);
    final statusText = unavailable ? 'No data' : _getStatus(value);
    final displayValue = value.toInt();

    return Container(
      decoration: AppPalette.of(context).panel,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child:
            (isHumidity || isTemperature)
                ? _buildHumidityContent(
                  context,
                  value,
                  displayValue,
                  statusColor,
                  statusText,
                )
                : _buildSoilContent(
                  context,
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
    BuildContext context,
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
            Icon(icon, color: AppPalette.of(context).muted, size: 18),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppPalette.of(context).muted,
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
                      backgroundColor: AppPalette.of(
                        context,
                      ).surface.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                    ),
                  ),
                ),
                Column(
                  children: [
                    Text(
                      (unavailable ? '--' : '$animatedPercent'),
                      style: TextStyle(
                        fontSize: 22,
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
                color:
                    pumpActive
                        ? AppPalette.of(context).success
                        : AppPalette.of(context).muted,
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
    BuildContext context,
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
                Icon(icon, color: AppPalette.of(context).muted, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppPalette.of(context).muted,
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
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppPalette.of(context).ink,
                        ),
                      ),
                      TextSpan(
                        text: isTemperature ? '°C' : '%',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.normal,
                          color: AppPalette.of(
                            context,
                          ).ink.withValues(alpha: 0.7),
                        ),
                      ),
                      if (!isTemperature)
                        TextSpan(
                          text: ' RH',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.normal,
                            color: AppPalette.of(
                              context,
                            ).ink.withValues(alpha: 0.8),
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
                      backgroundColor: AppPalette.of(
                        context,
                      ).surface.withValues(alpha: 0.2),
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
