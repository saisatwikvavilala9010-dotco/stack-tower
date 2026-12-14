import 'dart:math' as math;

/// Tower block. [x] = left edge in logical units (field spans 0..fieldWidth).
class Slab {
  const Slab(this.x, this.width);
  final double x;
  final double width;
  double get right => x + width;
}

class StackConfig {
  const StackConfig({
    this.fieldWidth = 360,
    this.startWidth = 200,
    this.minWidth = 1,
    this.perfectTolerance = 4,
    this.comboForRegain = 3,
    this.regain = 10,
    this.baseSpeed = 140,
    this.speedStep = 12,
    this.rampEvery = 5,
    this.maxSpeed = 420,
  });

  final double fieldWidth;
  final double startWidth;

  /// Overlap below this = game over.
  final double minWidth;

  /// |dx| <= this counts as perfect (snaps to the block below).
  final double perfectTolerance;

  /// Perfect-drop streak needed before width starts regrowing.
  final int comboForRegain;
  final double regain;

  final double baseSpeed;
  final double speedStep;
  final int rampEvery;
  final double maxSpeed;
}

class DropResult {
  const DropResult({
    required this.gameOver,
    required this.perfect,
    required this.combo,
    this.placed,
    this.cut,
  });

  final bool gameOver;
  final bool perfect;
  final int combo;

  /// New top block (null on game over).
  final Slab? placed;

  /// Trimmed piece that falls away (null if nothing trimmed).
  final Slab? cut;
}

/// Pure game rules. No Flutter/Flame imports, fully unit-testable.
abstract final class StackLogic {
  static DropResult drop(
    Slab below,
    Slab moving,
    int combo, [
    StackConfig cfg = const StackConfig(),
  ]) {
    final left = math.max(below.x, moving.x);
    final right = math.min(below.right, moving.right);
    final overlap = right - left;

    // Also catches NaN/Infinity from corrupt input.
    if (!overlap.isFinite || overlap < cfg.minWidth) {
      final ok = moving.x.isFinite && moving.width.isFinite;
      return DropResult(
        gameOver: true,
        perfect: false,
        combo: 0,
        cut: ok ? moving : null,
      );
    }

    if ((moving.x - below.x).abs() <= cfg.perfectTolerance) {
      final nextCombo = combo + 1;
      var w = below.width;
      if (nextCombo >= cfg.comboForRegain) {
        w = math.min(w + cfg.regain, cfg.startWidth);
      }
      final x = math.max(
        0.0,
        math.min(below.x - (w - below.width) / 2, cfg.fieldWidth - w),
      );
      return DropResult(
        gameOver: false,
        perfect: true,
        combo: nextCombo,
        placed: Slab(x, w),
      );
    }

    Slab? cut;
    if (moving.x < below.x) {
      final w = below.x - moving.x;
      if (w > 0) cut = Slab(moving.x, w);
    } else {
      final w = moving.right - below.right;
      if (w > 0) cut = Slab(below.right, w);
    }
    return DropResult(
      gameOver: false,
      perfect: false,
      combo: 0,
      placed: Slab(left, overlap),
      cut: cut,
    );
  }

  /// Slide speed (units/s) for the current score. Monotonic, capped.
  static double speedFor(int score, [StackConfig cfg = const StackConfig()]) {
    final s = score < 0 ? 0 : score;
    return math.min(cfg.maxSpeed, cfg.baseSpeed + (s ~/ cfg.rampEvery) * cfg.speedStep);
  }

  /// Daily streak. Same day keeps, next day +1, gap or clock rollback resets/keeps safely.
  static int nextStreak({
    required int streak,
    required DateTime? last,
    required DateTime today,
  }) {
    if (last == null) return 1;
    final t = DateTime.utc(today.year, today.month, today.day);
    final l = DateTime.utc(last.year, last.month, last.day);
    final diff = t.difference(l).inDays;
    if (diff <= 0) return math.max(streak, 1); // same day or clock moved back
    if (diff == 1) return streak + 1;
    return 1;
  }
}
