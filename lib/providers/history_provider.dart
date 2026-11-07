import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// A gateway average for one 10-minute window. The Firestore document ID is the
/// window's start time in epoch seconds. Its timestamp marks the end.
class MoistureRecord {
  final String id;

  /// Local time when the window ended.
  final DateTime timestamp;
  final double averageMoisture;

  /// Null if the gateway received no humidity reading during this window.
  final double? humidity;

  /// Temperature in degrees Celsius, or null for missing readings and older
  /// records.
  final double? temperature;
  final bool pumpActive;

  const MoistureRecord({
    required this.id,
    required this.timestamp,
    required this.averageMoisture,
    required this.humidity,
    this.temperature,
    required this.pumpActive,
  });

  DateTime get windowStart => timestamp.subtract(HistoryProvider.windowLength);

  /// Returns null if a required field is missing so other records can still
  /// load.
  static MoistureRecord? fromMap(String id, Map<String, dynamic> data) {
    final ts = data['historyTimeStamp'];
    final moisture = data['averageMoisture'];
    if (ts is! Timestamp || moisture is! num) return null;

    final humidity = data['averageHumidity'];
    final temperature = data['averageTemperature'];
    final pump = data['pumpStatus'];
    return MoistureRecord(
      id: id,
      timestamp: ts.toDate(),
      averageMoisture: moisture.toDouble(),
      humidity: humidity is num ? humidity.toDouble() : null,
      temperature: temperature is num ? temperature.toDouble() : null,
      // Older records use one bit per pump. Any set bit means a pump ran.
      pumpActive: pump is bool ? pump : (pump is num && pump != 0),
    );
  }
}

/// Readings and pump activity over the past 24 hours.
class HistoryStats {
  final int count;
  final double avgMoisture;
  final double? avgHumidity;
  final double? avgTemperature;
  final MoistureRecord lowest;
  final MoistureRecord highest;
  final int pumpIntervals;
  final DateTime? lastPump;

  const HistoryStats({
    required this.count,
    required this.avgMoisture,
    required this.avgHumidity,
    this.avgTemperature,
    required this.lowest,
    required this.highest,
    required this.pumpIntervals,
    required this.lastPump,
  });

  /// Counts the full interval even if the pump ran for only part of it.
  Duration get pumpTimeUpTo => HistoryProvider.windowLength * pumpIntervals;

  double get coverage => count / HistoryProvider.expectedPerDay;
}

enum ChartRange { hour, day, week, month }

/// An offset of zero selects the current period. Larger offsets go back in
/// time. Weeks start on Monday. A reading at a period boundary belongs to the
/// period that ends there.
class ChartPeriod {
  const ChartPeriod._(this.range, this.offset, this.start, this.end);

  factory ChartPeriod(ChartRange range, int offset, {DateTime? now}) {
    final n = now ?? DateTime.now();
    switch (range) {
      case ChartRange.hour:
        final s = DateTime(n.year, n.month, n.day, n.hour - offset);
        return ChartPeriod._(
          range,
          offset,
          s,
          DateTime(s.year, s.month, s.day, s.hour + 1),
        );
      case ChartRange.day:
        final s = DateTime(n.year, n.month, n.day - offset);
        return ChartPeriod._(
          range,
          offset,
          s,
          DateTime(s.year, s.month, s.day + 1),
        );
      case ChartRange.week:
        final s = DateTime(
          n.year,
          n.month,
          n.day - (n.weekday - 1) - 7 * offset,
        );
        return ChartPeriod._(
          range,
          offset,
          s,
          DateTime(s.year, s.month, s.day + 7),
        );
      case ChartRange.month:
        final s = DateTime(n.year, n.month - offset, 1);
        return ChartPeriod._(
          range,
          offset,
          s,
          DateTime(s.year, s.month + 1, 1),
        );
    }
  }

  final ChartRange range;
  final int offset;
  final DateTime start;
  final DateTime end;

