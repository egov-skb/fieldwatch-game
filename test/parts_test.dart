import 'dart:io';

import 'package:fieldwatch_game/logic/flags.dart';
import 'package:fieldwatch_game/logic/phone.dart';
import 'package:fieldwatch_game/logic/roles.dart';
import 'package:fieldwatch_game/logic/session.dart';
import 'package:flutter_test/flutter_test.dart';

Answer _fitting(List<Answer> answers) => answers.firstWhere((a) => a.fits);

void main() {
  final phone = PhoneFlow.parse(
    File('${PhoneFlow.phoneFolder}/flow.json').readAsStringSync(),
  );
  GameSession start(Role? part) => GameSession.startingAt(part, phone);

  /// Does everything the player does in the session's parts, and does it well.
  void playWell(GameSession s) {
    if (s.plays(Role.villager)) s.doorAnswer = _fitting(doorQuestion.answers);
    if (s.plays(Role.worker)) {
      for (final v in s.visits) {
        s.addRecord(phone.visitRecord(v.household, v.rightStatus));
      }
    }
    for (final c in s.playedCases) {
      if (!c.forMeera) s.openReview(c);
      for (var i = 0; i < c.clues.length; i++) {
        s.see(c, i);
      }
      if (c.forMeera) {
        s.resolve(c, _fitting(c.followUps));
        continue;
      }
      s.settle(c, c.fittingDecision, _fitting(c.answersFor(c.fittingDecision)));
    }
    if (s.plays(Role.samuel)) {
      s.planAnswer = _fitting(planQuestion.answers);
      s.ruleAnswer = _fitting(ruleQuestion.answers);
    }
  }

  group('starting state', () {
    // (homes recorded, Aisha's flags settled, Meera's flag settled)
    const ready = {
      null: (false, false, false),
      Role.villager: (false, false, false),
      Role.worker: (false, false, false),
      Role.aisha: (true, false, false),
      Role.meera: (true, true, false),
      Role.samuel: (true, true, true),
    };
    for (final MapEntry(key: part, value: (records, desk, district))
        in ready.entries) {
      test(part?.name ?? 'full story', () {
        final s = start(part);
        expect(s.records, records ? hasLength(s.visits.length) : isEmpty);
        expect(s.roundDone, records);
        for (final v in s.visits) {
          expect(s.isRecordRight(v), records);
        }
        for (final (cases, done) in [
          (s.deskCases, desk),
          (s.districtCases, district),
        ]) {
          for (final c in cases) {
            expect(
              s.statusOf(c),
              c.forMeera
                  ? FlagStatus.reported
                  : done
                  ? isIn([FlagStatus.closed, FlagStatus.dismissed])
                  : FlagStatus.fresh,
              reason: c.id,
            );
            expect(s.rulingOf(c)?.answer.fits, done ? isTrue : isNull);
          }
        }
        expect(s.doorAnswer, isNull);
        expect(s.planAnswer, isNull);
        expect(s.ruleAnswer, isNull);
      });
    }

    test('the ready-made hills record was saved offline', () {
      final s = start(Role.aisha);
      final hills = s.visits.firstWhere((v) => v.inHills);
      expect(s.recordOf(hills)!.savedOffline, isTrue);
      expect(s.recordOf(hills)!.gpsAccuracy, isNotNull);
    });
  });

  group('score', () {
    const most = {
      null: 25,
      Role.villager: 1,
      Role.worker: 3,
      Role.aisha: 15,
      Role.meera: 4,
      Role.samuel: 2,
    };
    for (final MapEntry(key: part, value: max) in most.entries) {
      test('${part?.name ?? 'full story'} counts only what was played', () {
        final s = start(part);
        expect(s.score, 0, reason: 'ready-made state earns nothing');
        expect(s.cluePoints, 0);
        expect(s.maxScore, max);
        playWell(s);
        expect(s.score, max);
        expect(s.cluePoints, s.maxCluePoints);
      });
    }

    test('the five parts add up to the full story', () {
      expect(
        Role.values.fold(0, (sum, r) => sum + start(r).maxScore),
        start(null).maxScore,
      );
    });
  });

  group('skipping a person in the full story', () {
    for (final role in Role.values) {
      test('${role.name} leaves the others as they were', () {
        final s = start(null)..skip(role, phone);
        expect(s.skipped, [role]);
        expect(s.plays(role), isFalse);
        expect(s.maxScore, 25 - start(role).maxScore);
        expect(s.score, 0, reason: 'filled-in work earns nothing');
        playWell(s);
        expect(s.score, s.maxScore);
        expect(s.roundDone, isTrue);
        expect(s.deskDone, isTrue);
        expect(() => s.skip(role, phone), throwsStateError);
      });
    }

    test('someone is always left to play', () {
      final s = start(null);
      for (final role in Role.values.take(Role.values.length - 1)) {
        s.skip(role, phone);
      }
      expect(s.canSkip(Role.values.last), isFalse);
      expect(s.maxScore, greaterThan(0));
    });

    test('a part played alone has nobody to skip', () {
      for (final role in Role.values) {
        expect(Role.values.any(start(role).canSkip), isFalse);
      }
    });
  });
}
