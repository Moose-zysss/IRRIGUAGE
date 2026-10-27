// lib/services/ble_protocol.dart
//
// Pure-Dart definition of the Irrigauge gateway BLE protocol v1.
// Must stay in sync with firmware/ble_gateway.h (the byte layouts are
// documented there). No Flutter / plugin imports so it can be unit-tested.

import 'dart:convert';
import 'dart:typed_data';

class BleUuids {
  static const String service = '7a3b0001-5d1e-4f2a-9c4b-8e6d2a1f0001';
  static const String devInfo = '7a3b0002-5d1e-4f2a-9c4b-8e6d2a1f0001';
  static const String live = '7a3b0003-5d1e-4f2a-9c4b-8e6d2a1f0001';
  static const String status = '7a3b0004-5d1e-4f2a-9c4b-8e6d2a1f0001';
  static const String settings = '7a3b0005-5d1e-4f2a-9c4b-8e6d2a1f0001';
  static const String command = '7a3b0006-5d1e-4f2a-9c4b-8e6d2a1f0001';
  static const String result = '7a3b0007-5d1e-4f2a-9c4b-8e6d2a1f0001';
  static const String histReq = '7a3b0008-5d1e-4f2a-9c4b-8e6d2a1f0001';
  static const String histData = '7a3b0009-5d1e-4f2a-9c4b-8e6d2a1f0001';

  static const List<String> required = [
    devInfo,
    live,
    status,
    settings,
    command,
    result,
    histReq,
    histData,
  ];
}

class BleProto {
  static const int version = 1;
  static const int invalid = 0xFF;
  static const int invalidTemp = 0x7FFF; // int16 "no reading" marker
  static const int liveLength = 19;
  static const int legacyLiveLength = 17; // firmware without temperature
  static const int maxDurationS = 900; // gateway CONFIG_MAX_DURATION_S
  static const int maxHistoryRequest = 10;
  static const int historyRecordFormat = 1; // highest layout this app parses
}

/// Thrown for malformed / truncated / incompatible payloads.
class BleProtocolException implements Exception {
  final String message;

  const BleProtocolException(this.message);

  @override
  String toString() => 'BleProtocolException: $message';
}

Map<String, dynamic> _json(List<int> data, String what) {
  try {
    final v = jsonDecode(utf8.decode(data));
    if (v is Map<String, dynamic>) return v;
  } catch (_) {}
  throw BleProtocolException('Invalid $what payload');
}

int _int(Map<String, dynamic> m, String k) {
  final v = m[k];
  if (v is int) return v;
  if (v is num) return v.toInt();
  throw BleProtocolException('Missing field "$k"');
}

// ---------------------------------------------------------------- DEVINFO

class GatewayInfo {
  final int protocol;
  final String id;
  final String firmware;
  final int staleAfterSec;

  const GatewayInfo({
    required this.protocol,
    required this.id,
    required this.firmware,
    required this.staleAfterSec,
  });

  factory GatewayInfo.parse(List<int> data) {
    final m = _json(data, 'device info');
    final id = m['id'];
    if (id is! String || id.isEmpty) {
      throw const BleProtocolException('Gateway did not report an ID');
    }
    return GatewayInfo(
      protocol: _int(m, 'v'),
      id: id,
      firmware: (m['fw'] ?? '').toString(),
      staleAfterSec: m['stale'] is num ? (m['stale'] as num).toInt() : 30,
    );
  }
}

// ---------------------------------------------------------------- LIVE

class LiveSnapshot {
  /// Null = that sensor is not reporting (0xFF from the gateway).
  final int? moisture1;
  final int? moisture2;
  final int? moisture3;
  final int? humidity;

  /// Degrees Celsius (0.1 resolution). Null = not reporting / old firmware.
  final double? temperature;
  final bool pump1;
  final bool pump2;
  final bool pump3;

  /// Gateway rule: a LoRa packet arrived within its sensor timeout (30 s).
  final bool fresh;

  /// True once the gateway has received at least one packet since it booted.
  final bool haveData;