  static int maxOffsetFor(ChartRange r) => switch (r) {
    ChartRange.hour => 168, // Seven days of hourly periods.
    ChartRange.day => 90,
    ChartRange.week => 52,
    ChartRange.month => 24,
  };

  int get maxOffset => maxOffsetFor(range);

  bool get isCurrent => offset == 0;

  bool get includesNow => end.isAfter(DateTime.now());

  String get key => '${range.name}|${start.millisecondsSinceEpoch}';

  double get spanMinutes => end.difference(start).inMinutes.toDouble();

  /// Hourly charts show 10-minute averages. Daily charts group readings by
  /// hour. Weekly and monthly charts group them by day.
  Duration get bucket => switch (range) {
    ChartRange.hour => windowLength10,
    ChartRange.day => const Duration(hours: 1),
    ChartRange.week => const Duration(days: 1),
    ChartRange.month => const Duration(days: 1),
  };

  /// Leave a gap in the line when readings are farther apart than this.
  Duration get joinGap => switch (range) {
    ChartRange.hour => const Duration(minutes: 15),
    ChartRange.day => const Duration(minutes: 90),
    ChartRange.week => const Duration(hours: 36),
    ChartRange.month => const Duration(hours: 36),
  };

  /// Minutes between labels on the time axis.
  double get tickMinutes => switch (range) {
    ChartRange.hour => 10,
    ChartRange.day => 240,
    ChartRange.week => 1440,
    ChartRange.month => 7 * 1440,
  };

  static const Duration windowLength10 = Duration(minutes: 10);

  String get title {
    switch (range) {
      case ChartRange.hour:
        if (offset == 0) return 'This hour';
        if (offset == 1) return 'Previous hour';
        return DateFormat('h a').format(start);
      case ChartRange.day:
        if (offset == 0) return 'Today';
        if (offset == 1) return 'Yesterday';
        return DateFormat('EEEE').format(start);
      case ChartRange.week:
        if (offset == 0) return 'This week';
        if (offset == 1) return 'Last week';
        return '$offset weeks ago';
      case ChartRange.month:
        if (offset == 0) return 'This month';
        if (offset == 1) return 'Last month';
        return DateFormat('MMMM').format(start);
    }
  }

  String get subtitle {
    final last = end.subtract(const Duration(days: 1));
    switch (range) {
      case ChartRange.hour:
        return '${DateFormat('MMM d').format(start)}, '
            '${DateFormat('h:mm').format(start)} – '
            '${DateFormat('h:mm a').format(end)}';
      case ChartRange.day:
        return DateFormat('MMM d, y').format(start);
      case ChartRange.week:
        return '${DateFormat('MMM d').format(start)} – ${DateFormat('MMM d, y').format(last)}';
      case ChartRange.month:
        return DateFormat('MMMM y').format(start);
    }
  }
}

/// Readings averaged over one chart interval.
class ChartBucket {
  const ChartBucket({
    required this.start,
    required this.end,
    required this.moisture,
    required this.humidity,
    this.temperature,
    required this.pump,
    required this.count,
  });

  final DateTime start;
  final DateTime end;
  final double moisture;
  final double? humidity;
  final double? temperature;
  final bool pump; // True if any pump ran during the interval.
  final int count;

  DateTime get center => start.add(end.difference(start) ~/ 2);
}

