import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/connection_service.dart';
import '../providers/sensor_provider.dart';

/// Reports unexpected device disconnects during a signed-in session.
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
              // Check the connection again after the frame before displaying
              // the notice.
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
            Expanded(child: Text('Disconnected – live data unavailable')),
          ],
        ),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(days: 365),
        // Keep the dismissed warning hidden until the connection recovers.
        action: SnackBarAction(
          label: 'Dismiss',
          textColor: Colors.white,
          onPressed: () {},
        ),
      ),
    );
  }
}
