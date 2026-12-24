// The effects: every scene has a look that keeps the game readable, and the
// pictures they need are there.

import 'dart:convert';
import 'dart:io';

import 'package:fieldwatch_game/fx/moods.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine_formats/just_game_engine_formats.dart';

void main() {
  final scenes = SceneManifest.parse(
    File(SceneManifest.path).readAsStringSync(),
  );

  test('every scene has a mood, and every mood a scene', () {
    expect(Mood.scenes.toSet(), scenes.toSet());
  });

  test('the pictures a mood needs exist', () {
    for (final scene in scenes) {
      final mood = Mood.of(scene);
      for (final name in [
        if (mood.isCutOut) ...[mood.sky!, '${scene}_near'],
        ?mood.grass,
      ]) {
        expect(
          File('assets/fx/$name.png').existsSync(),
          isTrue,
          reason: '$scene needs $name: run tool/make_fx.py',
        );
      }
    }
  });

  test('screens to read are drawn as painted', () {
    expect(Mood.of('dashboard_screen').plain, isTrue);
  });

  test('looks stay gentle, and lights within what the engine draws', () {
    for (final scene in scenes) {
      final mood = Mood.of(scene);
      expect(mood.contrast, inInclusiveRange(0.9, 1.15), reason: scene);
      expect(mood.vignette, lessThanOrEqualTo(0.6), reason: scene);
      expect(mood.glows.length, lessThanOrEqualTo(16), reason: scene);
      expect(mood.glows.isEmpty || mood.ambient != null, isTrue, reason: scene);
    }
  });

  test('the look file is a screen material the engine can read', () {
    final text = File('assets/fx/look.material2d.json').readAsStringSync();
    expect(jsonDecode(text), isA<Map<String, dynamic>>());
    final file = Material2DFile.parse(text);
    expect(file.kind, Material2DKind.screen);
    expect(file.effects.keys, containsAll(['bloom', 'grade', 'vignette']));
  });

  test('far things move less than the scene, near ones more', () {
    // Where each is in the view after the view has moved 100 to the right.
    double inView(double by) => parallax(200, 100, by) - 100;
    expect(inView(0), 200);
    expect(inView(1), 100);
    expect(inView(0.3), closeTo(170, 1e-9));
    expect(inView(1.35), lessThan(100));
  });

  test('beams of light stay on their ground when the view moves', () {
    List<(double, double)> beams(double left, {double sceneWidth = 640}) =>
        beamsOn(150, width: 34, left: left, sceneWidth: sceneWidth).toList();
    expect(beams(0), [(150, 1)]);
    // The same place as before, and the next one coming in.
    expect(beams(100).map((b) => b.$1), [150, 470]);
    expect(beams(100).last.$2, closeTo(0.26, 0.01));
    expect(beams(320), [(470, 1)]);
    // A scene as wide as the view has each beam once.
    expect(beams(0, sceneWidth: 320), hasLength(1));
  });

  test('wrapping and flicker stay in range', () {
    for (var i = -1000.0; i < 1000; i += 37) {
      expect(wrap(i, -90, 360), inInclusiveRange(-90, 360));
      expect(flicker(i, 3), inInclusiveRange(0.85, 1.15));
    }
  });
}
