import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower/logic/zones.dart';

void main() {
  group('Zones.zoneFor', () {
    test('boundaries', () {
      expect(Zones.zoneFor(0), 0);
      expect(Zones.zoneFor(9), 0);
      expect(Zones.zoneFor(10), 1);
      expect(Zones.zoneFor(29), 1);
      expect(Zones.zoneFor(30), 2);
      expect(Zones.zoneFor(59), 2);
      expect(Zones.zoneFor(60), 3);
      expect(Zones.zoneFor(99), 3);
      expect(Zones.zoneFor(100), 4);
      expect(Zones.zoneFor(199), 4);
      expect(Zones.zoneFor(200), 5);
    });
    test('huge and negative scores are safe', () {
      expect(Zones.zoneFor(100000000), 5);
      expect(Zones.zoneFor(-5), 0);
    });
    test('monotonic', () {
      var prev = 0;
      for (var s = 0; s < 400; s++) {
        final z = Zones.zoneFor(s);
        expect(z, greaterThanOrEqualTo(prev));
        prev = z;
      }
    });
  });

  group('next zone', () {
    test('nextThreshold', () {
      expect(Zones.nextThreshold(0), 10);
      expect(Zones.nextThreshold(10), 30);
      expect(Zones.nextThreshold(199), 200);
      expect(Zones.nextThreshold(200), isNull);
    });
    test('blocksToNext', () {
      expect(Zones.blocksToNext(7), 3);
      expect(Zones.blocksToNext(10), 20);
      expect(Zones.blocksToNext(200), 0);
      expect(Zones.blocksToNext(-3), 10);
    });
  });

  test('zone table is ordered and valid', () {
    for (var i = 1; i < Zones.all.length; i++) {
      expect(Zones.all[i].threshold, greaterThan(Zones.all[i - 1].threshold));
    }
    for (final z in Zones.all) {
      expect(z.hue, inInclusiveRange(0, 360));
    }
  });
}
