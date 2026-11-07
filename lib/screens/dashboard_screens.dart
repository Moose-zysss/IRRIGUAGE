import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sensor_provider.dart';
import '../widgets/ambient_card.dart';
import '../widgets/app_header.dart';
import '../widgets/gradient_background.dart';
import '../widgets/moisture_gauge.dart';
import '../widgets/sensor_card.dart';
import '../widgets/shimmer.dart';

class TealPalette {
  static const Color deep = Color(0xFF0B3B3F);
  static const Color medium = Color(0xFF1E6A6F);
  static const Color vibrant = Color(0xFF2E9E9E);
  static const Color light = Color(0xFF4FD1C5);
  static const Color mist = Color(0xFF81E6D9);
  static const Color pale = Color(0xFFB2F5EA);
}

class DashboardScreen extends StatefulWidget {
  final User user;

  const DashboardScreen({super.key, required this.user});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  /// Minimum time to show placeholders so a quick response doesn't cause a
  /// flash.
  static const Duration _minSkeleton = Duration(milliseconds: 600);

  /// After this timeout, show the cards with missing readings even if the
  /// gateway hasn't answered.
  static const Duration _maxSkeleton = Duration(seconds: 8);

  late final SensorProvider _sensor;
  bool _loading = false;
  bool _gaveUp = false;
  DateTime? _shownAt;
  Timer? _holdTimer;
  Timer? _maxTimer;

  @override
  void initState() {
    super.initState();
    // The provider also enters its loading state when it reconnects over
    // Bluetooth.
    _sensor = context.read<SensorProvider>()..addListener(_sync);
    if (_sensor.isLoading) {
      _loading = true;
      _shownAt = DateTime.now();
      _maxTimer = Timer(_maxSkeleton, _onTimeLimit);
    }
  }

  void _onTimeLimit() {
    _gaveUp = true;
    _sync();
  }

  void _sync() {
    if (!mounted) return;

    final providerLoading = _sensor.isLoading;
    if (!providerLoading) {
      _gaveUp = false;
      _maxTimer?.cancel();
      _maxTimer = null;
    }

    if (providerLoading && !_gaveUp) {
      _holdTimer?.cancel();
      _holdTimer = null;
      if (!_loading) {
        _shownAt = DateTime.now();
        _maxTimer?.cancel();
        _maxTimer = Timer(_maxSkeleton, _onTimeLimit);
        setState(() => _loading = true);
      }
    } else if (_loading) {
      final wait = _minSkeleton - DateTime.now().difference(_shownAt!);
      if (wait <= Duration.zero) {
        _hide();
      } else {
        _holdTimer ??= Timer(wait, _hide);
      }
    }
  }

  void _hide() {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (mounted && _loading) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _sensor.removeListener(_sync);
    _holdTimer?.cancel();
    _maxTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Column(
        children: [
          const AppHeader(),
          const SizedBox(height: 16),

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
                        child: _buildContent(_loading),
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

  // Keep the cards in the layout so each placeholder has the same size as the
  // card it replaces.

  Widget _buildContent(bool loading) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SkeletonSlot(
          loading: loading,
          skeleton: const _GaugeSkeleton(),
          child: SizedBox(
            width: double.infinity,
            child: Consumer<SensorProvider>(
              builder:
                  (ctx, sensor, _) => MoistureGauge(
                    averageMoisture: sensor.averageMoisture,
                    radius: 66,
                  ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        _sectionTitle('Soil Moisture Sensors'),
        const SizedBox(height: 8),
        _SkeletonSlot(
          loading: loading,
          skeleton: const _SensorRowSkeleton(),
          child: Consumer<SensorProvider>(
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
        ),
        const SizedBox(height: 14),

        _sectionTitle('Ambient Conditions'),
        const SizedBox(height: 8),
        _SkeletonSlot(
          loading: loading,
          skeleton: const _AmbientSkeleton(),
          child: Consumer<SensorProvider>(
            builder:
                (ctx, sensor, _) => AmbientCard(
                  humidity: sensor.humidity,
                  humidityValid: sensor.humidityValid,
                  temperature: sensor.temperature,
                  temperatureValid: sensor.temperatureValid,
                ),
          ),
        ),
      ],
    );
  }
}

Widget _sectionTitle(String title) {
  return Text(
    title,
    style: const TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      color: Colors.white,
      letterSpacing: 0.3,
    ),
  );
}

/// Sizes the placeholder from [child] and disables interaction with the hidden
/// card during loading.
class _SkeletonSlot extends StatelessWidget {
  const _SkeletonSlot({
    required this.loading,
    required this.skeleton,
    required this.child,
  });

  final bool loading;
  final Widget skeleton;
  final Widget child;

  static const Duration _fade = Duration(milliseconds: 350);

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IgnorePointer(
          ignoring: loading,
          child: AnimatedOpacity(
            opacity: loading ? 0 : 1,
            duration: _fade,
            curve: Curves.easeOut,
            child: child,
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: _fade,
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              layoutBuilder:
                  (current, previous) => Stack(
                    fit: StackFit.expand,
                    children: [...previous, if (current != null) current],
                  ),
              child:
                  loading
                      ? KeyedSubtree(
                        key: const ValueKey('skeleton'),
                        child: skeleton,
                      )
                      : const SizedBox.shrink(key: ValueKey('empty')),
            ),
          ),
        ),
      ],
    );
  }
}

