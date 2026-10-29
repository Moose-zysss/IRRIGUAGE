// lib/services/internet_monitor.dart
//
// Measures real internet quality (not just "is Wi-Fi on") with a tiny HTTPS
// request. dart:io only, no extra package.
//
//   good  - a server answered quickly
//   slow  - answered slowly, or not in time (a slow link is NOT "no internet")
//   none  - every endpoint failed outright (no route / DNS / TLS), or
//           [_timeoutsBeforeNone] time-outs in a row
//
// Any HTTP answer proves the internet is reachable, whatever its status code,
// so a carrier or router that rewrites one endpoint cannot cause a false
// "no internet". Endpoints are tried in turn ONLY after a hard failure; a
// time-out stops at once (the link is slow, trying more would just add delay).
//
// Probing only runs while [setActive] is true (remote source + app in the
// foreground). While degraded it re-probes quickly so recovery shows fast.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

enum InternetQuality { unknown, good, slow, none }

class InternetMonitor extends ChangeNotifier {
  InternetMonitor._();

  static final InternetMonitor instance = InternetMonitor._();

  static const List<String> _probeUrls = [
    'https://connectivitycheck.gstatic.com/generate_204',
    'https://www.google.com/generate_204',
    'https://cp.cloudflare.com/generate_204',
  ];

  /// An answer slower than this counts as a slow connection. Generous on
  /// purpose: the first request on mobile data pays for DNS + TLS setup.
  static const Duration slowAfter = Duration(milliseconds: 3000);

  /// Give up on one request after this long.
  static const Duration probeTimeout = Duration(seconds: 5);

  static const Duration _healthyInterval = Duration(seconds: 10);
  static const Duration _degradedInterval = Duration(seconds: 3);

  /// Time-outs in a row before a slow link is called "no internet".
  static const int _timeoutsBeforeNone = 4;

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
      _timeouts = 0;
      notifyListeners();
    }
  }

  /// HttpClient reports a connect time-out as a SocketException, not a
  /// TimeoutException. That is a slow / weak link, not a missing one.
  static bool _isTimedOut(SocketException e) =>
      e.osError?.errorCode == 110 ||
      e.message.toLowerCase().contains('timed out') ||
      (e.osError?.message.toLowerCase().contains('timed out') ?? false);

  Future<InternetQuality> _measure() async {
    for (final url in _probeUrls) {
      final client = HttpClient()..connectionTimeout = probeTimeout;
      final watch = Stopwatch()..start();
      try {
        final request = await client
            .getUrl(Uri.parse(url))
            .timeout(probeTimeout);
        final response = await request.close().timeout(probeTimeout);
        await response.drain<void>().timeout(probeTimeout);
        watch.stop();
        _timeouts = 0;
        return watch.elapsed >= slowAfter
            ? InternetQuality.slow
            : InternetQuality.good;
      } on TimeoutException {
        return _afterTimeout();
      } on SocketException catch (e) {
        if (_isTimedOut(e)) return _afterTimeout();
        // Hard failure on this endpoint (DNS / no route): try the next one.
      } catch (_) {
        // TLS / handshake failure on this endpoint: try the next one.
      } finally {
        client.close(force: true);
      }
    }
    // Every endpoint failed outright: really offline.
    _timeouts = 0;
    return InternetQuality.none;
  }

  InternetQuality _afterTimeout() {
    _timeouts++;
    return _timeouts >= _timeoutsBeforeNone
        ? InternetQuality.none
        : InternetQuality.slow;
  }

  Future<void> _probe() async {
    if (!_active || _probing) return;
    _probing = true;
    InternetQuality result;
    try {
      result = await _measure();
    } finally {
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
