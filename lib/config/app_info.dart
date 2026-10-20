/// Single source of truth for app identity and version history.
///
/// Keep [version] and [buildNumber] in sync with `pubspec.yaml`:
///   version: 1.1.0+2   (=> version 1.1.0, build 2)
///
/// To publish a new release: bump the two constants, then add a new
/// [ReleaseNote] at the TOP of [releaseNotes].
class AppInfo {
  AppInfo._();

  static const String appName = 'Irrigauge';
  static const String tagline =
      'Soil moisture monitoring and irrigation control';
  static const String version = '1.1.0';
  static const String buildNumber = '2';

  static String get fullVersion => '$version (build $buildNumber)';

  /// Newest first.
  static const List<ReleaseNote> releaseNotes = [
    ReleaseNote(
      version: '1.1.0',
      date: 'October 2026',
      summary: 'Swipe navigation, typed values and a help section.',
      changes: [
        ReleaseChange(
          ChangeType.added,
          'Swipe left or right to switch between Dashboard, Threshold, History and Settings.',
        ),
        ReleaseChange(
          ChangeType.added,
          'Type exact values for moisture threshold and pump duration, in a box next to each slider.',
        ),
        ReleaseChange(
          ChangeType.added,
          'Help section with device setup, how to use the app, and troubleshooting.',
        ),
        ReleaseChange(ChangeType.added, 'About page and this version history.'),
        ReleaseChange(
          ChangeType.improved,
          'The header and background now stay put while you swipe between tabs.',
        ),
        ReleaseChange(
          ChangeType.improved,
          'Settings is grouped into sections, and disconnecting now asks first.',
        ),
        ReleaseChange(
          ChangeType.improved,
          'Profile shows your sign-in method, email status and account dates. Name and password changes now explain what went wrong.',
        ),
        ReleaseChange(
          ChangeType.fixed,
          'The Update button in Change password now shows progress while it works.',
        ),
      ],
    ),
    ReleaseNote(
      version: '1.0.0',
      date: 'First release',
      summary: 'The first version of Irrigauge.',
      changes: [
        ReleaseChange(
          ChangeType.added,
          'Dashboard with live soil moisture and irrigation status.',
        ),
        ReleaseChange(
          ChangeType.added,
          'Moisture threshold and pump duration settings, with presets.',
        ),
        ReleaseChange(ChangeType.added, 'History of recorded readings.'),
        ReleaseChange(
          ChangeType.added,
          'Connect to the device over Bluetooth or remotely, with optional notifications.',
        ),
      ],
    ),
  ];
}

enum ChangeType { added, improved, fixed }

class ReleaseChange {
  final ChangeType type;
  final String text;

  const ReleaseChange(this.type, this.text);
}

class ReleaseNote {
  final String version;
  final String date;
  final String summary;
  final List<ReleaseChange> changes;

  const ReleaseNote({
    required this.version,
    required this.date,
    required this.summary,
    required this.changes,
  });
}
