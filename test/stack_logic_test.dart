import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower/logic/sanitize.dart';
import 'package:stack_tower/logic/stack_logic.dart';

void main() {
  const cfg = StackConfig(); // field 360, start 200, tol 4, regain 10 @ combo 3
  const below = Slab(80, 200);

  group('drop', () {
    test('perfect drop keeps width, snaps x, increments combo', () {
      final r = StackLogic.drop(below, const Slab(82, 200), 0, cfg);
      expect(r.gameOver, false);
      expect(r.perfect, true);
      expect(r.combo, 1);
      expect(r.placed!.x, 80);
      expect(r.placed!.width, 200);
      expect(r.cut, isNull);
    });

    test('offset right trims overhang on the right', () {
      final r = StackLogic.drop(below, const Slab(100, 200), 2, cfg);
      expect(r.perfect, false);
      expect(r.combo, 0);
      expect(r.placed!.x, 100);
      expect(r.placed!.width, 180);
      expect(r.cut!.x, 280);
      expect(r.cut!.width, 20);
    });

    test('offset left trims overhang on the left', () {
      final r = StackLogic.drop(below, const Slab(60, 200), 0, cfg);
      expect(r.placed!.x, 80);
      expect(r.placed!.width, 180);
      expect(r.cut!.x, 60);
      expect(r.cut!.width, 20);
    });

    test('no overlap = game over, whole block falls', () {
      final r = StackLogic.drop(const Slab(0, 100), const Slab(100, 100), 5, cfg);
      expect(r.gameOver, true);
      expect(r.combo, 0);
      expect(r.placed, isNull);
      expect(r.cut, isNotNull);
    });

    test('NaN input = game over, no crash', () {
      final r = StackLogic.drop(below, const Slab(double.nan, 200), 0, cfg);
      expect(r.gameOver, true);
      expect(r.cut, isNull);
    });

    test('combo >= 3 regrows width, centered', () {
      final r = StackLogic.drop(const Slab(80, 150), const Slab(80, 150), 2, cfg);
      expect(r.combo, 3);
      expect(r.placed!.width, 160);
      expect(r.placed!.x, 75);
    });

    test('regrowth capped at startWidth', () {
      final r = StackLogic.drop(const Slab(80, 195), const Slab(80, 195), 5, cfg);
      expect(r.placed!.width, 200);
    });

    test('regrown block stays inside the field', () {
      final r = StackLogic.drop(const Slab(0, 195), const Slab(0, 195), 5, cfg);
      expect(r.placed!.x, greaterThanOrEqualTo(0));
      expect(r.placed!.right, lessThanOrEqualTo(cfg.fieldWidth));
    });
  });

  group('speedFor', () {
    test('starts at base', () => expect(StackLogic.speedFor(0, cfg), 140));
    test('ramps every 5', () => expect(StackLogic.speedFor(5, cfg), 152));
    test('capped', () => expect(StackLogic.speedFor(100000, cfg), 420));
    test('negative score safe', () => expect(StackLogic.speedFor(-9, cfg), 140));
    test('monotonic', () {
      var prev = 0.0;
      for (var s = 0; s < 500; s++) {
        final v = StackLogic.speedFor(s, cfg);
        expect(v, greaterThanOrEqualTo(prev));
        prev = v;
      }
    });
  });

  group('nextStreak', () {
    final today = DateTime(2026, 12, 7);
    test('first play', () {
      expect(StackLogic.nextStreak(streak: 0, last: null, today: today), 1);
    });
    test('same day keeps', () {
      expect(StackLogic.nextStreak(streak: 4, last: DateTime(2026, 12, 7), today: today), 4);
    });
    test('next day increments', () {
      expect(StackLogic.nextStreak(streak: 4, last: DateTime(2026, 12, 6), today: today), 5);
    });
    test('gap resets', () {
      expect(StackLogic.nextStreak(streak: 4, last: DateTime(2026, 12, 1), today: today), 1);
    });
    test('clock rolled back does not inflate or crash', () {
      expect(StackLogic.nextStreak(streak: 4, last: DateTime(2026, 12, 20), today: today), 4);
    });
  });

  group('Sanitize', () {
    test('clampInt', () {
      expect(Sanitize.clampInt(5, 0, 10, 0), 5);
      expect(Sanitize.clampInt(-5, 0, 10, 0), 0);
      expect(Sanitize.clampInt(999999999, 0, 10, 0), 10);
      expect(Sanitize.clampInt('x', 0, 10, 3), 3);
      expect(Sanitize.clampInt(null, 0, 10, 3), 3);
    });
    test('parseDay', () {
      expect(Sanitize.parseDay('2026-12-07'), isNotNull);
      expect(Sanitize.parseDay('garbage'), isNull);
      expect(Sanitize.parseDay(null), isNull);
      expect(Sanitize.parseDay('2026-12-07<script>'), isNull);
    });
    test('formatDay round-trips', () {
      final s = Sanitize.formatDay(DateTime(2026, 1, 5));
      expect(s, '2026-01-05');
    });
  });
}
