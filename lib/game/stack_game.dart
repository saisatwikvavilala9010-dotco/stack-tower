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
import '../logic/zones.dart';

/// HSL color helper. Clamps alpha, wraps hue.
Color _c(double a, double h, double s, double l) => HSLColor.fromAHSL(
      a < 0 ? 0.0 : (a > 1 ? 1.0 : a),
      ((h % 360) + 360) % 360,
      s,
      l,
    ).toColor();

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

/// Rendering + input only. All rules live in [StackLogic] and [Zones].
class StackGame extends FlameGame with TapCallbacks {
  StackGame({
    required this.onRunEnd,
    required this.sfx,
    this.onZoneReached,
    this.cfg = const StackConfig(),
  });

  static const double blockH = 28;
  static const double _shakeTime = 0.35;
  static const double _pulseTime = 0.45;
  static const double _slowTime = 0.4;
  static const int _maxParticles = 260;
  static const int _detailedBlocks = 12;

  static const List<StackTheme> themes = [
    StackTheme(Color(0xFF101820), 200, 11),
    StackTheme(Color(0xFF1B1030), 280, 9),
    StackTheme(Color(0xFF0F2A1D), 120, 8),
  ];

  final void Function(int score) onRunEnd;
  final void Function(int zone)? onZoneReached;
  final Sfx sfx;
  final StackConfig cfg;

  final ValueNotifier<int> score = ValueNotifier<int>(0);
  final ValueNotifier<int> best = ValueNotifier<int>(0);
  final ValueNotifier<int> combo = ValueNotifier<int>(0);

  /// Big center message ("NEW ZONE: GLASS", "NEW BEST!", "SO CLOSE").
  final ValueNotifier<String> banner = ValueNotifier<String>('');

  /// Small line under the score ("Glass • next zone in 7").
  final ValueNotifier<String> progress = ValueNotifier<String>('');

  int themeIndex = 0;
  bool hapticsOn = true;
  bool newBestThisRun = false;
  Phase phase = Phase.ready;

  final List<Slab> _tower = [];
  final List<_Falling> _falling = [];
  final List<_Particle> _particles = [];
  final List<_Ripple> _ripples = [];
  final math.Random _rng = math.Random(11);

  // Fixed pseudo-random numbers for backgrounds (no per-frame allocation).
  late final List<double> _seed =
      List<double>.generate(160, (_) => _rng.nextDouble());

  final Paint _paint = Paint();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  final Paint _glow = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

  Slab _moving = const Slab(0, 0);
  double _dir = 1;
  double _speed = 0;
  int _combo = 0;
  int _zone = 0;
  int _runBest = 0;
  bool _newBestShown = false;
  double _camY = 0;
  double _time = 0;
  double _grace = 0; // ignore taps briefly after start (button tap-through)
  double _shake = 0;
  double _flash = 0;
  double _flashMax = 0.12;
  double _flashPeak = 40;
  double _slow = 0;
  double _pulse = 0;
  double _bannerT = 0;

  StackTheme get _theme => themes[themeIndex.clamp(0, themes.length - 1)];

  String get zoneName => Zones.all[_zone].name;

