import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irriguage/providers/history_provider.dart';

MoistureRecord _rec(
  DateTime end,
  double m, {
  double? h,
  double? t,
  bool pump = false,
}) => MoistureRecord(
  id: '${end.millisecondsSinceEpoch}',
  timestamp: end,
  averageMoisture: m,
  humidity: h,
  temperature: t,
  pumpActive: pump,
);

void main() {
  group('MoistureRecord.fromMap', () {
    final ts = Timestamp.fromDate(DateTime(2026, 10, 28, 12));

    test('parses a complete document', () {
      final r = MoistureRecord.fromMap('a', {
        'historyTimeStamp': ts,
        'averageMoisture': 41,
        'averageHumidity': 60,
        'averageTemperature': 27.5,
        'pumpStatus': true,
      })!;
      expect(r.averageMoisture, 41.0);
      expect(r.humidity, 60.0);
      expect(r.temperature, 27.5);
      expect(r.pumpActive, isTrue);
      expect(r.timestamp, DateTime(2026, 10, 28, 12));
      expect(r.windowStart, DateTime(2026, 10, 28, 11, 50));
    });

    test('returns null when required fields are missing or wrong', () {
      expect(MoistureRecord.fromMap('a', {'averageMoisture': 41}), isNull);
      expect(MoistureRecord.fromMap('a', {'historyTimeStamp': ts}), isNull);
      expect(
        MoistureRecord.fromMap('a', {
          'historyTimeStamp': ts,
          'averageMoisture': 'wet',
        }),
        isNull,
      );
    });

    test('optional fields become null, old pump bitmask still works', () {
      final r = MoistureRecord.fromMap('a', {
        'historyTimeStamp': ts,
        'averageMoisture': 30,
        'averageHumidity': 'n/a',
        'pumpStatus': 5, // legacy bitmask
      })!;
      expect(r.humidity, isNull);
      expect(r.temperature, isNull);
      expect(r.pumpActive, isTrue);

      final off = MoistureRecord.fromMap('a', {
        'historyTimeStamp': ts,
        'averageMoisture': 30,
        'pumpStatus': 0,
      })!;
      expect(off.pumpActive, isFalse);
    });
  });

  group('ChartPeriod', () {
    // Wednesday 28 Oct 2026, 15:30
    final now = DateTime(2026, 10, 28, 15, 30);

    test('day', () {
      final p = ChartPeriod(ChartRange.day, 0, now: now);
      expect(p.start, DateTime(2026, 10, 28));
      expect(p.end, DateTime(2026, 10, 29));
      expect(p.isCurrent, isTrue);
      expect(ChartPeriod(ChartRange.day, 1, now: now).start,
          DateTime(2026, 10, 27));
    });

    test('hour', () {
      final p = ChartPeriod(ChartRange.hour, 1, now: now);
      expect(p.start, DateTime(2026, 10, 28, 14));
      expect(p.end, DateTime(2026, 10, 28, 15));
    });

    test('week runs Monday to Sunday', () {
      final p = ChartPeriod(ChartRange.week, 0, now: now);
      expect(p.start, DateTime(2026, 10, 26)); // Monday
      expect(p.start.weekday, DateTime.monday);
      expect(p.end, DateTime(2026, 11, 2));
      expect(ChartPeriod(ChartRange.week, 1, now: now).start,
          DateTime(2026, 10, 19));
    });

    test('month, including going back across a year', () {
      final p = ChartPeriod(ChartRange.month, 1, now: now);
      expect(p.start, DateTime(2026, 9, 1));
      expect(p.end, DateTime(2026, 10, 1));
      final jan = ChartPeriod(ChartRange.month, 1, now: DateTime(2026, 1, 15));
      expect(jan.start, DateTime(2025, 12, 1));
    });

    test('keys are unique per period and range', () {
      final a = ChartPeriod(ChartRange.day, 0, now: now).key;
      final b = ChartPeriod(ChartRange.day, 1, now: now).key;
      final c = ChartPeriod(ChartRange.week, 0, now: now).key;
      expect({a, b, c}.length, 3);
    });
  });

  group('buildBuckets', () {
    final period = ChartPeriod(
      ChartRange.day,
      0,
      now: DateTime(2026, 10, 28, 15),
    );

    test('empty input gives no buckets', () {
      expect(buildBuckets(const [], period), isEmpty);
    });

    test('averages records that share an hour', () {
      final buckets = buildBuckets([
        // windows 10:00-10:10 and 10:10-10:20 -> same hour slot
        _rec(DateTime(2026, 10, 28, 10, 10), 40, h: 60, pump: true),
        _rec(DateTime(2026, 10, 28, 10, 20), 50),
        // window 11:00-11:10 -> next slot
        _rec(DateTime(2026, 10, 28, 11, 10), 70, t: 28),
      ], period);

      expect(buckets.length, 2);

      final first = buckets[0];
      expect(first.count, 2);
      expect(first.moisture, 45);
      expect(first.humidity, 60); // averaged over the readings that had one
      expect(first.temperature, isNull);
      expect(first.pump, isTrue);
      expect(first.start, DateTime(2026, 10, 28, 10));
      expect(first.end, DateTime(2026, 10, 28, 11));
      expect(first.center, DateTime(2026, 10, 28, 10, 30));

      final second = buckets[1];
      expect(second.count, 1);
      expect(second.moisture, 70);
      expect(second.temperature, 28);
      expect(second.pump, isFalse);
    });

    test('a record that starts before the period is clamped to slot 0', () {
      final buckets = buildBuckets([
        _rec(DateTime(2026, 10, 28, 0, 5), 33), // window starts 23:55 the day before
      ], period);
      expect(buckets.length, 1);
      expect(buckets.first.start, DateTime(2026, 10, 28));
    });
  });
}
