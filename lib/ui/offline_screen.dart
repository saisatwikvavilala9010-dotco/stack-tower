import 'package:flutter/material.dart';

import '../branding.dart';
import '../net/online_monitor.dart';

/// Full-screen "no connection" block. Disappears automatically when the
/// monitor sees internet again; Retry checks immediately.
class OfflineScreen extends StatefulWidget {
  const OfflineScreen({super.key, required this.net});

  final OnlineMonitor net;

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  bool _checking = false;

  Future<void> _retry() async {
    if (_checking) return;
    setState(() => _checking = true);
    await widget.net.check(immediate: true);
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101820),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 72, color: Colors.white54),
                const SizedBox(height: 20),
                const Text(
                  'No internet connection',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Text(
                  '$kGameName needs an internet connection to play. '
                  'Check your Wi-Fi or mobile data, then try again.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, color: Colors.white70),
                ),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: _checking ? null : _retry,
                  icon: _checking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                  label: Text(_checking ? 'Checking…' : 'Try again'),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Reconnecting automatically…',
                  style: TextStyle(fontSize: 12, color: Colors.white38),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