List<ChartBucket> buildBuckets(
  List<MoistureRecord> records,
  ChartPeriod period,
) {
  if (records.isEmpty) return const [];
  final minutes = period.bucket.inMinutes;
  final groups = <int, List<MoistureRecord>>{};
  for (final r in records) {
    var i = r.windowStart.difference(period.start).inMinutes ~/ minutes;
    if (i < 0) i = 0;
    (groups[i] ??= <MoistureRecord>[]).add(r);
  }
  final keys = groups.keys.toList()..sort();
  return [
    for (final k in keys)
      () {
        final g = groups[k]!;
        final start = period.start.add(Duration(minutes: k * minutes));
        double m = 0, h = 0, t = 0;
        int hc = 0, tc = 0;
        bool pump = false;
        for (final r in g) {
          m += r.averageMoisture;
          if (r.humidity != null) {
            h += r.humidity!;
            hc++;
          }
          if (r.temperature != null) {
            t += r.temperature!;
            tc++;
          }
          pump = pump || r.pumpActive;
        }
        return ChartBucket(
          start: start,
          end: start.add(period.bucket),
          moisture: m / g.length,
          humidity: hc == 0 ? null : h / hc,
          temperature: tc == 0 ? null : t / tc,
          pump: pump,
          count: g.length,
        );
      }(),
  ];
}

class HistoryProvider extends ChangeNotifier {
  static const Duration windowLength = Duration(minutes: 10);
  static const Duration chartSpan = Duration(hours: 24);

  /// Maximum expected gap between consecutive records.
  static const Duration maxGap = Duration(minutes: 15);

