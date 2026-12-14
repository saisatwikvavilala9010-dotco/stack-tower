import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/painting.dart' show HSLColor;
import 'package:flutter/services.dart' show HapticFeedback;

import '../logic/stack_logic.dart';

class StackTheme {
  const StackTheme(this.bg, this.hue, this.step);
  final Color bg;
  final double hue;
  final double step;
}

class _Falling {
  _Falling(this.slab, this.level);
  final Slab slab;
  final int level;
  double dy = 0;
  double vy = 0;
}

enum Phase { ready, playing, over }

/// Rendering + input only. All rules live in [StackLogic].
class StackGame extends FlameGame with TapCallbacks {
  StackGame({required this.onRunEnd, this.cfg = const StackConfig()});

  static const double blockH = 28;
  static const List<StackTheme> themes = [
    StackTheme(Color(0xFF101820), 200, 11),
    StackTheme(Color(0xFF1B1030), 280, 9),
    StackTheme(Color(0xFF0F2A1D), 120, 8),
  ];

  final void Function(int score) onRunEnd;
  final StackConfig cfg;

  final ValueNotifier<int> score = ValueNotifier<int>(0);
  final ValueNotifier<int> best = ValueNotifier<int>(0);
  int themeIndex = 0;
  Phase phase = Phase.ready;

  final List<Slab> _tower = [];
  final List<_Falling> _falling = [];
  final Paint _paint = Paint();
  Slab _moving = const Slab(0, 0);
  double _dir = 1;
  double _speed = 0;
  int _combo = 0;
  double _camY = 0;
  double _grace = 0; // ignore taps briefly after start (button tap-through)

  StackTheme get _theme => themes[themeIndex.clamp(0, themes.length - 1)];

  @override
  Color backgroundColor() => _theme.bg;

  void startRun() {
    _tower
      ..clear()
      ..add(Slab((cfg.fieldWidth - cfg.startWidth) / 2, cfg.startWidth));
    _falling.clear();
    score.value = 0;
    _combo = 0;
    _camY = 0;
    _grace = 0.15;
    phase = Phase.playing;
    _spawn();
    overlays.remove('menu');
    overlays.remove('gameOver');
  }

  void _spawn() {
    _moving = Slab(0, _tower.last.width);
    _dir = 1;
    _speed = StackLogic.speedFor(score.value, cfg);
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (phase != Phase.playing || _grace > 0) return;

    final r = StackLogic.drop(_tower.last, _moving, _combo, cfg);
    final cut = r.cut;
    if (cut != null) _falling.add(_Falling(cut, _tower.length));

    if (r.gameOver) {
      phase = Phase.over;
      _combo = 0;
      onRunEnd(score.value); // updates best before the overlay builds
      overlays.add('gameOver');
      return;
    }

    _tower.add(r.placed!);
    _combo = r.combo;
    score.value += 1;
    if (r.perfect) HapticFeedback.lightImpact();
    _spawn();
  }

  @override
  void update(double dt) {
    super.update(dt);
    final d = math.min(dt, 0.05); // clamp frame hitches
    if (_grace > 0) _grace -= d;

    if (phase == Phase.playing) {
      final maxX = cfg.fieldWidth - _moving.width;
      var x = _moving.x + _dir * _speed * d;
      if (x >= maxX) {
        x = maxX;
        _dir = -1;
      } else if (x <= 0) {
        x = 0;
        _dir = 1;
      }
      _moving = Slab(x, _moving.width);
    }

    for (final f in _falling) {
      f.vy += 900 * d;
      f.dy += f.vy * d;
    }
    _falling.removeWhere((f) => f.dy > 900);

    final target = math.max(0, _tower.length - 5) * blockH;
    _camY += (target - _camY) * math.min(1.0, d * 6);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (size.x <= 0 || _tower.isEmpty) return;

    final scale = size.x / cfg.fieldWidth;
    final worldH = size.y / scale;
    final ground = worldH * 0.75;
    final theme = _theme;

    canvas.save();
    canvas.scale(scale);

    void block(Slab s, int level, double extraY) {
      final top = ground - (level + 1) * blockH + _camY + extraY;
      if (top > worldH || top < -blockH) return;
      _paint.color = HSLColor.fromAHSL(
        1,
        (theme.hue + level * theme.step) % 360,
        0.6,
        0.55,
      ).toColor();
      canvas.drawRect(Rect.fromLTWH(s.x, top, s.width, blockH), _paint);
    }

    for (var i = 0; i < _tower.length; i++) {
      block(_tower[i], i, 0);
    }
    if (phase == Phase.playing) block(_moving, _tower.length, 0);
    for (final f in _falling) {
      block(f.slab, f.level, f.dy);
    }

    canvas.restore();
  }
}
