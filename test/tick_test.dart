import 'dart:convert';
import 'dart:io';

import 'package:fieldwatch_game/game/stage.dart';
import 'package:fieldwatch_game/ui/tick_portrait.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("the portrait's moods match Tick's sheet", () {
    final sheet =
        jsonDecode(File('assets/sprites/tick.json').readAsStringSync())
            as Map<String, dynamic>;
    final clips = sheet['clips'] as Map<String, dynamic>;
    expect(clips.keys, TickMood.values.map((m) => m.name));
    for (final mood in TickMood.values) {
      final clip = clips[mood.name] as Map<String, dynamic>;
      expect(clip['row'], mood.index);
      expect(clip['end'], mood.frames - 1);
      expect(1000 / (clip['fps'] as num), closeTo(mood.ms, 0.1));
      expect(mood.still, lessThan(mood.frames));
    }
  });

  test("Tick is about half size, on whole pixels of the screen", () {
    expect(Stage.tickScale(4), 0.5);
    expect(Stage.tickScale(6), 0.5);
    for (var zoom = 2; zoom <= 12; zoom++) {
      final scale = Stage.tickScale(zoom.toDouble());
      expect(scale * zoom, closeTo((scale * zoom).round(), 1e-9));
      expect(scale, inInclusiveRange(0.4, 0.67));
    }
  });

  Offset shown(WidgetTester tester) {
    final transform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(TickPortrait),
        matching: find.byType(Transform),
      ),
    );
    final t = transform.transform.getTranslation();
    return Offset(t.x, t.y);
  }

  Widget portrait({required bool still}) => MediaQuery(
    data: MediaQueryData(disableAnimations: still),
    child: const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: TickPortrait(mood: TickMood.talk, text: 'Hello there'),
      ),
    ),
  );

  testWidgets('Tick talks, then goes quiet', (tester) async {
    await tester.pumpWidget(portrait(still: false));
    final first = shown(tester);
    await tester.pump(const Duration(milliseconds: 130));
    expect(shown(tester).dx, lessThan(first.dx));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 130));
    }
    expect(shown(tester).dy, 0, reason: 'the idle row');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Tick stays still when animations are off', (tester) async {
    await tester.pumpWidget(portrait(still: true));
    final first = shown(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(shown(tester), first);
  });
}
