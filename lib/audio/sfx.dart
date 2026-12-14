import 'package:flame_audio/flame_audio.dart';

/// Sound effects. Every call is fail-safe: audio problems never crash the game.
class Sfx {
  Sfx({this.enabled = true});

  bool enabled;

  static const List<String> _files = [
    'drop.wav',
    'gameover.wav',
    'zone.wav',
    'best.wav',
    'perfect_0.wav',
    'perfect_1.wav',
    'perfect_2.wav',
    'perfect_3.wav',
    'perfect_4.wav',
    'perfect_5.wav',
    'perfect_6.wav',
    'perfect_7.wav',
  ];

  Future<void> preload() async {
    try {
      await FlameAudio.audioCache.loadAll(_files);
    } catch (_) {
      // Missing/unsupported audio: game still works silently.
    }
  }

  Future<void> _play(String file, double volume) async {
    if (!enabled) return;
    try {
      await FlameAudio.play(file, volume: volume);
    } catch (_) {}
  }

  void drop() => _play('drop.wav', 0.7);

  void gameOver() => _play('gameover.wav', 0.8);

  /// New zone fanfare.
  void zoneUp() => _play('zone.wav', 0.9);

  /// New personal best sparkle.
  void best() => _play('best.wav', 0.9);

  /// Pitch rises with the combo (capped at the 8th note).
  void perfect(int combo) {
    final i = combo < 1 ? 0 : (combo > 8 ? 7 : combo - 1);
    _play('perfect_$i.wav', 0.8);
  }
}
