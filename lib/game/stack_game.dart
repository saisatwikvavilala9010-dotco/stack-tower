import 'dart:math' as math;
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/painting.dart' show HSLColor;
import 'package:flutter/services.dart' show HapticFeedback;

import '../audio/sfx.dart';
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

class _Particle {
  _Particle(this.x, this.y, this.vx, this.vy, this.life, this.hue, this.size)
      : maxLife = life;
  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final double hue;
  final double size;
}

class _Ripple {
  _Ripple(this.slab, this.level, this.hue);
  final Slab slab;
  final int level;
  final double hue;
  double t = 0; // 0..1
}

enum Phase { ready, playing, over }

/// Rendering + input only. All rules live in [StackLogic].
class StackGame extends FlameGame with TapCallbacks {
  StackGame({
    required this.onRunEnd,
    required this.sfx,
    this.cfg = const StackConfig(),
  });

  static const double blockH = 28;
  static const double _shakeTime = 0.35;
  static const double _flashTime = 0.12;

  static const List<StackTheme> themes = [
    StackTheme(Color(0xFF101820), 200, 11),
    StackTheme(Color(0xFF1B1030), 280, 9),
    StackTheme(Color(0xFF0F2A1D), 120, 8),
  ];

  final void Function(int score) onRunEnd;
  final Sfx sfx;
  final StackConfig cfg;

  final ValueNotifier<int> score = ValueNotifier<int>(0);
  final ValueNotifier<int> best = ValueNotifier<int>(0);
  final ValueNotifier<int> combo = ValueNotifier<int>(0);
  int themeIndex = 0;
  bool hapticsOn = true;
  Phase phase = Phase.ready;

  final List<Slab> _tower = [];
  final List<_Falling> _falling = [];
  final List<_Particle> _particles = [];
  final List<_Ripple> _ripples = [];
  final math.Random _rng = math.Random();

  final Paint _paint = Paint();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  final Paint _glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

  Slab _moving = const Slab(0, 0);
  double _dir = 1;
  double _speed = 0;
  int _combo = 0;
  double _camY = 0;
  double _grace = 0; // ignore taps briefly after start (button tap-through)
  double _shake = 0;
  double _flash = 0;

  StackTheme get _theme => themes[themeIndex.clamp(0, themes.length - 1)];

  double get _scale => size.x / cfg.fieldWidth;
  double get _worldH => size.y / _scale;
  double get _ground => _worldH * 0.75;
  double _blockTop(int level) => _ground - (level + 1) * blockH + _camY;

  @override
  Color backgroundColor() => _theme.bg;

