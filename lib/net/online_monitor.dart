import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueNotifier;

/// Tracks whether the device has a *working* internet connection.
///
/// Wi-Fi being "connected" is not enough (captive portals, no data), so this
/// does a tiny HTTPS request to Google's connectivity endpoint, which answers
/// 204 with an empty body. A captive portal answers 200/302 and counts as
/// offline. Nothing about the user or the app is sent.
class OnlineMonitor {
  OnlineMonitor({
    this.interval = const Duration(seconds: 15),
    this.retryInterval = const Duration(seconds: 4),
    this.failuresToGoOffline = 2,
    Future<bool> Function()? probe,
  }) : _probe = probe ?? _defaultProbe;

  static const String _url = 'https://connectivitycheck.gstatic.com/generate_204';

  /// How often to re-check while online.
  final Duration interval;

  /// How often to re-check while offline (so the game resumes quickly).
  final Duration retryInterval;

  /// Consecutive failed background checks before reporting offline, so one
  /// flaky request doesn't pause the game.
  final int failuresToGoOffline;

  final Future<bool> Function() _probe;

  final ValueNotifier<bool> online = ValueNotifier<bool>(true);

  Timer? _timer;
  bool _running = false;
  bool _checking = false;
  int _failures = 0;

  static Future<bool> _defaultProbe() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client
          .getUrl(Uri.parse(_url))
          .timeout(const Duration(seconds: 4));
      final res = await req.close().timeout(const Duration(seconds: 4));
      await res.drain<void>();
      return res.statusCode == 204;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Runs one check. [immediate] = a failure marks offline right away
  /// (used at startup and by the Retry button).
  Future<bool> check({bool immediate = false}) async {
    if (_checking) return online.value;
    _checking = true;
    try {
      bool ok;
      try {
        ok = await _probe();
      } catch (_) {
        ok = false;
      }
      if (ok) {
        _failures = 0;
        online.value = true;
      } else {
        _failures++;
        if (immediate || _failures >= failuresToGoOffline) {
          online.value = false;
        }
      }
      return online.value;
    } finally {
      _checking = false;
    }
  }

  void start() {
    _running = true;
    _schedule();
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  void _schedule() {
    _timer?.cancel();
    if (!_running) return;
    // Check sooner while offline or after a failed probe.
    final wait = (online.value && _failures == 0) ? interval : retryInterval;
    _timer = Timer(wait, () async {
      await check();
      _schedule();
    });
  }

  void dispose() {
    stop();
    online.dispose();
  }
}
