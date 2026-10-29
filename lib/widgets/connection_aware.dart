import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/connection_service.dart';
import '../providers/sensor_provider.dart';

/// Shows a red bar when the connection to the device is LOST unexpectedly.
/// It stays quiet when the user disconnected or signed out on purpose, and
/// when nobody is signed in (Welcome / Sign-in screens).
class ConnectionAwareWidget extends StatefulWidget {
  final Widget child;
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey;

  const ConnectionAwareWidget({
    super.key,
    required this.child,
    required this.scaffoldMessengerKey,
  });

  @override
  State<ConnectionAwareWidget> createState() => _ConnectionAwareWidgetState();
}

class _ConnectionAwareWidgetState extends State<ConnectionAwareWidget> {
  bool _snackBarShowing = false;

  @override
  Widget build(BuildContext context) {
    return Consumer<SensorProvider>(
      builder: (context, sensorProvider, child) {
        final bool shouldShow =
            sensorProvider.hasEverConnected &&
            !sensorProvider.isConnected &&
            !ConnectionService().userDisconnected &&
            FirebaseAuth.instance.currentUser != null;

        if (shouldShow) {
          if (!_snackBarShowing) {
            _snackBarShowing = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              // Re-check: the state may have changed before this frame.
              if (_snackBarShowing) _showPersistentSnackBar();
            });
          }
        } else {
          if (_snackBarShowing) {
            _snackBarShowing = false;
            widget.scaffoldMessengerKey.currentState?.removeCurrentSnackBar();
          }
        }

        return widget.child;
      },
    );
  }

  void _showPersistentSnackBar() {
    widget.scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Row(
          children: const [
            Icon(Icons.wifi_off, color: Colors.white),
            SizedBox(width: 8),
            // The dashboard shows "--" while disconnected, not old values.
            Expanded(child: Text('Disconnected – live data unavailable')),
          ],
        ),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(days: 365),
        // The old "Retry" only showed a message and never reconnected, so it
        // is a plain dismiss now. It stays hidden until the link recovers.
        action: SnackBarAction(
          label: 'Dismiss',
          textColor: Colors.white,
          onPressed: () {},
        ),
      ),
    );
  }
}
