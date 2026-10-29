import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:intl/intl.dart';

import '../providers/history_provider.dart';

/// Shared look for the history chart and the readings page.
class HistoryStyle {
  HistoryStyle._();

  static Color moisture(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light
          ? const Color(0xFF176E70)
          : const Color(0xFF7FE3D6);
  static Color humidity(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light
          ? const Color(0xFF9A5700)
          : const Color(0xFFFFB35C);
  static Color pump(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light
          ? const Color(0xFF176B99)
          : const Color(0xFF5CC8FF);

  // Below 30 dry, 30 to 70 optimal, 70 and above wet.
  static const double dryBelow = 30;
  static const double wetFrom = 70;

  // One set of text styles so every card reads the same.
  static TextStyle title(BuildContext context) => TextStyle(
    color: AppPalette.of(context).ink,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );
  static TextStyle label(BuildContext context) =>
      TextStyle(color: AppPalette.of(context).muted, fontSize: 12);
  static TextStyle caption(BuildContext context) =>
      TextStyle(color: AppPalette.of(context).muted, fontSize: 11.5);
  static TextStyle value(BuildContext context) => TextStyle(
    color: AppPalette.of(context).ink,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  static TextStyle note(BuildContext context) =>
      TextStyle(color: AppPalette.of(context).muted, fontSize: 10.5);

  static ({String label, Color color}) status(double m) {
    if (m < dryBelow) return (label: 'Dry', color: Colors.orange);
    if (m < wetFrom) return (label: 'Optimal', color: Color(0xFF23875D));
    return (label: 'Wet', color: Colors.lightBlueAccent);
  }

  static BoxDecoration panel(BuildContext context) =>
      AppPalette.of(context).panel;

  static String ago(Duration d) {
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) {
      final m = d.inMinutes % 60;
      return m == 0 ? '${d.inHours} h ago' : '${d.inHours} h $m min ago';
    }
    return '${d.inDays} day${d.inDays > 1 ? 's' : ''} ago';
  }

  static String duration(Duration d) {
    if (d.inMinutes < 60) return '${d.inMinutes} min';
    final m = d.inMinutes % 60;
    return m == 0 ? '${d.inHours} h' : '${d.inHours} h $m min';
  }

  /// "2:10 – 2:20 PM" for a 10-minute record.
  static String windowLabel(MoistureRecord r) {
    final s = r.windowStart, e = r.timestamp;
    final sameHalf = (s.hour ~/ 12) == (e.hour ~/ 12);
    final start = DateFormat(sameHalf ? 'h:mm' : 'h:mm a').format(s);
    return '$start – ${DateFormat('h:mm a').format(e)}';
  }
}
