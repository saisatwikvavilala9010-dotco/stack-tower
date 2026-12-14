import '../audio/sfx.dart';
import '../data/prefs_store.dart';
import '../net/online_monitor.dart';

class BootResult {
  const BootResult(this.store, this.sfx, this.online);
  final PrefsStore store;
  final Sfx sfx;
  final bool online;
}

typedef BootProgressCallback = void Function(double progress, String label);

/// Startup work shown behind the splash. Reports real progress.
/// Later steps (ads SDK, consent form) slot in before the final step.
Future<BootResult> runBoot(OnlineMonitor net, BootProgressCallback onStep) async {
  onStep(0.05, 'Starting…');
  final store = await PrefsStore.load();

  onStep(0.30, 'Loading your progress…');
  final sfx = Sfx(enabled: store.soundOn);
  // Never let slow audio loading hold up the game.
  await sfx.preload().timeout(const Duration(seconds: 4), onTimeout: () {});

  onStep(0.65, 'Checking connection…');
  final ok = await net.check(immediate: true);

  onStep(1.0, ok ? 'Ready!' : 'No connection');
  return BootResult(store, sfx, ok);
}
