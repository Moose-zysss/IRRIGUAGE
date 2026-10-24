import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sensor_provider.dart';
import '../widgets/ambient_card.dart';
import '../widgets/app_header.dart';
import '../widgets/gradient_background.dart';
import '../widgets/moisture_gauge.dart';
import '../widgets/sensor_card.dart';

class TealPalette {
  static const Color deep = Color(0xFF0B3B3F);
  static const Color medium = Color(0xFF1E6A6F);
  static const Color vibrant = Color(0xFF2E9E9E);
  static const Color light = Color(0xFF4FD1C5);
  static const Color mist = Color(0xFF81E6D9);
  static const Color pale = Color(0xFFB2F5EA);
}

class DashboardScreen extends StatelessWidget {
  final User user;

  const DashboardScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Column(
        children: [
          const AppHeader(),
          const SizedBox(height: 16),

          // Bluetooth freshness banner (never shown for the remote source).
          // Kept outside the scroll area so it is always visible.
          Consumer<SensorProvider>(
            builder: (ctx, sensor, _) {
              final notice = sensor.staleNotice;
              if (notice == null) return const SizedBox.shrink();
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.orangeAccent),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.orangeAccent,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        notice,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // Tight spacing, and FittedBox scales the whole page down if it is
          // still taller than the screen, so it always fits without scrolling.
          Expanded(
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: constraints.maxWidth - 32,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Moisture gauge (compact)
                            SizedBox(
                              width: double.infinity,
                              child: Consumer<SensorProvider>(
                                builder:
                                    (ctx, sensor, _) => MoistureGauge(
                                      averageMoisture: sensor.averageMoisture,
                                      radius: 66,
                                    ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Soil moisture sensors (3 cards in a row)
                            _buildSectionTitle(
                              'Soil Moisture Sensors',
                              imagePath: 'assets/moisturizer.png',
                            ),
                            const SizedBox(height: 8),
                            Consumer<SensorProvider>(
                              builder:
                                  (ctx, sensor, _) => Row(
                                    children: [
                                      Expanded(
                                        child: SensorCard(
                                          title: 'Sensor 1',
                                          moisture: sensor.soilMoisture1,
                                          icon: Icons.sensors,
                                          pumpActive: sensor.pump1Active,
                                          unavailable: !sensor.sensor1Valid,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: SensorCard(
                                          title: 'Sensor 2',
                                          moisture: sensor.soilMoisture2,
                                          icon: Icons.sensors,
                                          pumpActive: sensor.pump2Active,
                                          unavailable: !sensor.sensor2Valid,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: SensorCard(
                                          title: 'Sensor 3',
                                          moisture: sensor.soilMoisture3,
                                          icon: Icons.sensors,
                                          pumpActive: sensor.pump3Active,
                                          unavailable: !sensor.sensor3Valid,
                                        ),
                                      ),
                                    ],
                                  ),
                            ),
                            const SizedBox(height: 14),

                            // Humidity + temperature in ONE container
                            _buildSectionTitle(
                              'Ambient Conditions',
                              imagePath: 'assets/temp_sensor.png',
                            ),
                            const SizedBox(height: 8),
                            Consumer<SensorProvider>(
                              builder:
                                  (ctx, sensor, _) => AmbientCard(
                                    humidity: sensor.humidity,
                                    humidityValid: sensor.humidityValid,
                                    temperature: sensor.temperature,
                                    temperatureValid: sensor.temperatureValid,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, {required String imagePath}) {
    return Row(
      children: [
        Image.asset(imagePath, width: 20, height: 20, color: TealPalette.light),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}
