// lib/widgets/connection_actions.dart
//
// Connect / disconnect flows used by the header, Settings and the status bar,
// so all three behave and read exactly the same.

import 'package:flutter/material.dart';

import '../config/app_messages.dart';
import '../providers/connection_service.dart';
import 'app_notice.dart';
import 'app_ui.dart';
import 'connection_screen.dart';

class ConnectionActions {
  ConnectionActions._();

  /// Works from anywhere (status bar, snackbar action) via the root navigator.
  static void openConnectScreen() {
    appNavigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => const ConnectionScreen()),
    );
  }

  static Future<void> confirmDisconnect(BuildContext context) async {
    final ok = await AppDialog.confirm(
      context,
      title: 'Disconnect device?',
      message:
          'You’ll stop seeing live readings until you reconnect. '
          'Your saved settings aren’t changed.',
      confirmLabel: 'Disconnect',
      destructive: true,
    );
    if (!ok) return;

    // byUser: true, so the app does not report this as a lost connection.
    ConnectionService().disconnect(byUser: true);
    AppNotice.info(
      AppMessages.disconnected,
      actionLabel: 'Reconnect',
      onAction: openConnectScreen,
    );
  }
}
