class ZoneInfo {
  const ZoneInfo(this.name, this.threshold, this.hue);
  final String name;

  /// Score at which this zone begins.
  final int threshold;

  /// Base hue (0-360) for the zone's color palette.
  final double hue;
}

/// Pure zone rules. No Flutter imports, fully unit-testable.
abstract final class Zones {
  static const List<ZoneInfo> all = [
    ZoneInfo('Neon', 0, 200),
    ZoneInfo('Glass', 10, 190),
    ZoneInfo('Circuit', 30, 150),
    ZoneInfo('Cosmic', 60, 270),
    ZoneInfo('Gold', 100, 45),
    ZoneInfo('Prism', 200, 300),
  ];

  /// Zone index for a score (negative scores count as zone 0).
  static int zoneFor(int score) {
    var z = 0;
    for (var i = 0; i < all.length; i++) {
      if (score >= all[i].threshold) z = i;
    }
    return z;
  }

  /// Score where the next zone starts, or null in the last zone.
  static int? nextThreshold(int score) {
    final z = zoneFor(score);
    return z + 1 < all.length ? all[z + 1].threshold : null;
  }

  /// Blocks left until the next zone (0 in the last zone).
  static int blocksToNext(int score) {
    final n = nextThreshold(score);
    return n == null ? 0 : n - (score < 0 ? 0 : score);
  }
}
