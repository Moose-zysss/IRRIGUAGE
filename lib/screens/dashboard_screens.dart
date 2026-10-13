import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sensor_provider.dart';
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
          const SizedBox(height: 12), //
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bluetooth freshness banner (never shown for the remote source)
                    Consumer<SensorProvider>(
                      builder: (ctx, sensor, _) {
                        final notice = sensor.staleNotice;
                        if (notice == null) return const SizedBox.shrink();
                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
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
                    // Moisture Gauge
                    Center(
                      child: Consumer<SensorProvider>(
                        builder:
                            (ctx, sensor, _) =>
                            MoistureGauge(
                              averageMoisture: sensor.averageMoisture,
                            ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Soil Moisture Sensors (3 cards row)
                    _buildSectionTitle(
                      'Soil Moisture Sensors',
                      imagePath: 'assets/moisturizer.png',
                    ),
                    const SizedBox(height: 12),
                    Consumer<SensorProvider>(
                      builder:
                          (ctx, sensor, _) =>
                          Row(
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
                    const SizedBox(height: 28),

                    // Ambient Humidity (full‑width card)
                    _buildSectionTitle(
                      'Ambient Humidity',
                      imagePath: 'assets/temp_sensor.png',
                    ),
                    const SizedBox(height: 12),
                    Consumer<SensorProvider>(
                      builder:
                          (ctx, sensor, _) =>
                          SensorCard(
                            title: 'Humidity Sensor',
                            moisture: sensor.humidity,
                            icon: Icons.sensors_rounded,
                            isHumidity: true,
                            unavailable: !sensor.humidityValid,
                          ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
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
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}