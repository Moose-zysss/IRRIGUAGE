/// The app uses the same pump duration limits for controls, presets and
/// Bluetooth commands. The firmware allows up to 900 seconds.
class PumpLimits {
  PumpLimits._();

  static const int min = 1;
  static const int max = 180;
}
