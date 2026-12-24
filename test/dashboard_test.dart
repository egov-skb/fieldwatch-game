import 'dart:io';

import 'package:fieldwatch_game/logic/flags.dart';
import 'package:fieldwatch_game/logic/phone.dart';
import 'package:fieldwatch_game/logic/roles.dart';
import 'package:fieldwatch_game/logic/session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const folder = PhoneFlow.dashboardFolder;
  final flow = PhoneFlow.parse(
    File('$folder/flow.json').readAsStringSync(),
    folder: folder,
  );

  test('every tap is inside the screen, and every screen is there', () {
    for (final MapEntry(key: id, value: step) in flow.steps.entries) {
      expect(File(step.image).existsSync(), isTrue, reason: step.image);
      expect(step.taps, isNotEmpty, reason: id);
      for (final tap in step.taps) {
        expect(tap.x >= 0 && tap.x + tap.w <= flow.width, isTrue, reason: id);
        expect(tap.y >= 0 && tap.y + tap.h <= flow.height, isTrue, reason: id);
      }
    }
  });

  test('every chapter ends', () {
    for (final chapter in flow.chapters.values) {
      var id = chapter.start;
      expect(flow.steps, contains(id));
      for (var n = 0; flow.steps.containsKey(id); n++) {
        expect(n, lessThan(9), reason: 'goes round');
        id = flow.steps[id]!.taps.first.to;
      }
    }
  });

  /// Plays every order of flags and every answer, and looks for its screens.
  test('the list offers the open flags, whatever was decided before', () {
    void next(List<(int, Decision)> done) {
      final s = GameSession();
      for (final (i, decision) in done) {
        final flag = s.deskCases[i];
        s.openReview(flag);
        s.settle(flag, decision, flag.answersFor(decision).first);
      }
      if (s.deskDone) return;
      final open = [
        for (final c in s.deskCases)
          if (!s.statusOf(c).isDone) c.id,
      ];
      var step = flow.steps[flow.chapters[s.listChapter]!.start]!;
      if (step.autoMs != null) step = flow.steps[step.taps.single.to]!;
      expect(step.isChoice, isTrue);
      expect(step.taps.map((t) => t.area), open, reason: s.listChapter);
      for (final (i, c) in s.deskCases.indexed) {
        if (!open.contains(c.id)) continue;
        for (final d in Decision.values) {
          next([...done, (i, d)]);
        }
      }
    }

    next([]);
  });

  test('Meera can read the reported flag, and nothing offers a change', () {
    var step = flow.steps[flow.chapters['reported']!.start]!;
    expect(step.taps.single.area, 'open');
    step = flow.steps[step.taps.single.to]!;
    expect(step.taps.single.area, 'read only');
    expect(flow.steps, isNot(contains(step.taps.single.to)));
  });

  test('every answer to a flag has its own screens, with its words', () {
    for (final seen in [true, false]) {
      for (final flag in GameSession().deskCases) {
        expect(flow.chapters, contains('open_${flag.id}'));
        for (final decision in Decision.values) {
          for (final answer in flag.answersFor(decision)) {
            final s = GameSession()..openReview(flag);
            if (seen) {
              for (var i = 0; i < flag.clues.length; i++) {
                s.see(flag, i);
              }
            }
            s.settle(flag, decision, answer);
            final id = s.settledChapter(flag);
            expect(flow.chapters[id]?.title, answer.label, reason: id);
          }
        }
      }
    }
  });

  test("Samuel's review is there for every way the flags were settled", () {
    for (final market in Decision.values) {
      for (final hills in Decision.values) {
        for (final stock in Decision.values) {
          final s = GameSession();
          for (final (i, d) in [market, hills, stock].indexed) {
            final flag = s.deskCases[i];
            s.openReview(flag);
            s.settle(flag, d, flag.answersFor(d).first);
          }
          expect(flow.chapters, contains(s.weekChapter));
        }
      }
    }
    expect(flow.chapters, contains('learned'));
  });

  test(
    "Samuel's answer about the rule is saved where FieldWatch offers it",
    () {
      final saved = [
        for (final a in ruleQuestion.answers)
          (GameSession()..ruleAnswer = a).ruleChapter,
      ];
      expect(saved, [null, 'learned_accept', 'learned_reject']);
      expect(flow.chapters.keys, containsAll(saved.nonNulls));
    },
  );
}