  /// Seconds since the gateway's last LoRa packet, null = never.
  final int? ageSec;
  final int seq1;
  final int seq2;
  final int seq3;
  final int rssi;
  final int snr;
  final int configRevApplied;

  const LiveSnapshot({
    required this.moisture1,
    required this.moisture2,
    required this.moisture3,
    required this.humidity,
    this.temperature,
    required this.pump1,
    required this.pump2,
    required this.pump3,
    required this.fresh,
    required this.haveData,
    required this.ageSec,
    required this.seq1,
    required this.seq2,
    required this.seq3,
    required this.rssi,
    required this.snr,
    required this.configRevApplied,
  });

  factory LiveSnapshot.parse(List<int> data) {
    if (data.length != BleProto.liveLength &&
        data.length != BleProto.legacyLiveLength) {
      throw BleProtocolException(
        'Live data has ${data.length} bytes, expected ${BleProto.liveLength}',
      );
    }
    final b = ByteData.sublistView(Uint8List.fromList(data));
    if (b.getUint8(0) != BleProto.version) {
      throw BleProtocolException('Unsupported live protocol ${b.getUint8(0)}');
    }
    final flags = b.getUint8(1);
    int? pct(int i) {
      final v = b.getUint8(i);
      return v <= 100 ? v : null; // 0xFF (or any junk) = no reading
    }

    // Bytes 17-18: int16 LE, tenths of a degree C. 0x7FFF = no reading.
    double? temp;
    if (data.length >= BleProto.liveLength) {
      final raw = b.getInt16(17, Endian.little);
      if (raw != BleProto.invalidTemp && raw >= -400 && raw <= 1250) {
        temp = raw / 10.0;
      }
    }

    final pf = b.getUint8(6);
    final age = b.getUint16(7, Endian.little);
    return LiveSnapshot(
      moisture1: pct(2),
      moisture2: pct(3),
      moisture3: pct(4),
      humidity: pct(5),
      temperature: temp,
      pump1: (pf & 1) != 0,
      pump2: (pf & 2) != 0,
      pump3: (pf & 4) != 0,
      fresh: (flags & 1) != 0,
      haveData: (flags & 2) != 0,
      ageSec: age == 0xFFFF ? null : age,
      seq1: b.getUint16(9, Endian.little),
      seq2: b.getUint16(11, Endian.little),
      seq3: b.getUint16(13, Endian.little),
      rssi: b.getInt8(15),
      snr: b.getInt8(16),
      configRevApplied: (pf >> 3) & 0x0F,
    );
  }
}

// ---------------------------------------------------------------- STATUS

class GatewayStatus {
  final String link; // ETH | WIFI | NONE
  final bool firebaseReady;
  final bool clockSynced;
  final bool sdReady;
  final int historyPending;
  final int historyDropped;
  final int uptimeSec;

  const GatewayStatus({
    required this.link,
    required this.firebaseReady,
    required this.clockSynced,
    required this.sdReady,
    required this.historyPending,
    required this.historyDropped,
    required this.uptimeSec,
  });

  factory GatewayStatus.parse(List<int> data) {
    final m = _json(data, 'status');
    return GatewayStatus(
      link: (m['link'] ?? 'NONE').toString(),
      firebaseReady: m['fb'] == true,
      clockSynced: m['ntp'] == true,
      sdReady: m['sd'] == true,
      historyPending: _int(m, 'hq'),
      historyDropped: _int(m, 'hd'),
      uptimeSec: _int(m, 'up'),
    );
  }
}

// ---------------------------------------------------------------- SETTINGS

class GatewaySettings {
  final bool known; // false = gateway never received a configuration
  final int revision;
  final int thresholdPct;
  final int durationS;
  final bool pumpNodeAcked;
  final int tries;

  const GatewaySettings({
    required this.known,
    required this.revision,
    required this.thresholdPct,
    required this.durationS,
    required this.pumpNodeAcked,
    required this.tries,
  });

