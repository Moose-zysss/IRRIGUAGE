import 'package:connectivity_plus/connectivity_plus.dart';

/// Checks for an active network interface. Use InternetMonitor to check
/// internet access.
Future<bool> hasNetwork() async {
  final results = await Connectivity().checkConnectivity();
  return !results.contains(ConnectivityResult.none);
}
