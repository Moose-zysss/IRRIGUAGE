// lib/widgets/connection_status_overlay.dart
//
// A thin status bar that floats above the whole app (above every screen,
// page swipe, dialog-free route and the dashboard itself). It is mounted once
// through MaterialApp.builder, so navigation and swipes never move it.
//
// Three separate states, each with its own colour and text:
//   - No internet connection        (remote source only)
//   - Slow internet connection      (remote source only)
//   - Device disconnected           (Bluetooth gateway OR remote device)
//
// A problem must last [showDelay] (5 s) before the bar appears, so short
// blips never flash it. When the problem is gone the bar hides at once.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../providers/sensor_provider.dart';
import '../services/ble_gateway_service.dart';
import '../services/internet_monitor.dart';

enum ConnectionIssue { noInternet, slowInternet, deviceDisconnected }

/// Structural equality (record), so two identical statuses compare equal.
typedef _Status = ({ConnectionIssue issue, String message});

class ConnectionStatusOverlay extends StatefulWidget {
  final Widget child;

  const ConnectionStatusOverlay({super.key, required this.child});

  /// How long a problem must persist before the bar is shown.
  static const Duration showDelay = Duration(seconds: 5);

  static const Color _red = Color(0xFFD64545); // no internet
  static const Color _amber = Color(0xFFC77D1A); // slow internet
  static const Color _slate = Color(0xFF4B5563); // device disconnected

  static Color colorFor(ConnectionIssue issue) => switch (issue) {
    ConnectionIssue.noInternet => _red,
    ConnectionIssue.slowInternet => _amber,
    ConnectionIssue.deviceDisconnected => _slate,
  };

  @override
  State<ConnectionStatusOverlay> createState() =>
      _ConnectionStatusOverlayState();
}

class _ConnectionStatusOverlayState extends State<ConnectionStatusOverlay>
    with WidgetsBindingObserver {
  final InternetMonitor _internet = InternetMonitor.instance;
  final BleGatewayService _ble = BleGatewayService();
  SensorProvider? _sensor;

  bool _foreground = true;
  _Status? _shown; // what the bar currently displays
  _Status? _pending; // what is waiting out the delay
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _internet.addListener(_evaluate);
    _ble.addListener(_evaluate);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sensor = context.read<SensorProvider>();
    if (!identical(sensor, _sensor)) {
      _sensor?.removeListener(_evaluate);
      _sensor = sensor;
      sensor.addListener(_evaluate);
    }
    // Never start work (or setState) in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _evaluate());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _evaluate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _delayTimer?.cancel();
    _internet.removeListener(_evaluate);
    _ble.removeListener(_evaluate);
    _sensor?.removeListener(_evaluate);
    super.dispose();
  }

  // ------------------------------------------------------------------
  // What is wrong right now? (null = nothing)
  // ------------------------------------------------------------------

  _Status? _compute() {
    final s = _sensor;
    if (s == null) return null;

    switch (s.dataSource) {
      case 'bluetooth':
        // Bluetooth works without internet, so only the gateway matters.
        if (!_ble.isReady) {
          return (
            issue: ConnectionIssue.deviceDisconnected,
            message:
                _ble.state == BleLinkState.reconnecting
                    ? 'Bluetooth link lost - reconnecting...'
                    : 'Gateway disconnected (Bluetooth)',
          );
        }
        if (_ble.gatewayQuiet) {
          return (
            issue: ConnectionIssue.deviceDisconnected,
            message: 'Gateway is not responding (Bluetooth)',
          );
        }
        if (s.isStale) {
          return (
            issue: ConnectionIssue.deviceDisconnected,
            message: 'Sensors are not reporting (Bluetooth)',
          );
        }
        return null;

      case 'remote':
        // 1) Internet problems come first: they explain everything else.
        if (s.isOffline || _internet.quality == InternetQuality.none) {
          return (
            issue: ConnectionIssue.noInternet,
            message: 'No internet connection',
          );
        }
        if (_internet.quality == InternetQuality.slow) {
          return (
            issue: ConnectionIssue.slowInternet,
            message: 'Slow internet connection',
          );
        }
        // 2) Internet is fine but the device is not delivering data.
        if (s.remoteNoData) {
          return (
            issue: ConnectionIssue.deviceDisconnected,
            message: 'Device disconnected (Remote) - no data received',
          );
        }
        return null;

      default:
        return null; // no source selected: nothing to report
    }
  }

  // ------------------------------------------------------------------
  // Delay logic
  // ------------------------------------------------------------------

  void _evaluate() {
    if (!mounted) return;

    // Probe the internet only while it matters.
    _internet.setActive(_foreground && _sensor?.dataSource == 'remote');

    final next = _compute();

    // Problem gone: hide immediately and forget anything pending.
    if (next == null) {
      _delayTimer?.cancel();
      _pending = null;
      if (_shown != null) _update(() => _shown = null);
      return;
    }

    // Same kind of problem already on screen: just refresh its text.
    if (_shown != null && _shown!.issue == next.issue) {
      _delayTimer?.cancel();
      _pending = null;
      if (_shown != next) _update(() => _shown = next);
      return;
    }

    // New problem: it must persist for the full delay before it is shown.
    if (_pending == next) return;
    _pending = next;
    _delayTimer?.cancel();
    _delayTimer = Timer(ConnectionStatusOverlay.showDelay, () {
      final waiting = _pending;
      _pending = null;
      if (!mounted || waiting == null) return;
      // Show it only if it is still the current problem.
      if (_compute() == waiting) _update(() => _shown = waiting);
    });
  }

  void _update(VoidCallback change) {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks) {
      // Called while the framework is building: apply after the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(change);
      });
    } else {
      setState(change);
    }
  }

  // ------------------------------------------------------------------
  // UI
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    final status = _shown;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          // Purely visual: it never blocks taps or swipes underneath.
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder:
                  (child, animation) => SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 1),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
              child:
                  status == null
                      ? const SizedBox.shrink(key: ValueKey('none'))
                      : Material(
                        key: ValueKey(status.issue),
                        type: MaterialType.transparency,
                        child: Semantics(
                          liveRegion: true,
                          label: status.message,
                          child: Container(
                            width: double.infinity,
                            color: ConnectionStatusOverlay.colorFor(
                              status.issue,
                            ),
                            padding: EdgeInsets.fromLTRB(16, 3, 16, 3 + inset),
                            child: Text(
                              status.message,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ),
            ),
          ),
        ),
      ],
    );
  }
}