  /// Age at which the last record becomes stale.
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
      _loading = false;
    } else {
      _subscribe();
    }
    // Update relative times and the 24-hour summary as the clock advances.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      // Move the query start forward periodically to limit how many records the
      // listener keeps.
      final since = _streamSince;
      if (_deviceId.isNotEmpty &&
          since != null &&
          DateTime.now().difference(since) > const Duration(hours: 30)) {
        _subscribe();
      }
      notifyListeners();
    });
  }

  final FirebaseFirestore _db;
  String _deviceId;
  final String collection;
  final String subcollection;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  Timer? _ticker;

  List<MoistureRecord> _records = const []; // Both sources, oldest first.
  List<MoistureRecord> _cloudRecords = const [];

  // Pending Bluetooth records use the same window ID as their Firestore copies,
  // so an uploaded record appears only once.
  List<MoistureRecord> _bleRecords = const [];

  List<MoistureRecord> _withBle(List<MoistureRecord> base) {
    if (_bleRecords.isEmpty) return base;
    final ids = base.map((r) => r.id).toSet();
    final merged = [...base, ..._bleRecords.where((r) => !ids.contains(r.id))];
    merged.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return merged;
  }

  /// Updates history with records waiting for upload on the gateway.
  void setBleRecords(List<MoistureRecord> records) {
    _bleRecords = records;
    // Rebuild the list so it drops records removed from the gateway queue.
    _records = _withBle(_cloudRecords);
    notifyListeners();
  }

  // The live query covers about 25 hours. Fetch older periods on demand.
  DateTime? _streamSince;
  int _dataVersion = 0;
  final Map<String, ({List<MoistureRecord> records, DateTime at})> _cache = {};
  final Map<String, Future<List<MoistureRecord>>> _inflight = {};

  /// Changes when a refresh or device switch clears the period cache.
  int get dataVersion => _dataVersion;
  bool _loading = true;
  bool _fromCache = false;
  String? _error;

  String get deviceId => _deviceId;

  /// Keeps the last device selected after a disconnect so its history stays
  /// available offline.
  void setDevice(String id) {
    if (id.isEmpty || id == _deviceId) return;
    _deviceId = id;
    _records = const [];
    _cloudRecords = const [];
    _bleRecords = const [];
    _cache.clear();
    _inflight.clear();
    _dataVersion++;
    _loading = true;
    _error = null;
    _subscribe();
    notifyListeners();
  }

  /// Clears account history on sign-out.
  void reset() {
    _sub?.cancel();
    _sub = null;
    _deviceId = '';
    _records = const [];
    _cloudRecords = const [];
    _bleRecords = const [];
    _cache.clear();
    _inflight.clear();
    _dataVersion++;
    _streamSince = null;
    _loading = false;
    _fromCache = false;
    _error = null;
    notifyListeners();
  }

  bool get loading => _loading;

  /// Whether Firestore supplied the data from its local cache.
  bool get fromCache => _fromCache;

  String? get error => _error;

  /// Filter and sort by timestamp so Firestore can serve the live window with
  /// one field index.
  Query<Map<String, dynamic>> _query() {
    final since = DateTime.now().subtract(chartSpan + const Duration(hours: 1));
    _streamSince = since;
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
    _cloudRecords = list;
    _records = _withBle(list);
    _loading = false;
    _error = null;
    _fromCache = snap.metadata.isFromCache;
    notifyListeners();
  }

  /// Requests fresh records from the server on pull-to-refresh.
  Future<void> refresh() async {
    if (_deviceId.isEmpty) return;
    _cache.clear();
    _inflight.clear();
    _dataVersion++;
    try {
      final snap = await _query().get(const GetOptions(source: Source.server));
      _apply(snap);
    } catch (e) {
      _error = e.toString();
      _loading = false;
      notifyListeners();
    }
  }

  /// Whether the live query covers all of [p].
  bool canServeLive(ChartPeriod p) =>
      _streamSince != null && !p.start.isBefore(_streamSince!);

  List<MoistureRecord> liveFor(ChartPeriod p) =>
      _records
          .where(
            (r) => r.timestamp.isAfter(p.start) && !r.timestamp.isAfter(p.end),
          )
          .toList();

  /// Caches past periods for the session. Periods that include the current time can be
  /// fetched again after two minutes. Offline reads use the Firestore cache.
  Future<List<MoistureRecord>> loadPeriod(ChartPeriod p, {bool force = false}) {
    if (_deviceId.isEmpty) return Future.value(const []);
    if (canServeLive(p)) return Future.value(liveFor(p));

    final key = '$_deviceId|${p.key}';
    final cached = _cache[key];
    if (!force && cached != null) {
      final fresh =
          !p.includesNow ||
          DateTime.now().difference(cached.at) < const Duration(minutes: 2);
      if (fresh) return Future.value(cached.records);
    }
    if (!force && _inflight.containsKey(key)) return _inflight[key]!;

    final future = () async {
      final snap =
          await _db
              .collection(collection)
              .doc(_deviceId)
              .collection(subcollection)
              .where(
                'historyTimeStamp',
                isGreaterThan: Timestamp.fromDate(p.start),
              )
              .where(
                'historyTimeStamp',
                isLessThanOrEqualTo: Timestamp.fromDate(p.end),
              )
              .orderBy('historyTimeStamp')
              .get();
      final list = <MoistureRecord>[];
      for (final d in snap.docs) {
        final r = MoistureRecord.fromMap(d.id, d.data());
        if (r != null) list.add(r);
      }
      list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      _cache[key] = (records: list, at: DateTime.now());
      return list;
    }();
    _inflight[key] = future;
    future.whenComplete(() => _inflight.remove(key)).ignore();
    return future;
  }

  /// All fetched records, most recent first.
  List<MoistureRecord> get history => _records.reversed.toList();

  /// Records from the past 24 hours, oldest first.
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

    double sum = 0, humSum = 0, tempSum = 0;
    int humCount = 0, tempCount = 0, pump = 0;
    var lo = r.first, hi = r.first;
    DateTime? lastPump;
    for (final x in r) {
      sum += x.averageMoisture;
      if (x.humidity != null) {
        humSum += x.humidity!;
        humCount++;
      }
      if (x.temperature != null) {
        tempSum += x.temperature!;
        tempCount++;
      }
      if (x.averageMoisture < lo.averageMoisture) lo = x;
      if (x.averageMoisture > hi.averageMoisture) hi = x;
      if (x.pumpActive) {
        pump++;
        lastPump = x.timestamp; // Later readings replace earlier pump times.
      }
    }
    return HistoryStats(
      count: r.length,
      avgMoisture: sum / r.length,
      avgHumidity: humCount == 0 ? null : humSum / humCount,
      avgTemperature: tempCount == 0 ? null : tempSum / tempCount,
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
