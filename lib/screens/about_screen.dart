import 'package:flutter/material.dart';

import '../config/app_info.dart';
import '../widgets/app_ui.dart';
import '../widgets/terms_screen.dart';
import 'version_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SubPageScaffold(
      title: 'About',
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
        children: [
          const _Identity(),
          const SizedBox(height: 28),
          const AppSectionLabel('What it is'),
          const AppGlassCard(
            child: Text(
              'Irrigauge reads soil moisture and turns the pump on when the soil '
              'gets too dry. You choose the moisture level and how long the pump '
              'runs. The app shows what the sensors are reading and keeps a '
              'history, so you can adjust as you learn what your plants need.',
              style: TextStyle(fontSize: 14, color: Colors.white, height: 1.5),
            ),
          ),
          const SizedBox(height: 24),
          const AppSectionLabel('In the app'),
          const AppGlassCard(
            child: Column(
              children: [
                _Feature(
                  Icons.monitor_heart_outlined,
                  'Dashboard',
                  'Current soil moisture and irrigation status.',
                ),
                SizedBox(height: 14),
                _Feature(
                  Icons.tune_rounded,
                  'Threshold',
                  'Set the moisture level that starts watering, and how long the pump runs.',
                ),
                SizedBox(height: 14),
                _Feature(
                  Icons.history,
                  'History',
                  'Look back at past readings.',
                ),
                SizedBox(height: 14),
                _Feature(
                  Icons.notifications_active_outlined,
                  'Notifications',
                  'Turn app alerts on or off in Settings.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const AppSectionLabel('How it works'),
          const AppGlassCard(child: _HowItWorks()),
          const SizedBox(height: 24),
          const AppSectionLabel('Connecting'),
          const AppGlassCard(
            child: Column(
              children: [
                _Feature(
                  Icons.bluetooth_rounded,
                  'Bluetooth',
                  'A direct link when you’re near the gateway. No internet needed.',
                ),
                SizedBox(height: 14),
                _Feature(
                  Icons.cloud_outlined,
                  'Remote',
                  'Works from anywhere you have internet.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const AppSectionLabel('More'),
          AppGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                AppTile(
                  icon: Icons.new_releases_outlined,
                  title: 'Version & release notes',
                  trailingText: 'v${AppInfo.version}',
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const VersionScreen(),
                        ),
                      ),
                ),
                const AppDivider(),
                AppTile(
                  icon: Icons.description_outlined,
                  title: 'Terms of use',
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const TermsScreen()),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              '© ${DateTime.now().year} ${AppInfo.appName}. All rights reserved.',
              style: const TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ),
        ],
      ),
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 96,
          height: 96,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.2),
            border: Border.all(color: Colors.white24),
          ),
          child: Image.asset(
            'assets/logo.png',
            fit: BoxFit.contain,
            errorBuilder:
                (_, __, ___) =>
                    const Icon(Icons.water_drop, color: Colors.white, size: 44),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          AppInfo.appName,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          AppInfo.tagline,
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: Colors.greenAccent.withValues(alpha: 0.6),
            ),
          ),
          child: const Text(
            'Version ${AppInfo.version}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.greenAccent,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _Feature(this.icon, this.title, this.body);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIconBubble(icon: icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.white70,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shows how a moisture reading leads to a watering decision.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const steps = [
      (
        Icons.sensors_rounded,
        'Measure',
        'Sensors in the soil report how wet it is.',
      ),
      (
        Icons.rule_rounded,
        'Compare',
        'Each reading is checked against your threshold.',
      ),
      (
        Icons.water_drop_outlined,
        'Water',
        'If it’s too dry, the pump runs for the time you set, then stops.',
      ),
    ];

    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    AppIconBubble(icon: steps[i].$1),
                    if (i < steps.length - 1)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < steps.length - 1 ? 16 : 0,
                      top: 2,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i].$2,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          steps[i].$3,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