  factory GatewaySettings.parse(List<int> data) {
    final m = _json(data, 'settings');
    final thr = _int(m, 'thr');
    final dur = _int(m, 'dur');
    if (thr < 0 || thr > 100) {
      throw const BleProtocolException('Threshold out of range');
    }
    return GatewaySettings(
      known: m['known'] == true,
      revision: _int(m, 'rev'),
      thresholdPct: thr,
      durationS: dur,
      pumpNodeAcked: m['ack'] == true,
      tries: _int(m, 'tries'),
    );
  }
}

// ---------------------------------------------------------------- COMMAND

enum CommandStage {
  received,
  rejected,
  accepted,
  sentToPump,
  pumpAcked,
  failed,
}

class CommandResult {
  final int requestId;
  final CommandStage stage;
  final int detail;
  final int revision;
  final int thresholdPct;
  final int durationS;

  const CommandResult({
    required this.requestId,
    required this.stage,
    required this.detail,
    required this.revision,
    required this.thresholdPct,
    required this.durationS,
  });

  bool get isTerminal =>
      stage == CommandStage.rejected ||
      stage == CommandStage.pumpAcked ||
      stage == CommandStage.failed;

  bool get isSuccess => stage == CommandStage.pumpAcked;

  String get message {
    switch (stage) {
      case CommandStage.received:
        return 'Gateway received the request';
      case CommandStage.rejected:
        return switch (detail) {
          1 => 'Rejected: malformed request',
          2 => 'Rejected: unsupported protocol version',
          3 => 'Rejected: unsupported command',
          4 => 'Rejected: value out of range',
          5 => 'Rejected: gateway busy, try again',
          6 => 'Rejected: checksum error',
          _ => 'Rejected by the gateway',
        };
      case CommandStage.accepted:
        return 'Gateway accepted the settings (not yet on the pump node)';
      case CommandStage.sentToPump:
        return 'Sent to the pump node (attempt $detail), waiting for confirmation';
      case CommandStage.pumpAcked:
        return 'Pump node confirmed the settings';
      case CommandStage.failed:
        return detail == 2
            ? 'Replaced by a newer configuration'
            : 'Pump node did not confirm the settings';
    }
  }

  factory CommandResult.parse(List<int> data) {
    if (data.length != 8) {
      throw BleProtocolException('Result has ${data.length} bytes, expected 8');
    }
    final b = ByteData.sublistView(Uint8List.fromList(data));
    if (b.getUint8(0) != BleProto.version) {
      throw const BleProtocolException('Unsupported result protocol');
    }
    final s = b.getUint8(2);
    if (s >= CommandStage.values.length) {
      throw BleProtocolException('Unknown result stage $s');
    }
    return CommandResult(
      requestId: b.getUint8(1),
      stage: CommandStage.values[s],
      detail: b.getUint8(3),
      revision: b.getUint8(4),
      thresholdPct: b.getUint8(5),
      durationS: b.getUint16(6, Endian.little),
    );
  }
}

/// Builds the 7-byte settings command. Throws [ArgumentError] on bad values so
/// an invalid request never reaches the radio.
Uint8List encodeSettingsCommand({
  required int requestId,
  required int thresholdPct,
  required int durationS,
}) {
  if (requestId < 1 || requestId > 255) {
    throw ArgumentError.value(requestId, 'requestId', 'must be 1..255');
  }
  if (thresholdPct < 0 || thresholdPct > 100) {
    throw ArgumentError.value(thresholdPct, 'thresholdPct', 'must be 0..100');
  }
  if (durationS < 1 || durationS > BleProto.maxDurationS) {
    throw ArgumentError.value(
      durationS,
      'durationS',
      'must be 1..${BleProto.maxDurationS}',
    );
  }
  final b = Uint8List(7);
  b[0] = BleProto.version;
  b[1] = 1;
  b[2] = requestId;
  b[3] = thresholdPct;
  b[4] = durationS & 0xFF;
  b[5] = (durationS >> 8) & 0xFF;
  var x = 0x5A;
  for (var i = 0; i < 6; i++) {
    x ^= b[i];
  }
  b[6] = x;
  return b;
}

