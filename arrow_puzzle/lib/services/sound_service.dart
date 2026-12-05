import 'package:audioplayers/audioplayers.dart';

import 'app_state.dart';

enum Sfx { tap, slide, bump, win, coin, undo, bubble }

/// Tiny sound layer. Every failure is swallowed so a missing audio device can
/// never interrupt a tap.
class SoundService {
  SoundService._();

  static final List<AudioPlayer> _players = [];
  static int _cursor = 0;

  static AudioPlayer _player() {
    if (_players.length < 3) {
      final player = AudioPlayer();
      _players.add(player);
      return player;
    }
    _cursor = (_cursor + 1) % _players.length;
    return _players[_cursor];
  }

  /// Hard mute for contexts without an audio backend, such as widget tests.
  static bool muted = false;

  static final AudioPlayer _music = AudioPlayer();
  static bool _musicStarted = false;

  /// Starts, pauses or resumes the ambient loop to match the saved toggle.
  static Future<void> syncMusic() async {
    if (muted) return;
    try {
      if (AppState.instance.musicOn) {
        if (!_musicStarted) {
          _musicStarted = true;
          await _music.setReleaseMode(ReleaseMode.loop);
          await _music.play(
            AssetSource('sounds/music_loop.wav'),
            volume: 0.16,
          );
        } else {
          await _music.resume();
        }
      } else {
        await _music.pause();
      }
    } catch (_) {
      // Music is decoration, never a requirement.
    }
  }

  static Future<void> play(Sfx sfx) async {
    if (muted || !AppState.instance.soundOn) return;
    try {
      final player = _player();
      await player.stop();
      await player.play(
        AssetSource('sounds/${sfx.name}.wav'),
        volume: sfx == Sfx.bump ? 0.55 : sfx == Sfx.bubble ? 0.5 : 0.7,
      );
    } catch (_) {
      // Audio is decoration, never a requirement.
    }
  }
}