  void startRun() {
    _tower
      ..clear()
      ..add(Slab((cfg.fieldWidth - cfg.startWidth) / 2, cfg.startWidth));
    _falling.clear();
    _particles.clear();
    _ripples.clear();
    score.value = 0;
    combo.value = 0;
    _combo = 0;
    _camY = 0;
    _grace = 0.15;
    _shake = 0;
    _flash = 0;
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

  void _haptic(Future<void> Function() fn) {
    if (!hapticsOn) return;
    try {
      fn();
    } catch (_) {}
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (phase != Phase.playing || _grace > 0) return;

    final level = _tower.length;
    final r = StackLogic.drop(_tower.last, _moving, _combo, cfg);
    final cut = r.cut;
    if (cut != null) _falling.add(_Falling(cut, level));

    if (r.gameOver) {
      phase = Phase.over;
      _combo = 0;
      combo.value = 0;
      _shake = _shakeTime;
      sfx.gameOver();
      _haptic(HapticFeedback.heavyImpact);
      onRunEnd(score.value); // updates best before the overlay builds
      overlays.add('gameOver');
      return;
    }

    final placed = r.placed!;
    _tower.add(placed);
    _combo = r.combo;
    combo.value = _combo;
    score.value += 1;

    if (r.perfect) {
      sfx.perfect(_combo);
      _burst(placed, level);
      _ripples.add(
        _Ripple(placed, level, (_theme.hue + level * _theme.step) % 360),
      );
      _flash = _flashTime;
      _haptic(HapticFeedback.mediumImpact);
    } else {
      sfx.drop();
      _haptic(HapticFeedback.selectionClick);
    }
    _spawn();
  }

  void _burst(Slab s, int level) {
    if (size.x <= 0) return;
    final top = _blockTop(level);
    final n = 10 + math.min(_combo, 6) * 2;
    final hue = (_theme.hue + level * _theme.step) % 360;
    for (var i = 0; i < n; i++) {
      final x = s.x + _rng.nextDouble() * s.width;
      final angle = -math.pi * (0.15 + 0.7 * _rng.nextDouble());
      final speed = 80 + _rng.nextDouble() * 160;
      _particles.add(
        _Particle(
          x,
          top,
          math.cos(angle) * speed,
          math.sin(angle) * speed,
          0.5 + _rng.nextDouble() * 0.4,
          hue,
          2 + _rng.nextDouble() * 3,
        ),
      );
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final d = math.min(dt, 0.05); // clamp frame hitches
    if (_grace > 0) _grace -= d;
    if (_shake > 0) _shake = math.max(0, _shake - d);
    if (_flash > 0) _flash = math.max(0, _flash - d);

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

    for (final p in _particles) {
      p.vy += 500 * d;
      p.x += p.vx * d;
      p.y += p.vy * d;
      p.life -= d;
    }
    _particles.removeWhere((p) => p.life <= 0);

    for (final r in _ripples) {
      r.t += d * 2.5;
    }
    _ripples.removeWhere((r) => r.t >= 1);

    final target = math.max(0, _tower.length - 5) * blockH;
    _camY += (target - _camY) * math.min(1.0, d * 6);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (size.x <= 0 || _tower.isEmpty) return;

    final theme = _theme;

    // Background gradient drifts in hue as the tower grows.
    final bgHue = (theme.hue + score.value * 3) % 360;
    _paint.shader = ui.Gradient.linear(
      Offset.zero,
      Offset(0, size.y),
      [
        HSLColor.fromAHSL(1, bgHue, 0.5, 0.07).toColor(),
        HSLColor.fromAHSL(1, (bgHue + 40) % 360, 0.5, 0.17).toColor(),
      ],
    );
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y), _paint);
    _paint.shader = null;

    canvas.save();
    if (_shake > 0) {
      final m = 10 * (_shake / _shakeTime);
      canvas.translate(
        (_rng.nextDouble() - 0.5) * m * 2,
        (_rng.nextDouble() - 0.5) * m * 2,
      );
    }
    canvas.scale(_scale);

    final worldH = _worldH;
    final glowFrom = _tower.length - 5;

    void block(Slab s, int level, double extraY) {
      final top = _blockTop(level) + extraY;
      if (top > worldH || top < -blockH) return;
      final hue = (theme.hue + level * theme.step) % 360;
      final rect = Rect.fromLTWH(s.x, top, s.width, blockH);
      if (level >= glowFrom && extraY == 0) {
        _glow.color = HSLColor.fromAHSL(0.35, hue, 0.8, 0.6).toColor();
        canvas.drawRect(rect.inflate(2), _glow);
      }
      _paint.color = HSLColor.fromAHSL(1, hue, 0.6, 0.55).toColor();
      canvas.drawRect(rect, _paint);
    }

    for (var i = 0; i < _tower.length; i++) {
      block(_tower[i], i, 0);
    }
    if (phase == Phase.playing) block(_moving, _tower.length, 0);
    for (final f in _falling) {
      block(f.slab, f.level, f.dy);
    }

    // Perfect-drop ripple: expanding fading outline.
    for (final r in _ripples) {
      final top = _blockTop(r.level);
      final grow = 6 + r.t * 26;
      _stroke.color = HSLColor.fromAHSL(
        (1 - r.t) * 0.85,
        r.hue,
        0.9,
        0.8,
      ).toColor();
      canvas.drawRect(
        Rect.fromLTWH(r.slab.x, top, r.slab.width, blockH).inflate(grow),
        _stroke,
      );
    }

    // Particles.
    for (final p in _particles) {
      final a = math.min(1.0, math.max(0.0, p.life / p.maxLife));
      _paint.color = HSLColor.fromAHSL(a, p.hue, 0.9, 0.75).toColor();
      canvas.drawRect(
        Rect.fromCenter(center: Offset(p.x, p.y), width: p.size, height: p.size),
        _paint,
      );
    }

    canvas.restore();

    // Brief white flash on a perfect drop.
    if (_flash > 0) {
      final alpha = (_flash / _flashTime * 40).round();
      _paint.color = Color.fromARGB(alpha < 0 ? 0 : (alpha > 255 ? 255 : alpha), 255, 255, 255);
      canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y), _paint);
    }
  }
}