  /// e.g. "6 blocks to Circuit", or null in the last zone.
  String? get nextZoneHint {
    final next = Zones.nextThreshold(score.value);
    if (next == null) return null;
    final n = next - score.value;
    final nextZone = Zones.zoneFor(score.value) + 1;
    return '$n block${n == 1 ? '' : 's'} to ${Zones.all[nextZone].name}';
  }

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
    banner.value = '';
    _combo = 0;
    _zone = 0;
    _runBest = best.value;
    _newBestShown = false;
    newBestThisRun = false;
    _camY = 0;
    _grace = 0.15;
    _shake = 0;
    _flash = 0;
    _slow = 0;
    _pulse = 0;
    _bannerT = 0;
    phase = Phase.playing;
    _refreshProgress();
    _spawn();
    overlays.remove('menu');
    overlays.remove('gameOver');
  }

  void _spawn() {
    _moving = Slab(0, _tower.last.width);
    _dir = 1;
    _speed = StackLogic.speedFor(score.value, cfg);
  }

  void _refreshProgress() {
    final next = Zones.nextThreshold(score.value);
    progress.value = next == null
        ? '$zoneName • MAX ZONE'
        : '$zoneName • next zone in ${next - score.value}';
  }

  void _setBanner(String text, double seconds) {
    banner.value = text;
    _bannerT = seconds;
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
      _setBanner('', 0);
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
        _Ripple(placed, level, _hueFor(level, Zones.zoneFor(level))),
      );
      _flashMax = 0.12;
      _flashPeak = 40;
      _flash = _flashMax;
      _haptic(HapticFeedback.mediumImpact);
    } else {
      sfx.drop();
      _haptic(HapticFeedback.selectionClick);
      if (cut != null && cut.width <= 12) _setBanner('SO CLOSE', 0.8);
    }

    // Milestones and records override the small banners above.
    final z = Zones.zoneFor(score.value);
    if (z > _zone) {
      _zone = z;
      _zoneUp(z);
    }
    if (!_newBestShown && _runBest > 0 && score.value > _runBest) {
      _newBestShown = true;
      newBestThisRun = true;
      _celebrateBest();
    }
    _refreshProgress();
    _spawn();
  }

  void _zoneUp(int z) {
    _slow = _slowTime;
    _pulse = _pulseTime;
    _flashMax = 0.3;
    _flashPeak = 110;
    _flash = _flashMax;
    _setBanner('NEW ZONE: ${Zones.all[z].name.toUpperCase()}', 2.2);
    _confetti(40);
    sfx.zoneUp();
    _haptic(HapticFeedback.heavyImpact);
    onZoneReached?.call(z);
  }

  void _celebrateBest() {
    _setBanner('NEW BEST!', 1.8);
    _confetti(30);
    sfx.best();
    _haptic(HapticFeedback.mediumImpact);
  }

  void _burst(Slab s, int level) {
    if (size.x <= 0) return;
    final top = _blockTop(level);
    final n = 10 + math.min(_combo, 6) * 2;
    final hue = _hueFor(level, Zones.zoneFor(level));
    for (var i = 0; i < n && _particles.length < _maxParticles; i++) {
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

  /// Multicolor confetti raining over the whole field.
  void _confetti(int n) {
    if (size.x <= 0) return;
    for (var i = 0; i < n && _particles.length < _maxParticles; i++) {
      _particles.add(
        _Particle(
          _rng.nextDouble() * cfg.fieldWidth,
          -10 - _rng.nextDouble() * _worldH * 0.25,
          (_rng.nextDouble() - 0.5) * 80,
          20 + _rng.nextDouble() * 60,
          1.2 + _rng.nextDouble() * 0.9,
          _rng.nextDouble() * 360,
          4 + _rng.nextDouble() * 3,
        ),
      );
    }
  }

  double _hueFor(int level, int z) {
    if (z == 0) return (_theme.hue + level * _theme.step) % 360;
    if (z == 5) return (_time * 90 + level * 22) % 360;
    return (Zones.all[z].hue + level * 6) % 360;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final raw = math.min(dt, 0.05); // clamp frame hitches
    _time += raw;
    final d = _slow > 0 ? raw * 0.35 : raw; // slow-motion at zone unlock

    if (_grace > 0) _grace -= raw;
    if (_shake > 0) _shake = math.max(0.0, _shake - raw);
    if (_flash > 0) _flash = math.max(0.0, _flash - raw);
    if (_slow > 0) _slow = math.max(0.0, _slow - raw);
    if (_pulse > 0) _pulse = math.max(0.0, _pulse - raw);
    if (_bannerT > 0) {
      _bannerT -= raw;
      if (_bannerT <= 0) banner.value = '';
    }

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

      // Combo fire: flames trail the moving block at combo 5+.
      if (_combo >= 5 && size.x > 0 && _particles.length < _maxParticles) {
        _particles.add(
          _Particle(
            _moving.x + _rng.nextDouble() * _moving.width,
            _blockTop(_tower.length),
            (_rng.nextDouble() - 0.5) * 30,
            -60 - _rng.nextDouble() * 60,
            0.3 + _rng.nextDouble() * 0.25,
            20 + _rng.nextDouble() * 30,
            3 + _rng.nextDouble() * 2,
          ),
        );
      }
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
    _camY += (target - _camY) * math.min(1.0, raw * 6);
  }

  // ---------------------------------------------------------------- render

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (size.x <= 0 || _tower.isEmpty) return;

    final bgZone = Zones.zoneFor(score.value);
    _drawBackground(canvas, bgZone);
    if (phase == Phase.playing && _speed >= 280) _drawSpeedLines(canvas);

    canvas.save();
    if (_shake > 0) {
      final m = 10 * (_shake / _shakeTime);
      canvas.translate(
        (_rng.nextDouble() - 0.5) * m * 2,
        (_rng.nextDouble() - 0.5) * m * 2,
      );
    }
    if (_pulse > 0) {
      // Camera "punch" at zone unlock.
      final k = 1 + 0.05 * math.sin(math.pi * (1 - _pulse / _pulseTime));
      canvas.translate(size.x / 2, size.y / 2);
      canvas.scale(k);
      canvas.translate(-size.x / 2, -size.y / 2);
    }
    canvas.scale(_scale);

    final detailedFrom = _tower.length - _detailedBlocks;
    for (var i = 0; i < _tower.length; i++) {
      _drawBlock(canvas, _tower[i], i, 0, i >= detailedFrom);
    }
    if (phase == Phase.playing) {
      _drawBlock(canvas, _moving, _tower.length, 0, true);
    }
    for (final f in _falling) {
      _drawBlock(canvas, f.slab, f.level, f.dy, true);
    }

    // Perfect-drop ripple: expanding fading outline.
    for (final r in _ripples) {
      final top = _blockTop(r.level);
      final grow = 6 + r.t * 26;
      _stroke.color = _c((1 - r.t) * 0.85, r.hue, 0.9, 0.8);
      canvas.drawRect(
        Rect.fromLTWH(r.slab.x, top, r.slab.width, blockH).inflate(grow),
        _stroke,
      );
    }

    // Particles (sparks, flames, confetti).
    for (final p in _particles) {
      final a = math.min(1.0, math.max(0.0, p.life / p.maxLife));
      _paint.color = _c(a, p.hue, 0.9, 0.7);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(p.x, p.y), width: p.size, height: p.size),
        _paint,
      );
    }

    canvas.restore();

    // Full-screen flash (perfect = subtle, zone unlock = strong).
    if (_flash > 0) {
      final alpha = (_flash / _flashMax * _flashPeak).round();
      final a = alpha < 0 ? 0 : (alpha > 255 ? 255 : alpha);
      _paint.color = Color.fromARGB(a, 255, 255, 255);
      canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y), _paint);
    }
  }

  void _drawSpeedLines(Canvas canvas) {
    final w = size.x;
    final h = size.y;
    _line.strokeWidth = 2;
    _line.color = _c(0.12, 0, 0, 1);
    for (var i = 0; i < 12; i++) {
      final x = _seed[i + 100] * w;
      final len = 60 + _seed[i + 112] * 80;
      final y = ((_time * 900 * (0.5 + _seed[i + 124]) + _seed[i + 136] * h) %
              (h + len)) -
          len;
      canvas.drawLine(Offset(x, y), Offset(x, y + len), _line);
    }
  }

  void _drawBackground(Canvas canvas, int z) {
    final w = size.x;
    final h = size.y;
    final baseHue = z == 0
        ? _theme.hue + score.value * 3
        : Zones.all[z].hue + score.value * 1.5;

    _paint.shader = ui.Gradient.linear(
      Offset.zero,
      Offset(0, h),
      [_c(1, baseHue, 0.5, 0.07), _c(1, baseHue + 40, 0.5, 0.17)],
    );
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _paint);
    _paint.shader = null;

    switch (z) {
      case 1:
        {
          // Glass: soft bokeh circles drifting up.
          for (var i = 0; i < 14; i++) {
            final sx = _seed[i * 3];
            final sy = _seed[i * 3 + 1];
            final sr = _seed[i * 3 + 2];
            final y = (((sy * h - _time * (10 + sr * 20)) % h) + h) % h;
            _paint.color = _c(0.08, baseHue + sr * 60, 0.6, 0.7);
            canvas.drawCircle(Offset(sx * w, y), 18 + sr * 42, _paint);
          }
        }
        break;
      case 2:
        {
          // Circuit: falling data lines.
          _line.strokeWidth = 2;
          _line.color = _c(0.28, 150, 0.9, 0.6);
          for (var i = 0; i < 22; i++) {
            final len = 40 + _seed[i + 60] * 100;
            final y = ((_seed[i + 30] * (h + len) +
                        _time * (80 + _seed[i + 60] * 120)) %
                    (h + len)) -
                len;
            final x = _seed[i] * w;
            canvas.drawLine(Offset(x, y), Offset(x, y + len), _line);
          }
        }
        break;
      case 3:
        {
          // Cosmic: nebula clouds and twinkling stars.
          _paint.shader = ui.Gradient.radial(
            Offset(w * 0.25, h * 0.3),
            w * 0.7,
            [_c(0.28, 280, 0.8, 0.5), _c(0, 280, 0.8, 0.5)],
          );
          canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _paint);
          _paint.shader = ui.Gradient.radial(
            Offset(w * 0.8, h * 0.65),
            w * 0.7,
            [_c(0.22, 210, 0.8, 0.5), _c(0, 210, 0.8, 0.5)],
          );
          canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _paint);
          _paint.shader = null;
          for (var i = 0; i < 70; i++) {
            final tw = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(_time * 2 + i));
            _paint.color = _c(tw * 0.8, 0, 0, 1);
            canvas.drawCircle(
              Offset(_seed[i] * w, _seed[(i * 7 + 13) % 160] * h),
              0.5 + _seed[(i * 3 + 5) % 160] * 1.5,
              _paint,
            );
          }
        }
        break;
      case 4:
        {
          // Gold: rotating sun rays from below and floating dust.
          final cx = w / 2;
          final cy = h * 0.85;
          final len = h * 1.3;
          _paint.color = _c(0.07, 45, 0.9, 0.6);
          for (var i = 0; i < 9; i++) {
            final a = -math.pi / 2 + (i - 4) * 0.28 + math.sin(_time * 0.3) * 0.1;
            final p = Path()
              ..moveTo(cx, cy)
              ..lineTo(cx + math.cos(a - 0.07) * len, cy + math.sin(a - 0.07) * len)
              ..lineTo(cx + math.cos(a + 0.07) * len, cy + math.sin(a + 0.07) * len)
              ..close();
            canvas.drawPath(p, _paint);
          }
          _paint.color = _c(0.35, 45, 0.9, 0.7);
          for (var i = 0; i < 30; i++) {
            final y = (((_seed[i + 40] * h - _time * (15 + _seed[i + 70] * 25)) % h) + h) % h;
            canvas.drawCircle(Offset(_seed[i + 10] * w, y), 1 + _seed[i + 90] * 2, _paint);
          }
        }
        break;
      case 5:
        {
          // Prism: three drifting aurora bands.
          for (var b = 0; b < 3; b++) {
            final baseY = h * (0.15 + b * 0.18);
            final hue = (120 + b * 80 + _time * 20) % 360;
            final path = Path()..moveTo(0, baseY);
            for (var x = 0.0; x <= w; x += 20) {
              path.lineTo(x, baseY + 30 * math.sin(x * 0.01 + _time * 0.6 + b * 2));
            }
            path
              ..lineTo(w, baseY + 130)
              ..lineTo(0, baseY + 130)
              ..close();
            _paint.shader = ui.Gradient.linear(
              Offset(0, baseY),
              Offset(0, baseY + 130),
              [_c(0.24, hue, 0.9, 0.6), _c(0, hue, 0.9, 0.6)],
            );
            canvas.drawPath(path, _paint);
          }
          _paint.shader = null;
        }
        break;
      default:
        break;
    }
  }

  /// Draws one block in the style of the zone its level belongs to.
  void _drawBlock(Canvas canvas, Slab s, int level, double extraY, bool detailed) {
    final top = _blockTop(level) + extraY;
    if (top > _worldH || top < -blockH) return;

    final z = Zones.zoneFor(level);
    final hue = _hueFor(level, z);
    final rect = Rect.fromLTWH(s.x, top, s.width, blockH);

    // Older blocks far below are drawn flat to keep frames fast.
    if (!detailed) {
      _paint.color = z == 0 ? _c(1, hue, 0.6, 0.55) : _c(1, hue, 0.5, 0.38);
      canvas.drawRect(rect, _paint);
      return;
    }

    if (extraY == 0) {
      _glow.color = _c(z == 5 ? 0.45 : 0.35, hue, 0.8, 0.6);
      canvas.drawRect(rect.inflate(2), _glow);
    }

    switch (z) {
      case 1:
        {
          // Glass
          final rr = RRect.fromRectAndRadius(rect, const Radius.circular(7));
          _paint.color = _c(0.6, hue, 0.7, 0.6);
          canvas.drawRRect(rr, _paint);
          _paint.color = _c(0.35, hue, 0.3, 0.95);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(s.x + 3, top + 2, math.max(0.0, s.width - 6), blockH * 0.35),
              const Radius.circular(4),
            ),
            _paint,
          );
          _line.strokeWidth = 1.5;
          _line.color = _c(0.7, hue, 0.4, 0.9);
          canvas.drawRRect(rr, _line);
        }
        break;
      case 2:
        {
          // Circuit
          _paint.color = _c(1, hue, 0.55, 0.32);
          canvas.drawRect(rect, _paint);
          _line.strokeWidth = 1;
          _line.color = _c(0.35, hue, 0.9, 0.65);
          for (var x = s.x + 8; x < s.x + s.width - 2; x += 14) {
            canvas.drawLine(Offset(x, top + 3), Offset(x, top + blockH - 3), _line);
          }
          _line.strokeWidth = 2;
          _line.color = _c(0.9, hue, 0.95, 0.7);
          canvas.drawLine(Offset(s.x, top + 1), Offset(s.x + s.width, top + 1), _line);
          canvas.save();
          canvas.clipRect(rect);
          final sx = s.x + ((_time * 110 + level * 23) % (s.width + 40)) - 20;
          _paint.color = _c(0.4, hue, 0.9, 0.85);
          canvas.drawRect(Rect.fromLTWH(sx, top, 10, blockH), _paint);
          canvas.restore();
        }
        break;
      case 3:
        {
          // Cosmic
          final rr = RRect.fromRectAndRadius(rect, const Radius.circular(11));
          _paint.shader = ui.Gradient.linear(
            Offset(s.x, top),
            Offset(s.x, top + blockH),
            [_c(1, hue, 0.7, 0.62), _c(1, hue + 50, 0.7, 0.32)],
          );
          canvas.drawRRect(rr, _paint);
          _paint.shader = null;
          for (var k = 0; k < 3; k++) {
            final fx = s.x + s.width * ((level * 0.37 + k * 0.31) % 1.0);
            final fy = top + blockH * (0.25 + 0.5 * ((level * 0.53 + k * 0.17) % 1.0));
            final a = 0.3 + 0.7 * (0.5 + 0.5 * math.sin(_time * 3 + level + k * 2));
            _paint.color = _c(a, 0, 0, 1);
            canvas.drawRect(Rect.fromCenter(center: Offset(fx, fy), width: 7, height: 1.5), _paint);
            canvas.drawRect(Rect.fromCenter(center: Offset(fx, fy), width: 1.5, height: 7), _paint);
          }
        }
        break;
      case 4:
        {
          // Gold
          final rr = RRect.fromRectAndRadius(rect, const Radius.circular(4));
          _paint.shader = ui.Gradient.linear(
            Offset(s.x, top),
            Offset(s.x + s.width, top + blockH),
            [_c(1, 48, 0.9, 0.68), _c(1, 38, 0.85, 0.4)],
          );
          canvas.drawRRect(rr, _paint);
          _paint.shader = null;
          final facet = Path()
            ..moveTo(s.x, top)
            ..lineTo(s.x + s.width * 0.45, top)
            ..lineTo(s.x, top + blockH)
            ..close();
          _paint.color = _c(0.3, 50, 0.95, 0.85);
          canvas.drawPath(facet, _paint);
          canvas.save();
          canvas.clipRRect(rr);
          final sh = s.x + ((_time * 90 + level * 31) % (s.width + 80)) - 40;
          final band = Path()
            ..moveTo(sh, top)
            ..lineTo(sh + 16, top)
            ..lineTo(sh + 4, top + blockH)
            ..lineTo(sh - 12, top + blockH)
            ..close();
          _paint.color = _c(0.45, 50, 1, 0.95);
          canvas.drawPath(band, _paint);
          canvas.restore();
          _line.strokeWidth = 1.5;
          _line.color = _c(0.8, 45, 0.9, 0.75);
          canvas.drawRRect(rr, _line);
        }
        break;
      case 5:
        {
          // Prism
          final h0 = (_time * 90 + level * 22) % 360;
          final rr = RRect.fromRectAndRadius(rect, const Radius.circular(6));
          _paint.shader = ui.Gradient.linear(
            Offset(s.x, top),
            Offset(s.x + s.width, top),
            [_c(1, h0, 0.9, 0.6), _c(1, h0 + 70, 0.9, 0.55)],
          );
          canvas.drawRRect(rr, _paint);
          _paint.shader = null;
          _paint.color = _c(0.3, 0, 0, 1);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(s.x + 3, top + 2, math.max(0.0, s.width - 6), blockH * 0.3),
              const Radius.circular(4),
            ),
            _paint,
          );
        }
        break;
      default:
        {
          // Neon
          _paint.color = _c(1, hue, 0.6, 0.55);
          canvas.drawRect(rect, _paint);
        }
        break;
    }
  }
}
