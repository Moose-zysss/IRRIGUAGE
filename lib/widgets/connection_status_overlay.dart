// Combines Firestore, internet probe and gateway status for the bar above the
// navigation tabs.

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

/// Record equality prevents repeat updates for identical statuses.
typedef ConnectionStatus =
    ({
      ConnectionIssue issue,
      String message,
      bool busy,
      bool canReconnect,
    });

ConnectionStatus _status(
  ConnectionIssue issue,
  String message, {
  bool busy = false,
  bool canReconnect = false,
}) => (issue: issue, message: message, busy: busy, canReconnect: canReconnect);

bool _isInternetIssue(ConnectionIssue i) =>
    i == ConnectionIssue.noInternet || i == ConnectionIssue.slowInternet;

class ConnectionStatusController extends ChangeNotifier {
  ConnectionStatusController._();

  static final ConnectionStatusController instance =
      ConnectionStatusController._();

  /// Minimum time a problem must persist before the bar appears.
  static const Duration showDelay = Duration(seconds: 5);

  final InternetMonitor _internet = InternetMonitor.instance;
  final BleGatewayService _ble = BleGatewayService();
  final ConnectionService _connection = ConnectionService();

  SensorProvider? _sensor;
  bool _started = false;
  bool _foreground = true;

  ConnectionStatus? _shown;
  ConnectionStatus? _pending; // Held until the display delay expires.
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

  // Current connection problem, or null if the connection is healthy.

  ConnectionStatus? _compute() {
    final s = _sensor;
    if (s == null) return null;

    switch (s.dataSource) {
      case 'bluetooth':
        // Local Bluetooth readings only depend on the gateway connection.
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

        // A Firestore server response confirms internet access even if the
        // probe endpoint is blocked.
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
          if (q == InternetQuality.none) {
            return _status(ConnectionIssue.noInternet, AppMessages.noInternet);
          }
          // The probe succeeded, but Firestore still cannot reach its server.
          if (q == InternetQuality.slow ||
              (s.isOffline && q == InternetQuality.good)) {
            return _status(
              ConnectionIssue.slowInternet,
              AppMessages.slowInternet,
            );
          }
          if (s.isOffline) return null; // Wait for the first probe.
        }

        // The server is reachable but has no usable device readings.
        if (s.remoteNoData) {
          return _status(
            ConnectionIssue.deviceDisconnected,
            AppMessages.deviceNoData,
          );
        }
        return null;

      default:
        // Warn after an unexpected disconnect. Suppress the warning after
        // sign-out or a manual disconnect.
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

  void evaluate() {
    _internet.setActive(_foreground && _sensor?.dataSource == 'remote');

    final next = _compute();

    // Clear both visible and pending warnings as soon as the connection
    // recovers.
    if (next == null) {
      _delayTimer?.cancel();
      _pending = null;
      _setShown(null);
      return;
    }

    // Refresh the message for the current problem without restarting the timer.
    if (_shown != null && _shown!.issue == next.issue) {
      _delayTimer?.cancel();
      _pending = null;
      _setShown(next);
      return;
    }

    // Update a visible network warning immediately when the cause changes.
    if (_shown != null &&
        _isInternetIssue(_shown!.issue) &&
        _isInternetIssue(next.issue)) {
      _delayTimer?.cancel();
      _pending = null;
      _setShown(next);
      return;
    }

    // Wait for a new problem to persist before showing it.
    if (_pending == next) return;
    _pending = next;
    _delayTimer?.cancel();
    _delayTimer = Timer(showDelay, () {
      final waiting = _pending;
      _pending = null;
      if (waiting == null) return;
      // Check the cause again when the delay expires.
      if (_compute() == waiting) _setShown(waiting);
    });
  }

  void _setShown(ConnectionStatus? value) {
    if (_shown == value) return;
    _shown = value;
    // Schedule notifications after the current build.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
    } else {
      notifyListeners();
    }
  }
}

// Connects the controller to MaterialApp.builder.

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

/// Connection status strip shown above the bottom navigation bar.
class ConnectionStatusBar extends StatelessWidget {
  const ConnectionStatusBar({super.key});

  static Color colorFor(ConnectionIssue issue) => switch (issue) {
    ConnectionIssue.noInternet => AppNotice.colorOf(NoticeKind.error),
    ConnectionIssue.slowInternet => AppNotice.colorOf(NoticeKind.warning),
    ConnectionIssue.deviceDisconnected => AppNotice.colorOf(NoticeKind.info),
  };

  static IconData? _iconFor(ConnectionIssue issue) => switch (issue) {
    ConnectionIssue.noInternet => Icons.wifi_off_rounded,
    ConnectionIssue.slowInternet => Icons.network_check_rounded,
    ConnectionIssue.deviceDisconnected => null,
  };

  @override
  Widget build(BuildContext context) {
    // Hide the strip with the navigation bar while the keyboard is open.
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
