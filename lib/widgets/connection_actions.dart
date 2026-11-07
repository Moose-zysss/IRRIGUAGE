// Connection actions shared by settings, the header and the status bar.

import 'package:flutter/material.dart';

import '../config/app_messages.dart';
import '../providers/connection_service.dart';
import 'app_notice.dart';
import 'app_ui.dart';
import 'connection_screen.dart';

class ConnectionActions {
  ConnectionActions._();

  /// Uses the root navigator so a snackbar or status action can open the
  /// connection screen.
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

    // Mark the disconnect as intentional so it doesn't trigger a lost-link
    // warning.
    ConnectionService().disconnect(byUser: true);
    AppNotice.info(
      AppMessages.disconnected,
      actionLabel: 'Reconnect',
      onAction: openConnectScreen,
    );
  }
}
