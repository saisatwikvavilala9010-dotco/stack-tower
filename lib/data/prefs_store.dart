import 'package:shared_preferences/shared_preferences.dart';

import '../logic/sanitize.dart';
import '../logic/stack_logic.dart';

/// Local persistence. Values are cached + sanitized on load; writes are clamped.
class PrefsStore {
  PrefsStore._(this._p) {
    _best = Sanitize.clampInt(_readInt(_kBest), 0, Sanitize.maxScore, 0);
    _streak = Sanitize.clampInt(_readInt(_kStreak), 0, Sanitize.maxStreak, 0);
    _theme = Sanitize.clampInt(_readInt(_kTheme), 0, 2, 0);
  }

  static Future<PrefsStore> load() async =>
      PrefsStore._(await SharedPreferences.getInstance());

  static const _kBest = 'best';
  static const _kStreak = 'streak';
  static const _kLast = 'last_play_day';
  static const _kTheme = 'theme';

  final SharedPreferences _p;
  late int _best;
  late int _streak;
  late int _theme;

  int get best => _best;
  int get streak => _streak;
  int get theme => _theme;

  // getInt/getString can throw if the stored type was altered.
  int? _readInt(String k) {
    try {
      return _p.getInt(k);
    } catch (_) {
      return null;
    }
  }

  String? _readString(String k) {
    try {
      return _p.getString(k);
    } catch (_) {
      return null;
    }
  }

  Future<void> setBest(int v) {
    _best = Sanitize.clampInt(v, 0, Sanitize.maxScore, _best);
    return _p.setInt(_kBest, _best);
  }

  Future<void> setTheme(int v) {
    _theme = Sanitize.clampInt(v, 0, 2, 0);
    return _p.setInt(_kTheme, _theme);
  }

  Future<void> registerPlay(DateTime now) async {
    final last = Sanitize.parseDay(_readString(_kLast));
    _streak = Sanitize.clampInt(
      StackLogic.nextStreak(streak: _streak, last: last, today: now),
      0,
      Sanitize.maxStreak,
      1,
    );
    await _p.setInt(_kStreak, _streak);
    await _p.setString(_kLast, Sanitize.formatDay(now));
  }
}
