/// Validation for anything read from storage. Treat prefs as untrusted input.
abstract final class Sanitize {
  static const int maxScore = 100000;
  static const int maxStreak = 3650;

  static int clampInt(Object? v, int min, int max, int fallback) {
    if (v is! int) return fallback;
    if (v < min) return min;
    if (v > max) return max;
    return v;
  }

  static final RegExp _dayRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static DateTime? parseDay(Object? v) {
    if (v is! String || !_dayRe.hasMatch(v)) return null;
    return DateTime.tryParse(v);
  }

  static String formatDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
