import 'package:connectivity_plus/connectivity_plus.dart';

// User-facing errors go through AppNotice (widgets/app_notice.dart) and the
// wording lives in config/app_messages.dart.

/// True when the phone has any network interface. This does NOT prove the
/// internet works (use InternetMonitor for that). Requires connectivity_plus
/// 6.x, where checkConnectivity() returns a List.
Future<bool> hasNetwork() async {
  final results = await Connectivity().checkConnectivity();
  return !results.contains(ConnectivityResult.none);
}
