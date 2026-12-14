import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio/sfx.dart';
import 'data/prefs_store.dart';
import 'game/stack_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = await PrefsStore.load();
  final sfx = Sfx(enabled: store.soundOn);
  await sfx.preload();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: GamePage(store: store, sfx: sfx),
    ),
  );
}

class GamePage extends StatefulWidget {
  const GamePage({super.key, required this.store, required this.sfx});
  final PrefsStore store;
  final Sfx sfx;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late final StackGame game;

  @override
  void initState() {
    super.initState();
    game = StackGame(onRunEnd: _onRunEnd, sfx: widget.sfx)
      ..best.value = widget.store.best
      ..themeIndex = widget.store.theme
      ..hapticsOn = widget.store.hapticsOn;
  }

  void _onRunEnd(int s) {
    // TODO(phase 4): interstitial every 3rd death, rewarded continue.
    if (s > widget.store.best) {
      widget.store.setBest(s);
      game.best.value = s;
    }
  }

  void _play() {
    widget.store.registerPlay(DateTime.now());
    game.startRun();
  }

  Widget _toggles() {
    return StatefulBuilder(
      builder: (context, setState) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Sound',
            iconSize: 30,
            icon: Icon(
              widget.sfx.enabled ? Icons.volume_up : Icons.volume_off,
              color: widget.sfx.enabled ? Colors.white : Colors.white38,
            ),
            onPressed: () {
              widget.sfx.enabled = !widget.sfx.enabled;
              widget.store.setSound(widget.sfx.enabled);
              setState(() {});
            },
          ),
          const SizedBox(width: 12),
          IconButton(
            tooltip: 'Vibration',
            iconSize: 30,
            icon: Icon(
              Icons.vibration,
              color: game.hapticsOn ? Colors.white : Colors.white38,
            ),
            onPressed: () {
              game.hapticsOn = !game.hapticsOn;
              widget.store.setHaptics(game.hapticsOn);
              setState(() {});
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameWidget<StackGame>(
        game: game,
        initialActiveOverlays: const ['hud', 'menu'],
        overlayBuilderMap: {
          'hud': (context, g) => IgnorePointer(
                child: SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ValueListenableBuilder<int>(
                            valueListenable: g.score,
                            builder: (_, v, __) => Text(
                              '$v',
                              style: const TextStyle(
                                fontSize: 56,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          ValueListenableBuilder<int>(
                            valueListenable: g.combo,
                            builder: (_, c, __) => Text(
                              c >= 2 ? 'PERFECT x$c' : '',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                                color: Colors.cyanAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          'menu': (context, g) => _Panel(
                title: 'STACK TOWER',
                lines: [
                  'Best ${widget.store.best}',
                  'Streak ${widget.store.streak} day(s)',
                ],
                button: 'PLAY',
                onPressed: _play,
                extra: _toggles(),
              ),
          'gameOver': (context, g) => _Panel(
                title: 'GAME OVER',
                lines: ['Score ${g.score.value}', 'Best ${g.best.value}'],
                button: 'AGAIN',
                onPressed: _play,
              ),
        },
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.lines,
    required this.button,
    required this.onPressed,
    this.extra,
  });

  final String title;
  final List<String> lines;
  final String button;
  final VoidCallback onPressed;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          for (final l in lines) Text(l, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 24),
          FilledButton(onPressed: onPressed, child: Text(button)),
          if (extra != null) ...[
            const SizedBox(height: 16),
            extra!,
          ],
        ],
      ),
    );
  }
}
