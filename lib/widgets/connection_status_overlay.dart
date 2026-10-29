// lib/widgets/connection_status_overlay.dart
//
// The ONLY place that reports link problems. Three parts:
//
//   ConnectionStatusController  decides what is wrong (singleton, no UI)
//   ConnectionStatusOverlay     invisible host mounted once in
//                               MaterialApp.builder; keeps the controller fed
//   ConnectionStatusBar         the strip itself. MainNavigationScreen places
//                               it directly ABOVE the bottom navigation bar.
//
//   No internet connection      red    every endpoint failed, and Firestore
//                                      is not reaching the server either
//   Slow internet connection    amber  slow answers, or Firestore offline
//                                      while the probe still works
//   Device / Bluetooth / gateway problems and lost connections   slate
//
// "No internet" is only reported when nothing proves otherwise: if Firestore
// is delivering from the server, the internet works, whatever the probe says.
//
// A problem must last [showDelay] before the bar appears, so short blips never
// flash it. Moving between slow <-> none updates at once. When the problem is
// gone the bar hides at once. Wording: AppMessages. Colours: AppNotice.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../config/app_messages.dart';
import '../providers/connection_service.dart';
import '../providers/sensor_provider.dart';
import '../services/ble_gateway_service.dart';
import '../services/internet_monitor.dart';
import 'app_notice.dart';
import 'connection_actions.dart';

enum ConnectionIssue { noInternet, slowInternet, deviceDisconnected }

/// Structural equality (record), so two identical statuses compare equal.
typedef ConnectionStatus =
    ({
      ConnectionIssue issue,
      String message,
      bool busy, // show a spinner (reconnecting)
      bool canReconnect, // show the "Reconnect" action
    });

ConnectionStatus _status(
  ConnectionIssue issue,
  String message, {
  bool busy = false,
  bool canReconnect = false,
}) => (issue: issue, message: message, busy: busy, canReconnect: canReconnect);

bool _isInternetIssue(ConnectionIssue i) =>
    i == ConnectionIssue.noInternet || i == ConnectionIssue.slowInternet;

// ======================================================================
// Controller
// ======================================================================

class ConnectionStatusController extends ChangeNotifier {
  ConnectionStatusController._();

  static final ConnectionStatusController instance =
      ConnectionStatusController._();

  /// How long a problem must persist before the bar is shown.
  static const Duration showDelay = Duration(seconds: 5);

  final InternetMonitor _internet = InternetMonitor.instance;
  final BleGatewayService _ble = BleGatewayService();
  final ConnectionService _connection = ConnectionService();

  SensorProvider? _sensor;
  bool _started = false;
  bool _foreground = true;

  ConnectionStatus? _shown; // what the bar currently displays
  ConnectionStatus? _pending; // what is waiting out the delay
  Timer? _delayTimer;

  ConnectionStatus? get shown => _shown;

  void start() {
    if (_started) return;
    _started = true;
    _internet.addListener(evaluate);
    _ble.addListener(evaluate);
    _connection.addListener(evaluate);
  }

  void attach(SensorProvider sensor) {
    if (identical(sensor, _sensor)) return;
    _sensor?.removeListener(evaluate);
    _sensor = sensor;
    sensor.addListener(evaluate);
    evaluate();
  }

  void detach() {
    _sensor?.removeListener(evaluate);
    _sensor = null;
    _delayTimer?.cancel();
    _pending = null;
  }

  void setForeground(bool value) {
    _foreground = value;
    evaluate();
  }

  // ------------------------------------------------------------------
  // What is wrong right now? (null = nothing)
  // ------------------------------------------------------------------

  ConnectionStatus? _compute() {
    final s = _sensor;
    if (s == null) return null;

    switch (s.dataSource) {
      case 'bluetooth':
        // Bluetooth works without internet, so only the gateway matters.
        if (!_ble.isReady) {
          return _ble.state == BleLinkState.reconnecting
              ? _status(
                ConnectionIssue.deviceDisconnected,
                AppMessages.bleReconnecting,
                busy: true,
              )
              : _status(
                ConnectionIssue.deviceDisconnected,
                AppMessages.bleDisconnected,
                canReconnect: true,
              );
        }
        if (_ble.gatewayQuiet) {
          return _status(
            ConnectionIssue.deviceDisconnected,
            AppMessages.gatewayQuiet,
          );
        }
        if (s.isStale) {
          return _status(
            ConnectionIssue.deviceDisconnected,
            AppMessages.sensorsSilent,
          );
        }
        return null;

      case 'remote':
        final q = _internet.quality;

        // Firestore has answered from the SERVER: the internet works, whatever
        // the probe says (a probe endpoint can be blocked or rewritten).
        final serverReachable =
            !s.isOffline && (s.isConnected || s.remoteNoData);

        if (serverReachable) {
          if (q == InternetQuality.slow) {
            return _status(
              ConnectionIssue.slowInternet,
              AppMessages.slowInternet,
            );
          }
        } else {
          // Nothing proves the internet works.
          if (q == InternetQuality.none) {
            return _status(ConnectionIssue.noInternet, AppMessages.noInternet);
          }
          // Reachable but Firestore is not getting through = slow / unstable.
          if (q == InternetQuality.slow ||
              (s.isOffline && q == InternetQuality.good)) {
            return _status(
              ConnectionIssue.slowInternet,
              AppMessages.slowInternet,
            );
          }
          if (s.isOffline) return null; // first probe still running
        }

        // Internet is fine but the device is not delivering data.
        if (s.remoteNoData) {
          return _status(
            ConnectionIssue.deviceDisconnected,
            AppMessages.deviceNoData,
          );
        }
        return null;

      default:
        // No source any more. Report it only when the link was LOST (for
        // example Bluetooth gave up reconnecting), never after the user
        // disconnected or signed out on purpose.
        if (s.hasEverConnected &&
            !_connection.userDisconnected &&
            FirebaseAuth.instance.currentUser != null) {
          return _status(
            ConnectionIssue.deviceDisconnected,
            AppMessages.deviceDisconnected,
            canReconnect: true,
          );
        }
        return null;
    }
  }

