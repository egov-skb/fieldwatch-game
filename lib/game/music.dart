import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_game_engine/just_game_engine.dart';

/// The background music, each a loop made by `tool/make_music.py`.
enum Track {
  /// A sunny morning, going door to door.
  village,

  /// Looking for the reason behind a flag.
  check,

  /// Far from any network, or late in the evening.
  calm,

  /// The campaign office, and the story's end.
  campaign;

  String get asset => 'assets/music/$name.ogg';

  static const _ofScene = {
    'village_day': village,
    'doorstep': village,
    'market': check,
    'supply_store': check,
    'supervisor_office': check,
    'dashboard_screen': check,
    'village_night': calm,
    'hills_no_signal': calm,
    'control_room': campaign,
  };

  static Iterable<String> get scenes => _ofScene.keys;

  static Track of(String scene) => _ofScene[scene] ?? village;
}

/// What [Music] needs of a player.
abstract interface class LoopPlayer {
  /// Starts [asset] from its beginning, over and over. Null when it cannot.
  Future<String?> start(String asset, double volume);
  void setVolume(String loop, double volume);
  void pause(String loop);
  void resume(String loop);
}

/// The engine's player.
///
/// The loops play as decoded sounds, not with `engine.music`: on the web that
/// one leaves a gap at the end of a loop, and stays silent for good when the
/// browser refuses it before the player's first click.
class EngineLoops implements LoopPlayer {
  EngineLoops(this._audio);

  final AudioEngine _audio;

  @override
  Future<String?> start(String asset, double volume) => _audio.playSfx(
    asset,
    volume: volume,
    loop: true,
    channel: AudioChannel.music,
  );

  @override
  void setVolume(String loop, double volume) =>
      unawaited(_audio.setSfxVolume(loop, volume));

  @override
  void pause(String loop) => unawaited(_audio.pauseSfx(loop));

  @override
  void resume(String loop) => unawaited(_audio.resumeSfx(loop));
}

/// Plays the track of the scene, and fades from one to the next. A track that
/// comes back goes on from where it was. The engine itself pauses it all while
/// the page is hidden.
class Music {
  Music(this._player);

  final LoopPlayer _player;

  /// Under the game's quiet sounds, so that they stay clear.
  static const double volume = 0.4;

  static const double _fadeInSeconds = 1.2;
  static const double _fadeOutSeconds = 0.6;

  /// The player's choice.
  final ValueNotifier<bool> on = ValueNotifier(true);

  final Map<Track, _Loop> _loops = {};
  Track? _track;
  bool _awake = false;

  /// The track that should be heard now, if any.
  Track? get playing => _awake && on.value ? _track : null;

  void toggle() => on.value = !on.value;

  /// The scene changed.
  void scene(String name) => _track = Track.of(name);

  /// The player's first click or key: browsers allow no sound before it.
  void wake() => _awake = true;

  /// Once a frame, [seconds] after the last one.
  void tick(double seconds) {
    final wanted = playing;
    if (wanted != null && !_loops.containsKey(wanted)) _start(wanted);
    for (final MapEntry(key: track, value: loop) in _loops.entries) {
      final id = loop.id;
      if (id == null) continue;
      final level = track == wanted
          ? (loop.level + seconds / _fadeInSeconds).clamp(0.0, 1.0)
          : (loop.level - seconds / _fadeOutSeconds).clamp(0.0, 1.0);
      if (level > 0 && loop.paused) {
        _player.resume(id);
        loop.paused = false;
      }
      if (level != loop.level) {
        loop.level = level;
        _player.setVolume(id, volume * level);
      }
      if (level == 0 && !loop.paused) {
        _player.pause(id);
        loop.paused = true;
      }
    }
  }

  void _start(Track track) {
    final loop = _loops[track] = _Loop();
    unawaited(
      _player
          .start(track.asset, 0)
          .then(
            // Without an id the game goes on without this track.
            (id) => loop.id = id,
            onError: (Object e) {
              debugPrint('No music: $e');
              return null;
            },
          ),
    );
  }

  void dispose() => on.dispose();
}

class _Loop {
  /// Null until it has loaded.
  String? id;

  /// 0..1, before [Music.volume].
  double level = 0;
  bool paused = false;
}
