import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// One 10-minute average written by the gateway to
/// `/history/{deviceId}/records/{windowStartEpoch}`.
///
/// Firestore fields: averageMoisture (int), averageHumidity (int, optional),
/// pumpStatus (bool: pump was on at any point in the window),
/// historyTimeStamp (Timestamp = END of the window).
class MoistureRecord {
  final String id;

  /// End of the 10-minute window (local time).
  final DateTime timestamp;
  final double averageMoisture;

  /// Null when the window had no valid humidity reading.
  final double? humidity;
  final bool pumpActive;

  const MoistureRecord({
    required this.id,
    required this.timestamp,
    required this.averageMoisture,
    required this.humidity,
    required this.pumpActive,
  });

  DateTime get windowStart => timestamp.subtract(HistoryProvider.windowLength);

  /// Returns null for documents that don't have the required fields, so one
  /// malformed document can never break the whole screen.
  static MoistureRecord? fromMap(String id, Map<String, dynamic> data) {
    final ts = data['historyTimeStamp'];
    final moisture = data['averageMoisture'];
    if (ts is! Timestamp || moisture is! num) return null;

    final humidity = data['averageHumidity'];
    final pump = data['pumpStatus'];
    return MoistureRecord(
      id: id,
      timestamp: ts.toDate(),
      averageMoisture: moisture.toDouble(),
      humidity: humidity is num ? humidity.toDouble() : null,
      // Older test records stored a pump bitmask (int); treat non-zero as on.
      pumpActive: pump is bool ? pump : (pump is num && pump != 0),
    );
  }
}

/// Summary of the last 24 hours.
class HistoryStats {
  final int count;
  final double avgMoisture;
  final double? avgHumidity;
  final MoistureRecord lowest;
  final MoistureRecord highest;
  final int pumpIntervals;
  final DateTime? lastPump;

  const HistoryStats({
    required this.count,
    required this.avgMoisture,
    required this.avgHumidity,
    required this.lowest,
    required this.highest,
    required this.pumpIntervals,
    required this.lastPump,
  });

  /// Upper bound: an interval counts as "on" if the pump ran at any moment in it.
  Duration get pumpTimeUpTo => HistoryProvider.windowLength * pumpIntervals;

  double get coverage => count / HistoryProvider.expectedPerDay;
}

class HistoryProvider extends ChangeNotifier {
  static const Duration windowLength = Duration(minutes: 10);
  static const Duration chartSpan = Duration(hours: 24);

  /// A missing window leaves a gap larger than this between two records.
  static const Duration maxGap = Duration(minutes: 15);

  /// The latest record is considered stale after this long.
  static const Duration staleAfter = Duration(minutes: 25);
  static const int expectedPerDay = 144;

  HistoryProvider({
    FirebaseFirestore? firestore,
    String deviceId = '',
    this.collection = 'history',
    this.subcollection = 'records',
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _deviceId = deviceId {
    if (_deviceId.isEmpty) {
      _loading = false; // wait for setDevice()
    } else {
      _subscribe();
    }
    // Re-evaluate "x minutes ago", staleness and the rolling 24 h window.
    _ticker = Timer.periodic(
      const Duration(minutes: 1),
      (_) => notifyListeners(),
    );
  }

  final FirebaseFirestore _db;
  String _deviceId;
  final String collection;
  final String subcollection;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  Timer? _ticker;

  List<MoistureRecord> _records = const []; // ascending by timestamp
  bool _loading = true;
  bool _fromCache = false;
  String? _error;

  String get deviceId => _deviceId;

  /// Called by SensorProvider when the connected device is known or changes.
  /// The last device is kept when the app disconnects, so cached history
  /// stays visible offline.
  void setDevice(String id) {
    if (id.isEmpty || id == _deviceId) return;
    _deviceId = id;
    _records = const [];
    _loading = true;
    _error = null;
    _subscribe();
    notifyListeners();
  }

  bool get loading => _loading;

  /// True while the data comes from the on-device cache (offline).
  bool get fromCache => _fromCache;

  String? get error => _error;

  /// Query: only the recent window, ordered by the same field, so no
  /// composite index is required. Reads = the window once, then one per new
  /// record (Firestore keeps the listener incremental).
  Query<Map<String, dynamic>> _query() {
    final since = DateTime.now().subtract(chartSpan + const Duration(hours: 1));
    return _db
        .collection(collection)
        .doc(_deviceId)
        .collection(subcollection)
        .where(
          'historyTimeStamp',
          isGreaterThanOrEqualTo: Timestamp.fromDate(since),
        )
        .orderBy('historyTimeStamp');
  }

  void _subscribe() {
    _sub?.cancel();
    _sub = _query().snapshots().listen(
      _apply,
      onError: (Object e) {
        _error = e.toString();
        _loading = false;
        notifyListeners();
      },
    );
  }

  void _apply(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = <MoistureRecord>[];
    for (final doc in snap.docs) {
      final r = MoistureRecord.fromMap(doc.id, doc.data());
      if (r != null) list.add(r);
    }
    list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    _records = list;
    _loading = false;
    _error = null;
    _fromCache = snap.metadata.isFromCache;
    notifyListeners();
  }

  /// Pull-to-refresh: force a read from the server.
  Future<void> refresh() async {
    if (_deviceId.isEmpty) return;
    try {
      final snap = await _query().get(const GetOptions(source: Source.server));
      _apply(snap);
    } catch (e) {
      _error = e.toString();
      _loading = false;
      notifyListeners();
    }
  }

  /// Newest first, everything fetched (about the last 25 h).
  List<MoistureRecord> get history => _records.reversed.toList();

  /// Chronological, exactly the last 24 hours.
  List<MoistureRecord> get last24h {
    final cutoff = DateTime.now().subtract(chartSpan);
    return _records.where((r) => r.timestamp.isAfter(cutoff)).toList();
  }

  MoistureRecord? get latest => _records.isEmpty ? null : _records.last;

  bool get isStale {
    final l = latest;
    return l == null || DateTime.now().difference(l.timestamp) > staleAfter;
  }

  HistoryStats? get stats {
    final r = last24h;
    if (r.isEmpty) return null;

    double sum = 0, humSum = 0;
    int humCount = 0, pump = 0;
    var lo = r.first, hi = r.first;
    DateTime? lastPump;
    for (final x in r) {
      sum += x.averageMoisture;
      if (x.humidity != null) {
        humSum += x.humidity!;
        humCount++;
      }
      if (x.averageMoisture < lo.averageMoisture) lo = x;
      if (x.averageMoisture > hi.averageMoisture) hi = x;
      if (x.pumpActive) {
        pump++;
        lastPump = x.timestamp; // ascending, so the last one wins
      }
    }
    return HistoryStats(
      count: r.length,
      avgMoisture: sum / r.length,
      avgHumidity: humCount == 0 ? null : humSum / humCount,
      lowest: lo,
      highest: hi,
      pumpIntervals: pump,
      lastPump: lastPump,
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }
}
