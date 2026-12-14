import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../audio/sfx.dart';
import '../branding.dart';
import '../data/prefs_store.dart';
import '../game/stack_game.dart';
import '../logic/zones.dart';
import '../net/online_monitor.dart';

class GamePage extends StatefulWidget {
  const GamePage({
    super.key,
    required this.store,
    required this.sfx,
    required this.net,
  });

  final PrefsStore store;
  final Sfx sfx;
  final OnlineMonitor net;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late final StackGame game;

  @override
  void initState() {
    super.initState();
    game = StackGame(
      onRunEnd: _onRunEnd,
      onZoneReached: _onZoneReached,
      sfx: widget.sfx,
    )
      ..best.value = widget.store.best
      ..themeIndex = widget.store.theme
      ..hapticsOn = widget.store.hapticsOn;

    // Online-only: pause while the connection is down, resume when it's back.
    widget.net.online.addListener(_syncPause);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPause());
  }

  @override
  void dispose() {
    widget.net.online.removeListener(_syncPause);
    super.dispose();
  }

  void _syncPause() {
    if (!mounted) return;
    if (widget.net.online.value) {
      game.resumeEngine();
    } else {
      game.pauseEngine();
    }
  }

  void _onRunEnd(int s) {
    // TODO(phase 4): interstitial every 3rd death, rewarded continue.
    if (s > widget.store.best) {
      widget.store.setBest(s);
      game.best.value = s;
    }
  }

  void _onZoneReached(int zone) {
    widget.store.setMaxZone(zone);
  }

  void _play() {
    if (!widget.net.online.value) return; // the offline screen covers this too
    widget.store.registerPlay(DateTime.now());
    game.startRun();
  }

  Color _zoneColor(int i) =>
      HSLColor.fromAHSL(1, Zones.all[i].hue, 0.8, 0.55).toColor();

  Widget _zoneCollection() {
    final unlocked = widget.store.maxZone;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Zones unlocked $unlocked/${Zones.all.length - 1}',
          style: const TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i < Zones.all.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Tooltip(
                  message: '${Zones.all[i].name} (${Zones.all[i].threshold})',
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor:
                        unlocked >= i ? _zoneColor(i) : Colors.white12,
                    child: Icon(
                      unlocked >= i ? Icons.star : Icons.lock,
                      size: 15,
                      color: unlocked >= i ? Colors.white : Colors.white38,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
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

  List<String> _overLines(StackGame g) {
    final hint = g.nextZoneHint;
    return [
      'Score ${g.score.value}',
      'Best ${g.best.value}',
      if (g.newBestThisRun) 'NEW BEST!',
      'Zone: ${g.zoneName}',
      if (hint != null) hint,
    ];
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
                          ValueListenableBuilder<String>(
                            valueListenable: g.progress,
                            builder: (_, p, __) => Text(
                              p,
                              style: const TextStyle(
                                fontSize: 14,
                                letterSpacing: 1,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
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
                          const SizedBox(height: 10),
                          ValueListenableBuilder<String>(
                            valueListenable: g.banner,
                            builder: (_, b, __) => SizedBox(
                              height: 44,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                transitionBuilder: (child, anim) => ScaleTransition(
                                  scale: anim,
                                  child: FadeTransition(opacity: anim, child: child),
                                ),
                                child: Text(
                                  b,
                                  key: ValueKey<String>(b),
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 3,
                                    color: Colors.amberAccent,
                                  ),
                                ),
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
                title: kGameName,
                lines: [
                  'Best ${widget.store.best}',
                  'Streak ${widget.store.streak} day(s)',
                ],
                button: 'PLAY',
                onPressed: _play,
                extra: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _zoneCollection(),
                    const SizedBox(height: 12),
                    _toggles(),
                  ],
                ),
              ),
          'gameOver': (context, g) => _Panel(
                title: 'GAME OVER',
                lines: _overLines(g),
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
