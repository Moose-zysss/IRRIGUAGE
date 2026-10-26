// lib/services/internet_monitor.dart
//
// Measures real internet quality (not just "is Wi-Fi on"): a tiny HTTPS
// request to Google's connectivity-check endpoint, the same one Android
// itself uses. No extra package needed (dart:io only).
//
//   good  - answered quickly
//   slow  - answered, but took longer than [slowAfter] (or timed out once)
//   none  - no route / DNS failure / captive portal / repeated time-outs
//
// Probing only runs while [setActive] is true (remote source + app in the
// foreground), so it costs no battery or data otherwise. While the link is
// degraded it re-probes quickly so recovery is noticed within seconds.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

enum InternetQuality { unknown, good, slow, none }

class InternetMonitor extends ChangeNotifier {
  InternetMonitor._();

  static final InternetMonitor instance = InternetMonitor._();

  static const String _probeUrl =
      'https://connectivitycheck.gstatic.com/generate_204';

  /// A reply slower than this counts as a slow connection.
  static const Duration slowAfter = Duration(milliseconds: 1500);

  /// Give up on one probe after this long.
  static const Duration probeTimeout = Duration(seconds: 4);

  static const Duration _healthyInterval = Duration(seconds: 10);
  static const Duration _degradedInterval = Duration(seconds: 2);

  InternetQuality _quality = InternetQuality.unknown;
  InternetQuality get quality => _quality;

  bool _active = false;
  bool _probing = false;
  int _timeouts = 0;
  Timer? _timer;

  /// Start / stop probing. Safe to call repeatedly with the same value.
  void setActive(bool active) {
    if (active == _active) return;
    _active = active;
    _timer?.cancel();
    _timer = null;
    if (active) {
      _probe();
    } else if (_quality != InternetQuality.unknown) {
      _quality = InternetQuality.unknown;
      notifyListeners();
    }
  }

  Future<void> _probe() async {
    if (!_active || _probing) return;
    _probing = true;

    final client = HttpClient()..connectionTimeout = probeTimeout;
    final watch = Stopwatch()..start();
    InternetQuality result;

    try {
      final request = await client
          .getUrl(Uri.parse(_probeUrl))
          .timeout(probeTimeout);
      final response = await request.close().timeout(probeTimeout);
      await response.drain<void>().timeout(probeTimeout);
      watch.stop();
      _timeouts = 0;

      if (response.statusCode != 204) {
        // 200 / 30x here means a captive portal: Wi-Fi without internet.
        result = InternetQuality.none;
      } else {
        result =
            watch.elapsed >= slowAfter
                ? InternetQuality.slow
                : InternetQuality.good;
      }
    } on TimeoutException {
      // Reachable but extremely slow once; twice in a row = effectively down.
      _timeouts++;
      result = _timeouts >= 2 ? InternetQuality.none : InternetQuality.slow;
    } catch (_) {
      // SocketException (no route / DNS), TLS failure, ...
      _timeouts = 0;
      result = InternetQuality.none;
    } finally {
      client.close(force: true);
      _probing = false;
    }

    if (!_active) return;

    if (result != _quality) {
      _quality = result;
      notifyListeners();
    }

    _timer?.cancel();
    _timer = Timer(
      result == InternetQuality.good ? _healthyInterval : _degradedInterval,
      _probe,
    );
  }
}
