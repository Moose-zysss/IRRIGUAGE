import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:irriguage/services/ble_protocol.dart';

List<int> _live({
  int ver = 1,
  int flags = 3,
  List<int> m = const [40, 55, 0xFF],
  int hum = 60,
  int pf = 0x09, // Pump 1 active with settings revision 1.
  int age = 4,
  List<int> seq = const [10, 11, 12],
  int rssi = -90,
  int snr = 7,
  int temp = 253, // Raw tenths representing 25.3 °C.
}) {
  final b = ByteData(19);
  b.setUint8(0, ver);
  b.setUint8(1, flags);
  for (var i = 0; i < 3; i++) {
    b.setUint8(2 + i, m[i]);
  }
  b.setUint8(5, hum);
  b.setUint8(6, pf);
  b.setUint16(7, age, Endian.little);
  for (var i = 0; i < 3; i++) {
    b.setUint16(9 + 2 * i, seq[i], Endian.little);
  }
  b.setInt8(15, rssi);
  b.setInt8(16, snr);
  b.setInt16(17, temp, Endian.little);
  return b.buffer.asUint8List();
}

List<int> _record(int w, int m, int h, int pf) {
  final b = ByteData(7);
  b.setUint32(0, w, Endian.little);
  b.setUint8(4, m);
  b.setUint8(5, h);
  b.setUint8(6, pf);
  return b.buffer.asUint8List();
}

List<int> _record9(int w, int m, int h, int pf, int temp) {
  final b = ByteData(9);
  b.setUint32(0, w, Endian.little);
  b.setUint8(4, m);
  b.setUint8(5, h);
  b.setUint8(6, pf);
  b.setInt16(7, temp, Endian.little);
  return b.buffer.asUint8List();
}