  // ------------------------------------------------------------------
  // Delay logic
  // ------------------------------------------------------------------

  void evaluate() {
    // Probe the internet only while it matters.
    _internet.setActive(_foreground && _sensor?.dataSource == 'remote');

    final next = _compute();

    // Problem gone: hide immediately and forget anything pending.
    if (next == null) {
      _delayTimer?.cancel();
      _pending = null;
      _setShown(null);
      return;
    }

    // Same kind of problem already on screen: just refresh its text.
    if (_shown != null && _shown!.issue == next.issue) {
      _delayTimer?.cancel();
      _pending = null;
      _setShown(next);
      return;
    }

    // Slow <-> none while the bar is up: switch at once, so the user never
    // reads a stale cause.
    if (_shown != null &&
        _isInternetIssue(_shown!.issue) &&
        _isInternetIssue(next.issue)) {
      _delayTimer?.cancel();
      _pending = null;
      _setShown(next);
      return;
    }

    // New problem: it must persist for the full delay before it is shown.
    if (_pending == next) return;
    _pending = next;
    _delayTimer?.cancel();
    _delayTimer = Timer(showDelay, () {
      final waiting = _pending;
      _pending = null;
      if (waiting == null) return;
      // Show it only if it is still the current problem.
      if (_compute() == waiting) _setShown(waiting);
    });
  }

  void _setShown(ConnectionStatus? value) {
    if (_shown == value) return;
    _shown = value;
    // Never notify in the middle of a build.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
    } else {
      notifyListeners();
    }
  }
}

// ======================================================================
// Host (no UI): mounted once in MaterialApp.builder
// ======================================================================

class ConnectionStatusOverlay extends StatefulWidget {
  final Widget child;

  const ConnectionStatusOverlay({super.key, required this.child});

  @override
  State<ConnectionStatusOverlay> createState() =>
      _ConnectionStatusOverlayState();
}

class _ConnectionStatusOverlayState extends State<ConnectionStatusOverlay>
    with WidgetsBindingObserver {
  final ConnectionStatusController _controller =
      ConnectionStatusController.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sensor = context.read<SensorProvider>();
    // Never start work in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.attach(sensor);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.setForeground(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ======================================================================
// The strip
// ======================================================================

/// Place this directly above the bottom navigation bar.
class ConnectionStatusBar extends StatelessWidget {
  const ConnectionStatusBar({super.key});

  static Color colorFor(ConnectionIssue issue) => switch (issue) {
    ConnectionIssue.noInternet => AppNotice.colorOf(NoticeKind.error),
    ConnectionIssue.slowInternet => AppNotice.colorOf(NoticeKind.warning),
    ConnectionIssue.deviceDisconnected => AppNotice.colorOf(NoticeKind.info),
  };

  /// Different icon per condition, so "slow" and "no internet" differ at a glance.
  static IconData? _iconFor(ConnectionIssue issue) => switch (issue) {
    ConnectionIssue.noInternet => Icons.wifi_off_rounded,
    ConnectionIssue.slowInternet => Icons.network_check_rounded,
    ConnectionIssue.deviceDisconnected => null,
  };

  @override
  Widget build(BuildContext context) {
    // While the keyboard is open the navigation bar is hidden under it, and so
    // is this bar.
    final keyboardUp = MediaQuery.viewInsetsOf(context).bottom > 0;

    return ListenableBuilder(
      listenable: ConnectionStatusController.instance,
      builder: (context, _) {
        final status = ConnectionStatusController.instance.shown;
        if (status == null || keyboardUp) return const SizedBox.shrink();
        final icon = _iconFor(status.issue);

        return Material(
          color: colorFor(status.issue),
          child: Semantics(
            liveRegion: true,
            label: status.message,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (status.busy) ...[
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ] else if (icon != null) ...[
                    Icon(icon, size: 14, color: Colors.white),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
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
                  if (status.canReconnect)
                    TextButton(
                      onPressed: ConnectionActions.openConnectScreen,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      child: const Text('Reconnect'),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
