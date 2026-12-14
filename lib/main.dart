import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/prefs_store.dart';
import 'game/stack_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = await PrefsStore.load();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: GamePage(store: store),
    ),
  );
}

class GamePage extends StatefulWidget {
  const GamePage({super.key, required this.store});
  final PrefsStore store;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late final StackGame game;

  @override
  void initState() {
    super.initState();
    game = StackGame(onRunEnd: _onRunEnd)
      ..best.value = widget.store.best
      ..themeIndex = widget.store.theme;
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
                      child: ValueListenableBuilder<int>(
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
  });

  final String title;
  final List<String> lines;
  final String button;
  final VoidCallback onPressed;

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
        ],
      ),
    );
  }
}
