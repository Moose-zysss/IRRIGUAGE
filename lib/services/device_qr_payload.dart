// Reads a device ID from an Irrigauge JSON code or a plain-text label. JSON
// codes require the app tag and ID.

import 'dart:convert';

class DeviceQrPayload {
  static const String appTag = 'irrigauge';
  static const int version = 1;

  /// Allowed characters for IDs used as Firestore document names.
  static final RegExp _idPattern = RegExp(r'^[A-Za-z0-9_\-]{3,64}$');

  final String id;

  /// Device name shown during pairing.
  final String? name;

  /// Connection method selected on the pairing screen.
  final String? method;

  /// Advertised Bluetooth name used to select the gateway after scanning.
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

  /// Returns null if the text contains neither a supported payload nor a valid
  /// device ID.
  static DeviceQrPayload? tryParse(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;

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

    if (isValidId(text)) return DeviceQrPayload(id: text);

    return null;
  }
}