void main() {
  group('LiveSnapshot', () {
    test('parses a normal snapshot', () {
      final s = LiveSnapshot.parse(_live());
      expect(s.moisture1, 40);
      expect(s.moisture2, 55);
      expect(s.moisture3, isNull); // The gateway uses 0xFF for a missing sensor.
      expect(s.humidity, 60);
      expect(s.pump1, isTrue);
      expect(s.pump2, isFalse);
      expect(s.configRevApplied, 1);
      expect(s.fresh, isTrue);
      expect(s.ageSec, 4);
      expect(s.rssi, -90);
    });

    test('never-received packet has no age', () {
      final s = LiveSnapshot.parse(_live(flags: 0, age: 0xFFFF));
      expect(s.fresh, isFalse);
      expect(s.haveData, isFalse);
      expect(s.ageSec, isNull);
    });

    test('stale flag is carried through', () {
      expect(LiveSnapshot.parse(_live(flags: 2)).fresh, isFalse);
    });

    test('truncated and oversized payloads are rejected', () {
      expect(
        () => LiveSnapshot.parse(_live().sublist(0, 18)),
        throwsA(isA<BleProtocolException>()),
      );
      expect(
        () => LiveSnapshot.parse([..._live(), 0]),
        throwsA(isA<BleProtocolException>()),
      );
      expect(
        () => LiveSnapshot.parse(const []),
        throwsA(isA<BleProtocolException>()),
      );
    });

    test('unsupported protocol version is rejected', () {
      expect(
        () => LiveSnapshot.parse(_live(ver: 2)),
        throwsA(isA<BleProtocolException>()),
      );
    });

    test('out-of-range percentages become null', () {
      final s = LiveSnapshot.parse(_live(m: const [101, 100, 0], hum: 200));
      expect(s.moisture1, isNull);
      expect(s.moisture2, 100);
      expect(s.moisture3, 0);
      expect(s.humidity, isNull);
    });

    test('parses temperature in tenths of a degree', () {
      expect(LiveSnapshot.parse(_live()).temperature, 25.3);
      expect(LiveSnapshot.parse(_live(temp: -52)).temperature, -5.2);
    });

    test('invalid or impossible temperature becomes null', () {
      expect(LiveSnapshot.parse(_live(temp: 0x7FFF)).temperature, isNull);
      expect(LiveSnapshot.parse(_live(temp: 2000)).temperature, isNull);
      expect(LiveSnapshot.parse(_live(temp: 0)).temperature, 0.0);
    });

    test('legacy 17-byte packet still parses, without temperature', () {
      final s = LiveSnapshot.parse(_live().sublist(0, 17));
      expect(s.moisture1, 40);
      expect(s.temperature, isNull);
    });
  });

  group('GatewayInfo / Settings / Status', () {
    test('device info', () {
      final i = GatewayInfo.parse(
        utf8.encode('{"v":1,"id":"IRR-12345","fw":"1.7.0","stale":30}'),
      );
      expect(i.id, 'IRR-12345');
      expect(i.protocol, 1);
      expect(i.staleAfterSec, 30);
    });

    test('device info without id is rejected', () {
      expect(
        () => GatewayInfo.parse(utf8.encode('{"v":1}')),
        throwsA(isA<BleProtocolException>()),
      );
      expect(
        () => GatewayInfo.parse(utf8.encode('not json')),
        throwsA(isA<BleProtocolException>()),
      );
    });

    test('settings', () {
      final s = GatewaySettings.parse(
        utf8.encode(
          '{"v":1,"known":true,"rev":3,"thr":45,"dur":30,"ack":false,"tries":2}',
        ),
      );
      expect(s.known, isTrue);
      expect(s.thresholdPct, 45);
      expect(s.pumpNodeAcked, isFalse);
    });

    test('settings with impossible threshold are rejected', () {
      expect(
        () => GatewaySettings.parse(
          utf8.encode(
            '{"v":1,"known":true,"rev":1,"thr":250,"dur":30,"ack":true,"tries":0}',
          ),
        ),
        throwsA(isA<BleProtocolException>()),
      );
    });

    test('status', () {
      final s = GatewayStatus.parse(
        utf8.encode(
          '{"v":1,"link":"WIFI","fb":true,"ntp":true,"sd":false,"hq":4,"hd":0,"up":99}',
        ),
      );
      expect(s.link, 'WIFI');
      expect(s.historyPending, 4);
      expect(s.sdReady, isFalse);
    });
  });

  group('settings command', () {
    test('encodes layout and checksum', () {
      final b = encodeSettingsCommand(
        requestId: 7,
        thresholdPct: 45,
        durationS: 300,
      );
      expect(b.length, 7);
      expect(b.sublist(0, 6), [1, 1, 7, 45, 300 & 0xFF, 300 >> 8]);
      var x = 0x5A;
      for (var i = 0; i < 6; i++) {
        x ^= b[i];
      }
      expect(b[6], x);
    });

    test('invalid values never get encoded', () {
      expect(
        () => encodeSettingsCommand(
          requestId: 0,
          thresholdPct: 40,
          durationS: 30,
        ),
        throwsArgumentError,
      );
      expect(
        () => encodeSettingsCommand(
          requestId: 1,
          thresholdPct: 101,
          durationS: 30,
        ),
        throwsArgumentError,
      );
      expect(
        () =>
            encodeSettingsCommand(requestId: 1, thresholdPct: 40, durationS: 0),
        throwsArgumentError,
      );
      expect(
        () => encodeSettingsCommand(
          requestId: 1,
          thresholdPct: 40,
          durationS: 901,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CommandResult', () {
    List<int> res(int stage, {int detail = 0}) => [
      1,
      9,
      stage,
      detail,
      2,
      45,
      30,
      0,
    ];

    test('stages map and terminal flags are right', () {
      expect(CommandResult.parse(res(0)).isTerminal, isFalse);
      expect(CommandResult.parse(res(2)).stage, CommandStage.accepted);
      expect(CommandResult.parse(res(2)).isSuccess, isFalse);
      expect(
        CommandResult.parse(res(3, detail: 2)).stage,
        CommandStage.sentToPump,
      );
      expect(CommandResult.parse(res(4)).isSuccess, isTrue);
      expect(CommandResult.parse(res(1, detail: 4)).isTerminal, isTrue);
      expect(CommandResult.parse(res(5, detail: 1)).stage, CommandStage.failed);
    });

    test('bad payloads rejected', () {
      expect(
        () => CommandResult.parse([1, 2, 3]),
        throwsA(isA<BleProtocolException>()),
      );
      expect(
        () => CommandResult.parse(res(9)),
        throwsA(isA<BleProtocolException>()),
      );
    });
  });

  group('history', () {
    test('request validation', () {
      expect(encodeHistoryRequest(requestId: 3, offset: 258, count: 10), [
        1,
        3,
        2,
        1,
        10,
      ]);
      expect(
        () => encodeHistoryRequest(requestId: 3, offset: 0, count: 11),
        throwsArgumentError,
      );
      expect(
        () => encodeHistoryRequest(requestId: 0, offset: 0, count: 1),
        throwsArgumentError,
      );
    });

    test('assembles pages and summary, ignores other requests', () {
      final a = HistoryAssembler(5);
      final page1 = [
        1,
        5,
        0,
        2,
        0,
        ..._record(1000, 40, 55, 1),
        ..._record(1600, 42, 0xFF, 0),
      ];
      expect(a.add(page1), isFalse);
      expect(
        a.add([1, 6, 0, 1, 0, ..._record(9999, 1, 1, 1)]),
        isFalse,
      ); // Reply belongs to another request.
      expect(a.add([1, 5, 0xFF, 0, 1, 7, 0, 2, 0]), isTrue);
      expect(a.complete, isTrue);
      expect(a.total, 7);
      expect(a.next, 2);
      expect(a.records.length, 2);
      expect(a.records[0].windowStart, 1000);
      expect(a.records[0].pumpOn, isTrue);
      expect(a.records[1].averageHumidity, isNull);
    });

    test('truncated page throws', () {
      final a = HistoryAssembler(5);
      expect(
        () => a.add([1, 5, 0, 2, 0, ..._record(1000, 40, 55, 1)]),
        throwsA(isA<BleProtocolException>()),
      );
    });

    test('impossible average is dropped', () {
      final a = HistoryAssembler(5);
      a.add([1, 5, 0, 1, 0, ..._record(1000, 150, 55, 1)]);
      expect(a.records, isEmpty);
    });
  });

  group('live: extra cases', () {
    test('temperature limits', () {
      expect(LiveSnapshot.parse(_live(temp: -400)).temperature, -40.0);
      expect(LiveSnapshot.parse(_live(temp: 1250)).temperature, 125.0);
      expect(LiveSnapshot.parse(_live(temp: 1251)).temperature, isNull);
      expect(LiveSnapshot.parse(_live(temp: -401)).temperature, isNull);
    });

    test('each pump flag is read independently', () {
      final s = LiveSnapshot.parse(_live(pf: 0x04 | (2 << 3)));
      expect(s.pump1, isFalse);
      expect(s.pump2, isFalse);
      expect(s.pump3, isTrue);
      expect(s.configRevApplied, 2);
    });
  });

  group('settings command: limits', () {
    test('the maximum duration (900 s) is accepted, 1 s too', () {
      expect(
        () => encodeSettingsCommand(
          requestId: 255,
          thresholdPct: 100,
          durationS: BleProto.maxDurationS,
        ),
        returnsNormally,
      );
      expect(
        () =>
            encodeSettingsCommand(requestId: 1, thresholdPct: 0, durationS: 1),
        returnsNormally,
      );
    });
  });

  group('history: record layouts', () {
    test('9-byte records carry a temperature', () {
      final a = HistoryAssembler(5);
      a.add([
        1, 5, 0, 2, 1,
        ..._record9(1000, 40, 55, 1, 253),
        ..._record9(1600, 42, 50, 0, 0x7FFF),
      ]);
      expect(a.records.length, 2);
      expect(a.records[0].averageTemperature, 25.3);
      expect(a.records[1].averageTemperature, isNull); // Missing temperature marker.
    });

    test('7-byte (old firmware) records have no temperature', () {
      final a = HistoryAssembler(5);
      a.add([1, 5, 0, 1, 0, ..._record(1000, 40, 55, 1)]);
      expect(a.records.single.averageTemperature, isNull);
    });

    test('unknown record format is rejected', () {
      final a = HistoryAssembler(5);
      expect(
        () => a.add([1, 5, 0, 1, 2, ..._record9(1000, 40, 55, 1, 253)]),
        throwsA(isA<BleProtocolException>()),
      );
    });

    test('pump flag uses only the three pump bits', () {
      final a = HistoryAssembler(5);
      a.add([
        1, 5, 0, 3, 0,
        ..._record(1000, 40, 55, 0x04), // Pump 3 is active.
        ..._record(1600, 40, 55, 0x08), // Settings revision bit only.
        ..._record(2200, 40, 55, 0x00),
      ]);
      expect(a.records.map((r) => r.pumpOn).toList(), [true, false, false]);
    });

    test('window end is start + 10 minutes', () {
      final r = GatewayHistoryRecord(
        windowStart: 1000,
        averageMoisture: 40,
        averageHumidity: null,
        pumpOn: false,
      );
      expect(
        r.windowEnd.isAtSameMomentAs(
          DateTime.fromMillisecondsSinceEpoch(1600 * 1000, isUtc: true),
        ),
        isTrue,
      );
    });

    test('malformed summary and too-short pages throw', () {
      final a = HistoryAssembler(5);
      expect(
        () => a.add([1, 5, 0xFF, 0, 1, 7, 0]), // A complete summary needs nine bytes.
        throwsA(isA<BleProtocolException>()),
      );
      expect(() => a.add([1, 5, 0]), throwsA(isA<BleProtocolException>()));
      expect(
        () => a.add([2, 5, 0, 0, 0]), // Unsupported protocol version.
        throwsA(isA<BleProtocolException>()),
      );
    });
  });
}
