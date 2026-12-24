import 'package:fieldwatch_game/logic/flags.dart';
import 'package:fieldwatch_game/logic/roles.dart';
import 'package:fieldwatch_game/logic/visits.dart';
import 'package:flutter_test/flutter_test.dart';

Iterable<String> _allText() sync* {
  yield* Role.values.expand((r) => [r.title, r.goal, r.who, r.job, r.outro]);
  yield* [...weekLines, ...ruleLines].map((l) => l.text);
  for (final q in [doorQuestion, planQuestion, ruleQuestion]) {
    yield q.text;
    yield* q.answers.expand((a) => [a.label, a.feedback]);
  }
  for (final c in flagCases) {
    yield* [c.title, c.place, c.intro, c.finding];
    for (final clue in c.clues) {
      yield clue.label;
      yield* clue.lines.map((l) => l.text);
    }
    for (final a in [...c.followUps, ...c.dismissals]) {
      yield* [a.label, a.feedback, ?a.outcome];
    }
  }
  for (final v in homeVisits) {
    yield* v.lines.map((l) => l.text);
    yield* [v.whenFits, v.whenNot];
  }
}

void main() {
  test('every flag has exactly one fitting answer', () {
    for (final c in flagCases) {
      final fitting = [...c.followUps, ...c.dismissals].where((a) => a.fits);
      expect(fitting, hasLength(1), reason: c.id);
      expect(c.answersFor(c.fittingDecision), contains(fitting.single));
    }
  });

  test('a reported flag can no longer be dismissed', () {
    for (final c in flagCases) {
      expect(c.dismissals.isEmpty, c.forMeera, reason: c.id);
    }
  });

  test('neither "always dismiss" nor "always follow up" is right', () {
    final decisions = flagCases.map((c) => c.fittingDecision).toSet();
    expect(decisions, Decision.values.toSet());
  });

  test('a fitting follow-up says what it changed', () {
    for (final c in flagCases) {
      for (final a in c.followUps) {
        expect(a.outcome != null, a.fits, reason: a.label);
      }
    }
  });

  test('every question has one fitting answer', () {
    for (final q in [doorQuestion, planQuestion, ruleQuestion]) {
      expect(q.answers.where((a) => a.fits), hasLength(1), reason: q.text);
    }
  });

  test('the homes do not all need the same record', () {
    expect(homeVisits.map((v) => v.delivered).toSet(), {true, false});
  });

  test("a clue's own record is one the player makes", () {
    final own = [
      for (final c in flagCases)
        for (final clue in c.clues) ?clue.ownRecord,
    ];
    expect(own, ['hills_home']);
    expect(homeVisits.map((v) => v.id), containsAll(own));
  });

  test('the fitting answer is not always in the same place', () {
    final places = {
      for (final c in flagCases)
        c.answersFor(c.fittingDecision).indexWhere((a) => a.fits),
    };
    expect(places.length, greaterThan(1));
  });

  test('ids are unique, and clues can be told apart in their scene', () {
    expect(flagCases.map((c) => c.id).toSet(), hasLength(flagCases.length));
    for (final c in flagCases) {
      final xs = c.clues.map((clue) => clue.x).toList()..sort();
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i] - xs[i - 1], greaterThanOrEqualTo(50), reason: c.id);
      }
    }
  });

  test('the words never accuse anyone', () {
    final accusing = RegExp(
      r'fraud|cheat|fake|steal|stole|theft|thief|liar|lying|lied|guilty|'
      r'suspicious|dishonest',
      caseSensitive: false,
    );
    for (final text in _allText()) {
      expect(text, isNot(matches(accusing)));
    }
  });

  test('the daytime visits are inside the hours rule, 9:00 to 17:00', () {
    final market = flagCases.firstWhere((c) => c.id == 'market');
    final times = [
      for (final clue in market.clues)
        for (final line in clue.lines)
          for (final m in RegExp(r'(\d+):\d\d').allMatches(line.text))
            int.parse(m[1]!),
    ];
    expect(times, isNotEmpty);
    expect(times, everyElement(inInclusiveRange(9, 16)));
  });

  test('text stays in letters the bundled fonts have', () {
    for (final text in _allText()) {
      expect(text.runes.every((r) => r >= 32 && r < 127), isTrue, reason: text);
    }
  });
}
