import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// One container holding both ambient readings, side by side:
/// humidity (left) and temperature (right).
class AmbientCard extends StatelessWidget {
  final double humidity;
  final bool humidityValid;
  final double temperature; // degrees Celsius
  final bool temperatureValid;

  const AmbientCard({
    super.key,
    required this.humidity,
    required this.humidityValid,
    required this.temperature,
    required this.temperatureValid,
  });

  // ---- status helpers -----------------------------------------------------

  static String _humidityStatus(double v) {
    if (v < 30) return 'Dry Air';
    if (v < 60) return 'Comfortable';
    return 'Humid';
  }

  static Color _humidityColor(BuildContext context, double v) {
    if (v < 30) return AppPalette.of(context).warning;
    if (v < 60) return AppPalette.of(context).success;
    return AppPalette.of(context).info;
  }

  static String _temperatureStatus(double v) {
    if (v < 15) return 'Cold';
    if (v < 30) return 'Comfortable';
    if (v < 35) return 'Warm';
    return 'Hot';
  }

  static Color _temperatureColor(BuildContext context, double v) {
    if (v < 15) return AppPalette.of(context).info;
    if (v < 30) return AppPalette.of(context).success;
    if (v < 35) return AppPalette.of(context).warning;
    return AppPalette.of(context).danger;
  }

  @override
  Widget build(BuildContext context) {
    final hum = humidity.clamp(0.0, 100.0).toDouble();

    return Container(
      decoration: AppPalette.of(context).panel,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Metric(
                  label: 'Humidity',
                  icon: Icons.air,
                  value: hum,
                  valid: humidityValid,
                  unit: '%RH',
                  decimals: 0,
                  min: 0,
                  max: 100,
                  statusText: _humidityStatus(hum),
                  color: _humidityColor(context, hum),
                ),
              ),
              Container(
                width: 1,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: AppPalette.of(context).ink.withValues(alpha: 0.15),
              ),
              Expanded(
                child: _Metric(
                  label: 'Temperature',
                  icon: Icons.thermostat,
                  value: temperature,
                  valid: temperatureValid,
                  unit: '\u00b0C',
                  decimals: 1,
                  min: 0,
                  max: 50,
                  statusText: _temperatureStatus(temperature),
                  color: _temperatureColor(context, temperature),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final IconData icon;
  final double value;
  final bool valid;
  final String unit;
  final int decimals;
  final double min; // bar range
  final double max;
  final String statusText;
  final Color color;

  const _Metric({
    required this.label,
    required this.icon,
    required this.value,
    required this.valid,
    required this.unit,
    required this.decimals,
    required this.min,
    required this.max,
    required this.statusText,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = valid ? color : Colors.grey;
    final status = valid ? statusText : 'No data';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, color: AppPalette.of(context).muted, size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppPalette.of(context).muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: valid ? value : 0.0),
          duration: const Duration(milliseconds: 500),
          builder: (context, animated, child) {
            final fraction =
                ((animated - min) / (max - min)).clamp(0.0, 1.0).toDouble();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: valid ? animated.toStringAsFixed(decimals) : '--',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: AppPalette.of(context).ink,
                        ),
                      ),
                      TextSpan(
                        text: ' $unit',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppPalette.of(
                            context,
                          ).ink.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    backgroundColor: AppPalette.of(
                      context,
                    ).surface.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            status,
            style: TextStyle(
              fontSize: 10,
              color: statusColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
