import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'boot/boot.dart';
import 'net/online_monitor.dart';
import 'ui/game_page.dart';
import 'ui/offline_screen.dart';
import 'ui/splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  // Show the splash immediately; startup work runs behind it.
  runApp(const StackApp());
}

class StackApp extends StatelessWidget {
  const StackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Stack Tower',
      theme: ThemeData.dark(useMaterial3: true),
      home: const BootGate(),
    );
  }
}

/// Splash + loading first, then the game. The game needs internet: the
/// offline screen covers it (and the game pauses) whenever there is none.
class BootGate extends StatefulWidget {
  const BootGate({super.key});

  @override
  State<BootGate> createState() => _BootGateState();
}

class _BootGateState extends State<BootGate> with WidgetsBindingObserver {
  final OnlineMonitor _net = OnlineMonitor();
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);
  final ValueNotifier<String> _label = ValueNotifier<String>('Starting…');
  BootResult? _result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boot();
  }

  Future<void> _boot() async {
    // Keep the splash up long enough to see the logo animation.
    final minShow = Future<void>.delayed(const Duration(milliseconds: 1600));
    BootResult? r;
    try {
      r = await runBoot(_net, (p, l) {
        _progress.value = p;
        _label.value = l;
      });
    } catch (_) {
      // fall through to the error label below
    }
    if (r == null) {
      _label.value = 'Could not start. Please restart the app.';
      return;
    }
    await minShow;
    if (!mounted) return;
    setState(() => _result = r);
    _net.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_result == null) return;
    if (state == AppLifecycleState.resumed) {
      _net.start();
      _net.check();
    } else if (state == AppLifecycleState.paused) {
      _net.stop(); // no background polling
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _net.dispose();
    _progress.dispose();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: r == null
          ? SplashPage(
              key: const ValueKey<String>('splash'),
              progress: _progress,
              label: _label,
            )
          : _Shell(key: const ValueKey<String>('shell'), result: r, net: _net),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({super.key, required this.result, required this.net});

  final BootResult result;
  final OnlineMonitor net;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GamePage(store: result.store, sfx: result.sfx, net: net),
        ),
        Positioned.fill(
          child: ValueListenableBuilder<bool>(
            valueListenable: net.online,
            builder: (_, on, __) =>
                on ? const SizedBox.shrink() : OfflineScreen(net: net),
          ),
        ),
      ],
    );
  }
}
