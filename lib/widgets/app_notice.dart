// Use AppNotice for feedback after an action and AppBanner for conditions that
// persist on one screen. ConnectionStatusOverlay handles link problems across
// the app. Use AppDialog when the user needs to respond.

import 'package:flutter/material.dart';

/// Root keys attached to MaterialApp in main.dart.
final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

enum NoticeKind { success, info, warning, error }

class AppNotice {
  AppNotice._();

  /// Background color for snackbars and the status bar.
  static Color colorOf(NoticeKind kind) => switch (kind) {
    NoticeKind.success => const Color(0xFF2E9E9E),
    NoticeKind.info => const Color(0xFF4B5563),
    NoticeKind.warning => const Color(0xFFC77D1A),
    NoticeKind.error => const Color(0xFFD64545),
  };

  /// Accent color for notices on dark backgrounds.
  static Color accentOf(NoticeKind kind) => switch (kind) {
    NoticeKind.success => Colors.greenAccent,
    NoticeKind.info => Colors.lightBlueAccent,
    NoticeKind.warning => Colors.orangeAccent,
    NoticeKind.error => Colors.redAccent,
  };

  static IconData iconOf(NoticeKind kind) => switch (kind) {
    NoticeKind.success => Icons.check_circle_outline_rounded,
    NoticeKind.info => Icons.info_outline_rounded,
    NoticeKind.warning => Icons.warning_amber_rounded,
    NoticeKind.error => Icons.error_outline_rounded,
  };

  static void success(String message) => show(message, kind: NoticeKind.success);

  static void info(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) => show(
    message,
    kind: NoticeKind.info,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  static void warning(String message) => show(message, kind: NoticeKind.warning);

  static void error(String message) => show(message, kind: NoticeKind.error);

  static void show(
    String message, {
    NoticeKind kind = NoticeKind.info,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = appMessengerKey.currentState;
    if (messenger == null) return;

    final hasAction = actionLabel != null && onAction != null;
    final duration =
        hasAction
            ? const Duration(seconds: 6)
            : switch (kind) {
              NoticeKind.error => const Duration(seconds: 5),
              NoticeKind.warning => const Duration(seconds: 4),
              _ => const Duration(seconds: 3),
            };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: colorOf(kind),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          duration: duration,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Row(
            children: [
              Icon(iconOf(kind), color: Colors.white, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ],
          ),
          action:
              hasAction
                  ? SnackBarAction(
                    label: actionLabel,
                    textColor: Colors.white,
                    onPressed: onAction,
                  )
                  : null,
        ),
      );
  }
}

/// Shows a notice on the screen for as long as its condition applies.
class AppBanner extends StatelessWidget {
  final NoticeKind kind;
  final String message;
  final IconData? icon;

  /// Replaces the icon with a progress indicator while an action is running.
  final bool busy;

  /// Scale factor inherited from the surrounding screen layout.
  final double scale;

  const AppBanner({
    super.key,
    required this.kind,
    required this.message,
    this.icon,
    this.busy = false,
    this.scale = 1,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppNotice.accentOf(kind);
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(12 * scale),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16 * scale),
          border: Border.all(color: accent.withValues(alpha: 0.6)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (busy)
              SizedBox(
                width: 18 * scale,
                height: 18 * scale,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: accent,
                ),
              )
            else
              Icon(
                icon ?? AppNotice.iconOf(kind),
                color: accent,
                size: 18 * scale,
              ),
            SizedBox(width: 10 * scale),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.5 * scale,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