class _GaugeSkeleton extends StatelessWidget {
  const _GaugeSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading sensor readings',
      child: ExcludeSemantics(
        child: Shimmer(
          child: SizedBox.expand(
            child: SkeletonPanel(
              radius: 26,
              padding: const EdgeInsets.fromLTRB(16, 19, 16, 19),
              child: const Column(
                children: [
                  SkeletonBox(width: 170, height: 14),
                  SizedBox(height: 12),
                  Expanded(child: Center(child: _FittedCircle(maxSize: 146))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Share the animation so the highlight moves across all three cards together.
class _SensorRowSkeleton extends StatelessWidget {
  const _SensorRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Shimmer(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              const Expanded(child: _SensorPanelSkeleton()),
            ],
          ],
        ),
      ),
    );
  }
}

class _SensorPanelSkeleton extends StatelessWidget {
  const _SensorPanelSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonPanel(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 15),
      child: Column(
        children: const [
          Row(
            children: [
              SkeletonBox.circle(size: 14),
              SizedBox(width: 6),
              Expanded(child: SkeletonBox(height: 12)),
            ],
          ),
          SizedBox(height: 8),
          Expanded(child: Center(child: _FittedCircle(maxSize: 80))),
          SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SkeletonBox.circle(size: 8),
              SizedBox(width: 6),
              SkeletonBox(width: 58, height: 21, radius: 11),
            ],
          ),
        ],
      ),
    );
  }
}

class _AmbientSkeleton extends StatelessWidget {
  const _AmbientSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Shimmer(
        child: SizedBox.expand(
          child: SkeletonPanel(
            radius: 26,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 15),
            child: Row(
              children: [
                const Expanded(child: _AmbientHalfSkeleton()),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                const Expanded(child: _AmbientHalfSkeleton()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AmbientHalfSkeleton extends StatelessWidget {
  const _AmbientHalfSkeleton();

  @override
  Widget build(BuildContext context) {
    // Scale the gaps with the card height to avoid overflow on small screens.
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SkeletonBox.circle(size: 14),
            SizedBox(width: 8),
            SkeletonBox(width: 70, height: 12),
          ],
        ),
        Spacer(flex: 28),
        SkeletonBox(width: 96, height: 22, radius: 8),
        Spacer(flex: 14),
        SkeletonBox(height: 6, radius: 3),
        Spacer(flex: 10),
        SkeletonBox(width: 60, height: 21, radius: 11),
      ],
    );
  }
}

/// Fits a circular placeholder within both available dimensions, up to
/// [maxSize].
class _FittedCircle extends StatelessWidget {
  const _FittedCircle({required this.maxSize});

  final double maxSize;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        var size = maxSize;
        if (constraints.maxWidth.isFinite && constraints.maxWidth < size) {
          size = constraints.maxWidth;
        }
        if (constraints.maxHeight.isFinite && constraints.maxHeight < size) {
          size = constraints.maxHeight;
        }
        return SkeletonBox.circle(size: size);
      },
    );
  }
}
