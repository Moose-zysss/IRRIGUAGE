import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// One 10-minute average written by the gateway to
/// `/history/{deviceId}/records/{windowStartEpoch}`.
///
/// Firestore fields: averageMoisture (int), averageHumidity (int, optional),
/// averageTemperature (int/double, optional, °C),
/// pumpStatus (bool: pump was on at any point in the window),
/// historyTimeStamp (Timestamp = END of the window).
class MoistureRecord {
  final String id;

  /// End of the 10-minute window (local time).
  final DateTime timestamp;
  final double averageMoisture;

  /// Null when the window had no valid humidity reading.
  final double? humidity;

  /// Air temperature in °C. Null when the window had no valid reading
  /// (also for records written before temperature was stored).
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

  /// Returns null for documents that don't have the required fields, so one
  /// malformed document can never break the whole screen.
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

  /// Upper bound: an interval counts as "on" if the pump ran at any moment in it.
  Duration get pumpTimeUpTo => HistoryProvider.windowLength * pumpIntervals;

  double get coverage => count / HistoryProvider.expectedPerDay;
}

// ============================================================ periods

enum ChartRange { hour, day, week, month }

/// A calendar period shown by the chart. `offset` 0 is the current hour /
/// day / week (Monday to Sunday) / month, 1 is the one before, and so on.
/// Records belong to a period when start < historyTimeStamp <= end.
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
    ChartRange.hour => 168, // one week of hours
    ChartRange.day => 90,
    ChartRange.week => 52,
    ChartRange.month => 24,
  };

  int get maxOffset => maxOffsetFor(range);

  bool get isCurrent => offset == 0;

  bool get includesNow => end.isAfter(DateTime.now());

  String get key => '${range.name}|${start.millisecondsSinceEpoch}';

  double get spanMinutes => end.difference(start).inMinutes.toDouble();

  /// Chart resolution. The gateway stores one record per 10 minutes; each
  /// chart point is the plain average of the records inside its slot:
  ///  - hour:  the raw 10-minute records (6 points)
  ///  - day:   one point per hour (up to 6 records each)
  ///  - week:  one point per calendar day (up to 144 records each)
  ///  - month: one point per calendar day (up to 144 records each)
  Duration get bucket => switch (range) {
    ChartRange.hour => windowLength10,
    ChartRange.day => const Duration(hours: 1),
    ChartRange.week => const Duration(days: 1),
    ChartRange.month => const Duration(days: 1),
  };

  /// Points further apart than this are not joined by a line (missing data).
  Duration get joinGap => switch (range) {
    ChartRange.hour => const Duration(minutes: 15), // one missing record breaks
    ChartRange.day => const Duration(minutes: 90), // one missing hour breaks
    ChartRange.week => const Duration(hours: 36), // one missing day breaks
    ChartRange.month => const Duration(hours: 36), // one missing day breaks
  };

  /// Distance between x-axis labels, in minutes.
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

/// Average of the records that fall into one chart slot.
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
  final bool pump; // pump was on at any time in this slot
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
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      // The live query window is fixed when it is created. After a long
      // uptime, slide it forward so the list does not grow without limit.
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

  List<MoistureRecord> _records = const []; // merged view, ascending
  List<MoistureRecord> _cloudRecords = const []; // Firestore only

  // Records read from the gateway over Bluetooth (not yet uploaded to the
  // cloud). Merged by id (= window start, same as the Firestore document id),
  // so a record present in both places is never shown twice.
  List<MoistureRecord> _bleRecords = const [];

  List<MoistureRecord> _withBle(List<MoistureRecord> base) {
    if (_bleRecords.isEmpty) return base;
    final ids = base.map((r) => r.id).toSet();
    final merged = [...base, ..._bleRecords.where((r) => !ids.contains(r.id))];
    merged.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return merged;
  }

  /// Called by SensorProvider with the gateway's pending records (BLE source).
  void setBleRecords(List<MoistureRecord> records) {
    _bleRecords = records;
    // Rebuild from the cloud list so dropped / uploaded BLE records vanish.
    _records = _withBle(_cloudRecords);
    notifyListeners();
  }

  // Period loading (week / month / older days). The live listener only covers
  // roughly the last 25 h; older periods are read once and cached.
  DateTime? _streamSince;
  int _dataVersion = 0;
  final Map<String, ({List<MoistureRecord> records, DateTime at})> _cache = {};
  final Map<String, Future<List<MoistureRecord>>> _inflight = {};

  /// Changes whenever cached periods are discarded (refresh / device change).
  int get dataVersion => _dataVersion;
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

  /// Forgets everything (used on sign-out so the next account on this phone
  /// never sees the previous user's history).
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

  /// True while the data comes from the on-device cache (offline).
  bool get fromCache => _fromCache;

  String? get error => _error;

  /// Query: only the recent window, ordered by the same field, so no
  /// composite index is required. Reads = the window once, then one per new
  /// record (Firestore keeps the listener incremental).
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

  /// Pull-to-refresh: force a read from the server.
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

  /// True when the live listener already holds every record of [p].
  bool canServeLive(ChartPeriod p) =>
      _streamSince != null && !p.start.isBefore(_streamSince!);

  List<MoistureRecord> liveFor(ChartPeriod p) =>
      _records
          .where(
            (r) => r.timestamp.isAfter(p.start) && !r.timestamp.isAfter(p.end),
          )
          .toList();

  /// One-off read of a period. Past periods are cached for the session;
  /// periods that include "now" are re-read after 2 minutes. Offline, the
  /// Firestore SDK answers from its local cache.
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
        lastPump = x.timestamp; // ascending, so the last one wins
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