// ---------------------------------------------------------------- HISTORY

Uint8List encodeHistoryRequest({
  required int requestId,
  required int offset,
  required int count,
}) {
  if (requestId < 1 || requestId > 255) {
    throw ArgumentError.value(requestId, 'requestId', 'must be 1..255');
  }
  if (offset < 0 || offset > 0xFFFF) {
    throw ArgumentError.value(offset, 'offset', 'must be 0..65535');
  }
  if (count < 1 || count > BleProto.maxHistoryRequest) {
    throw ArgumentError.value(count, 'count', 'must be 1..10');
  }
  final b = Uint8List(5);
  b[0] = BleProto.version;
  b[1] = requestId;
  b[2] = offset & 0xFF;
  b[3] = (offset >> 8) & 0xFF;
  b[4] = count;
  return b;
}

class GatewayHistoryRecord {
  /// UTC epoch seconds of the window START (also the Firestore document id).
  final int windowStart;
  final int averageMoisture;
  final int? averageHumidity;

  /// Degrees Celsius (0.1 resolution). Null = no reading / old firmware.
  final double? averageTemperature;
  final bool pumpOn;

  const GatewayHistoryRecord({
    required this.windowStart,
    required this.averageMoisture,
    required this.averageHumidity,
    this.averageTemperature,
    required this.pumpOn,
  });

  DateTime get windowEnd =>
      DateTime.fromMillisecondsSinceEpoch(
        (windowStart + 600) * 1000,
        isUtc: true,
      ).toLocal();
}

/// Collects the notification pages of ONE history request.
class HistoryAssembler {
  HistoryAssembler(this.requestId);

  final int requestId;
  final List<GatewayHistoryRecord> records = [];
  bool complete = false;
  int total = 0;
  int next = 0;

  /// Returns true when the summary page (end of response) was processed.
  /// Pages for other request ids are ignored. Malformed pages throw.
  bool add(List<int> data) {
    if (data.length < 5) {
      throw const BleProtocolException('History page too short');
    }
    final b = ByteData.sublistView(Uint8List.fromList(data));
    if (b.getUint8(0) != BleProto.version) {
      throw const BleProtocolException('Unsupported history protocol');
    }
    if (b.getUint8(1) != requestId) return false;

    final page = b.getUint8(2);
    if (page == 0xFF) {
      if (data.length != 9) {
        throw const BleProtocolException('Bad history summary');
      }
      total = b.getUint16(5, Endian.little);
      next = b.getUint16(7, Endian.little);
      complete = true;
      return true;
    }

    final n = b.getUint8(3);
    // Byte 4 = record layout: 0 = 7-byte records (firmware without
    // temperature), 1 = 9-byte records with an int16 temperature.
    final fmt = b.getUint8(4);
    if (fmt > BleProto.historyRecordFormat) {
      throw BleProtocolException('Unsupported history record format $fmt');
    }
    final recLen = fmt == 0 ? 7 : 9;
    if (data.length != 5 + n * recLen) {
      throw const BleProtocolException('Truncated history page');
    }
    for (var i = 0; i < n; i++) {
      final o = 5 + i * recLen;
      final m = b.getUint8(o + 4);
      final h = b.getUint8(o + 5);
      final pf = b.getUint8(o + 6);
      if (m > 100) continue; // never accept an impossible average

      double? temp;
      if (fmt >= 1) {
        final raw = b.getInt16(o + 7, Endian.little); // tenths of a degree C
        if (raw != BleProto.invalidTemp && raw >= -400 && raw <= 1250) {
          temp = raw / 10.0;
        }
      }
      records.add(
        GatewayHistoryRecord(
          windowStart: b.getUint32(o, Endian.little),
          averageMoisture: m,
          averageHumidity: h <= 100 ? h : null,
          averageTemperature: temp,
          pumpOn: (pf & 7) != 0,
        ),
      );
    }
    return false;
  }
}
