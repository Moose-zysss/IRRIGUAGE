// lib/services/device_qr_payload.dart
//
// What goes inside an Irrigauge QR code.
//
// Compact JSON:
//   {"app":"irrigauge","v":1,"id":"IRR-12345","name":"North Field",
//    "method":"bluetooth","ble":"Irrigauge-GW"}
//
// Only "app" and "id" are required. The parser also accepts a plain
// Device ID (e.g. a QR printed with just "IRR-12345").

import 'dart:convert';

class DeviceQrPayload {
  static const String appTag = 'irrigauge';
  static const int version = 1;

  /// Same character set as a safe Firestore document ID (no "/" etc.).
  static final RegExp _idPattern = RegExp(r'^[A-Za-z0-9_\-]{3,64}$');

  final String id;

  /// Friendly label, e.g. "North Field".
  final String? name;

  /// 'internet' or 'bluetooth' (matches ConnectionScreen's values).
  final String? method;

  /// Advertised BLE name of the gateway, used to auto-select it after a scan.
  final String? bleName;

  const DeviceQrPayload({
    required this.id,
    this.name,
    this.method,
    this.bleName,
  });

  static bool isValidId(String id) => _idPattern.hasMatch(id);

  String encode() => jsonEncode({
        'app': appTag,
        'v': version,
        'id': id,
        if (name != null && name!.isNotEmpty) 'name': name,
        if (method != null) 'method': method,
        if (bleName != null && bleName!.isNotEmpty) 'ble': bleName,
      });

  /// Returns null when the text is not a valid Irrigauge QR / Device ID.
  static DeviceQrPayload? tryParse(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;

    // 1) JSON payload
    if (text.startsWith('{')) {
      try {
        final map = jsonDecode(text);
        if (map is! Map || map['app'] != appTag) return null;
        final id = (map['id'] ?? '').toString().trim();
        if (!isValidId(id)) return null;

        final method = map['method']?.toString();
        return DeviceQrPayload(
          id: id,
          name: map['name']?.toString(),
          method: (method == 'internet' || method == 'bluetooth')
              ? method
              : null,
          bleName: map['ble']?.toString(),
        );
      } catch (_) {
        return null;
      }
    }

    // 2) Plain Device ID
    if (isValidId(text)) return DeviceQrPayload(id: text);

    return null;
  }
}
