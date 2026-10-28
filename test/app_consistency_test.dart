import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:irriguage/config/app_info.dart';
import 'package:irriguage/config/pump_limits.dart';
import 'package:irriguage/services/ble_protocol.dart';
import 'package:irriguage/services/device_qr_payload.dart';

void main() {
  group('version', () {
    test('AppInfo matches pubspec.yaml', () {
      final text = File('pubspec.yaml').readAsStringSync();
      final m = RegExp(
        r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)',
        multiLine: true,
      ).firstMatch(text);
      expect(m, isNotNull, reason: 'version line not found in pubspec.yaml');
      expect(AppInfo.version, m!.group(1));
      expect(AppInfo.buildNumber, m.group(2));
    });

    test('newest release note is the current version', () {
      expect(AppInfo.releaseNotes.first.version, AppInfo.version);
    });
  });

  group('PumpLimits', () {
    test('stay inside what the gateway accepts', () {
      expect(PumpLimits.min, greaterThanOrEqualTo(1));
      expect(PumpLimits.max, greaterThan(PumpLimits.min));
      expect(PumpLimits.max, lessThanOrEqualTo(BleProto.maxDurationS));
    });

    test('both ends can be encoded as a BLE command', () {
      for (final d in [PumpLimits.min, PumpLimits.max]) {
        expect(
          () => encodeSettingsCommand(
            requestId: 1,
            thresholdPct: 45,
            durationS: d,
          ),
          returnsNormally,
        );
      }
    });
  });

  group('DeviceQrPayload', () {
    test('parses the JSON form', () {
      final p = DeviceQrPayload.tryParse(
        '{"app":"irrigauge","v":1,"id":"IRR-12345","name":"North Field",'
        '"method":"bluetooth","ble":"Irrigauge-GW"}',
      )!;
      expect(p.id, 'IRR-12345');
      expect(p.name, 'North Field');
      expect(p.method, 'bluetooth');
      expect(p.bleName, 'Irrigauge-GW');
    });

    test('accepts a plain Device ID', () {
      expect(DeviceQrPayload.tryParse(' IRR-12345 ')!.id, 'IRR-12345');
    });

    test('rejects other apps, bad ids and junk', () {
      expect(DeviceQrPayload.tryParse('{"app":"other","id":"IRR-1"}'), isNull);
      expect(DeviceQrPayload.tryParse('{"app":"irrigauge","id":"a/b"}'), isNull);
      expect(DeviceQrPayload.tryParse('{"app":"irrigauge"'), isNull);
      expect(DeviceQrPayload.tryParse('ab'), isNull);
      expect(DeviceQrPayload.tryParse(null), isNull);
      expect(DeviceQrPayload.tryParse('   '), isNull);
    });

    test('encode / parse round trip', () {
      const original = DeviceQrPayload(
        id: 'IRR-9',
        name: 'Greenhouse',
        method: 'internet',
      );
      final back = DeviceQrPayload.tryParse(original.encode())!;
      expect(back.id, 'IRR-9');
      expect(back.name, 'Greenhouse');
      expect(back.method, 'internet');
    });
  });
}
