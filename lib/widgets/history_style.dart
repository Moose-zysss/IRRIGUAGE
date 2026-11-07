import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../providers/history_provider.dart';

/// Styles shared by the history chart and readings list.
class HistoryStyle {
  HistoryStyle._();

  static const Color moisture = Color(0xFF7FE3D6);
  static const Color humidity = Color(0xFFFF9800);
  static const Color pump = Color(0xFF5CC8FF);

  // Moisture below 30% is dry. Readings from 30% to below 70% are optimal.
  // Higher readings are wet.
  static const double dryBelow = 30;
  static const double wetFrom = 70;

  static const TextStyle title = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle label = TextStyle(color: Colors.white70, fontSize: 12);
  static const TextStyle caption = TextStyle(
    color: Colors.white60,
    fontSize: 11.5,
  );
  static const TextStyle value = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle note = TextStyle(
    color: Colors.white54,
    fontSize: 10.5,
  );

  static ({String label, Color color}) status(double m) {
    if (m < dryBelow) return (label: 'Dry', color: Colors.orange);
    if (m < wetFrom) return (label: 'Optimal', color: Colors.greenAccent);
    return (label: 'Wet', color: Colors.lightBlueAccent);
  }

  static BoxDecoration panel() => BoxDecoration(
    gradient: LinearGradient(
      colors: [Colors.teal, Colors.black.withValues(alpha: 0.5)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: Colors.teal.withValues(alpha: 0.3), width: 1),
    boxShadow: const [
      BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
    ],
  );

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

  /// Formats the start and end of a 10-minute recording window.
  static String windowLabel(MoistureRecord r) {
    final s = r.windowStart, e = r.timestamp;
    final sameHalf = (s.hour ~/ 12) == (e.hour ~/ 12);
    final start = DateFormat(sameHalf ? 'h:mm' : 'h:mm a').format(s);
    return '$start – ${DateFormat('h:mm a').format(e)}';
  }
}
