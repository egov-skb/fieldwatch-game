// The music: every scene has a track, and it starts, fades and stops when it
// should.

import 'dart:io';

import 'package:fieldwatch_game/game/music.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';

class FakeLoops implements LoopPlayer {
  final Map<String, double> volumes = {};
  final Set<String> paused = {};
  int starts = 0;

  @override
  Future<String?> start(String asset, double volume) async {
    starts++;
    volumes[asset] = volume;
    return asset;
  }

  @override
  void setVolume(String loop, double volume) => volumes[loop] = volume;
  @override
  void pause(String loop) => paused.add(loop);
  @override
  void resume(String loop) => paused.remove(loop);

  Set<String> get heard => {
    for (final MapEntry(:key, :value) in volumes.entries)
      if (value > 0 && !paused.contains(key)) key,
  };
}

void main() {
  late FakeLoops player;
  late Music music;

  /// Three seconds of frames: longer than any fade.
  Future<void> play() async {
    for (var i = 0; i < 180; i++) {
      music.tick(1 / 60);
      await Future<void>.value();
    }
  }

  setUp(() {
    player = FakeLoops();
    music = Music(player)..scene('village_day');
  });

  test('every scene has a track, and every track its file', () {
    final scenes = SceneManifest.parse(
      File(SceneManifest.path).readAsStringSync(),
    );
    expect(Track.scenes.toSet(), scenes.toSet());
    for (final track in Track.values) {
      expect(File(track.asset).existsSync(), isTrue, reason: track.asset);
    }
  });

  test('nothing plays before the first click or key', () async {
    await play();
    expect(player.starts, 0);
    music.wake();
    await play();
    expect(player.heard, {Track.village.asset});
    expect(player.volumes[Track.village.asset], Music.volume);
  });

  test('a new scene fades to its own track, with never both forever', () async {
    music.wake();
    await play();
    music.scene('hills_no_signal');
    await play();
    expect(player.heard, {Track.calm.asset});
    expect(player.paused, {Track.village.asset});
  });

  test('scenes that share a track do not interrupt it', () async {
    music.wake();
    await play();
    music.scene('doorstep');
    music.tick(1 / 60);
    expect(player.starts, 1);
    expect(player.volumes[Track.village.asset], Music.volume);
  });

  test('a track that comes back goes on, not over', () async {
    music.wake();
    await play();
    music.scene('control_room');
    await play();
    music.scene('village_day');
    await play();
    expect(player.heard, {Track.village.asset});
    expect(player.starts, 2);
  });

  test('turning the music off silences it, through scene changes', () async {
    music.wake();
    await play();
    music.toggle();
    await play();
    expect(player.heard, isEmpty);
    music.scene('market');
    await play();
    expect(player.starts, 1);
    music.toggle();
    await play();
    expect(player.heard, {Track.check.asset});
  });
}
