// Checks internet access while the remote source is active in the foreground.
// Any HTTP response confirms reachability. A timeout ends the current check.
// Other connection failures fall through to the next endpoint.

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

  /// Allow for DNS and TLS setup on the first mobile request before classifying
  /// the connection as slow.
  static const Duration slowAfter = Duration(milliseconds: 3000);

  /// Time allowed for a single probe.
  static const Duration probeTimeout = Duration(seconds: 5);

  static const Duration _healthyInterval = Duration(seconds: 10);
  static const Duration _degradedInterval = Duration(seconds: 3);

  /// Consecutive timeouts before the monitor reports the connection offline.
  static const int _timeoutsBeforeNone = 4;

  InternetQuality _quality = InternetQuality.unknown;

  InternetQuality get quality => _quality;

  bool _active = false;
  bool _probing = false;
  int _timeouts = 0;
  Timer? _timer;

  /// Enables or suspends probes. Repeated calls with the same value have no
  /// effect.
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

  /// HttpClient can report a connection timeout as a SocketException. Count it
  /// toward the timeout limit.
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
        // Try another endpoint after a DNS or routing failure.
      } catch (_) {
        // Try another endpoint if the TLS handshake fails.
      } finally {
        client.close(force: true);
      }
    }
    // All probe endpoints failed.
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
