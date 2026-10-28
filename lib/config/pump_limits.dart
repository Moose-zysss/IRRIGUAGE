/// Single source of truth for the pump-duration range.
///
/// Used by the sliders, the preset dialog, the providers and the BLE command,
/// so the UI can never show a value the gateway would reject or change.
/// The firmware accepts up to 900 s (BleProto.maxDurationS); the app
/// deliberately keeps a lower ceiling. Raise [max] here to allow more.
class PumpLimits {
  PumpLimits._();

  static const int min = 1;
  static const int max = 180;
}
