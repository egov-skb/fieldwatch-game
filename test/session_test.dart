import 'package:fieldwatch_game/logic/flags.dart';
import 'package:fieldwatch_game/logic/phone.dart';
import 'package:fieldwatch_game/logic/roles.dart';
import 'package:fieldwatch_game/logic/session.dart';
import 'package:fieldwatch_game/logic/visits.dart';
import 'package:flutter_test/flutter_test.dart';

Answer _fitting(List<Answer> answers) => answers.firstWhere((a) => a.fits);
Answer _other(List<Answer> answers) => answers.firstWhere((a) => !a.fits);

PhoneRecord _record(HomeVisit v, {bool right = true}) => PhoneRecord(
  type: 'delivery',
  household: v.household,
  status: right ? v.rightStatus : 'not_delivered',
);

void _settleWell(GameSession s, FlagCase c, {bool look = true}) {
  if (!c.forMeera) s.openReview(c);
  if (look) {
    for (var i = 0; i < c.clues.length; i++) {
      s.see(c, i);
    }
  }
  if (c.forMeera) return s.resolve(c, _fitting(c.followUps));
  s.settle(c, c.fittingDecision, _fitting(c.answersFor(c.fittingDecision)));
}

void main() {
  final market = flagCases.firstWhere((c) => c.id == 'market');
  final stock = flagCases.firstWhere((c) => c.id == 'stock');

  group('workflow', () {
    test('a follow-up goes from Raised to Closed through every step', () {
      final s = GameSession();
      expect(s.statusOf(stock), FlagStatus.fresh);
      _settleWell(s, stock);
      expect(s.historyOf(stock), [
        FlagStatus.fresh,
        FlagStatus.inReview,
        FlagStatus.validated,
        FlagStatus.action,
        FlagStatus.closed,
      ]);
    });

    test('a follow-up keeps what was found, done and changed', () {
      final s = GameSession();
      _settleWell(s, stock);
      expect(s.notesOf(stock), [
        ('Found', stock.finding),
        ('Action', _fitting(stock.followUps).label),
        ('Changed', _fitting(stock.followUps).outcome),
      ]);
    });

    test('a follow-up that does not fit claims no change', () {
      final s = GameSession()..openReview(stock);
      s.settle(stock, Decision.followUp, _other(stock.followUps));
      final notes = s.notesOf(stock);
      expect(notes.first.$2, isNot(stock.finding));
      expect(notes.last, ('Changed', 'The cause is still there.'));
    });

    test('a dismissed flag keeps its reason', () {
      final s = GameSession();
      _settleWell(s, market);
      expect(s.statusOf(market), FlagStatus.dismissed);
      expect(
        s.rulingOf(market)!.answer.label,
        'Records entered together later',
      );
      expect(s.notesOf(market), [('Reason', 'Records entered together later')]);
    });

    test('a flag must be in review to be settled, and only once', () {
      final s = GameSession();
      final reason = market.dismissals.first;
      expect(
        () => s.settle(market, Decision.dismiss, reason),
        throwsStateError,
      );
      _settleWell(s, market);
      expect(
        () => s.settle(market, Decision.dismiss, reason),
        throwsStateError,
      );
    });

    test('a follow-up action is not a reason to dismiss', () {
      final s = GameSession()..openReview(market);
      expect(
        () => s.settle(market, Decision.dismiss, market.followUps.first),
        throwsArgumentError,
      );
    });

    test('all flags settled ends the desk work', () {
      final s = GameSession();
      for (final c in s.deskCases) {
        expect(s.deskDone, isFalse);
        _settleWell(s, c);
      }
      expect(s.deskDone, isTrue);
      expect(s.settledCount, s.deskCases.length);
    });

    test('Aisha and Meera share the flags between them', () {
      final s = GameSession();
      expect(s.deskCases, isNotEmpty);
      expect(s.districtCases, isNotEmpty);
      expect({...s.deskCases, ...s.districtCases}, flagCases.toSet());
      for (final c in s.deskCases) {
        _settleWell(s, c);
      }
      expect(s.deskDone, isTrue);
      expect(s.districtCases.map(s.rulingOf), everyElement(isNull));
    });

    test('a reported flag stays as it is, whatever Meera does', () {
      final s = GameSession();
      final flag = s.districtCases.single;
      const reported = [FlagStatus.fresh, FlagStatus.reported];
      expect(s.historyOf(flag), reported);
      expect(
        () => s.settle(flag, Decision.followUp, flag.followUps.first),
        throwsStateError,
      );
      _settleWell(s, flag);
      expect(s.historyOf(flag), reported);
      expect(s.pointsFor(flag), GameSession.maxPointsFor(flag));
      expect(s.notesOf(flag).first.$2, flag.finding);
      expect(() => s.resolve(flag, flag.followUps.first), throwsStateError);
    });
  });

  test('only a closed household is right when nobody was home', () {
    final home = homeVisits.singleWhere((v) => !v.someoneHome);
    for (final status in ['delivered', 'not_delivered', 'closed']) {
      final s = GameSession()
        ..addRecord(
          PhoneRecord(
            type: status == 'closed' ? 'closed_household' : 'delivery',
            household: home.household,
            status: status,
          ),
        );
      expect(s.isVisited(home), isTrue);
      expect(s.isRecordRight(home), status == 'closed', reason: status);
    }
  });

  group('scoring', () {
    test('a perfect round reaches the maximum', () {
      final s = GameSession()
        ..doorAnswer = _fitting(doorQuestion.answers)
        ..planAnswer = _fitting(planQuestion.answers)
        ..ruleAnswer = _fitting(ruleQuestion.answers);
      for (final v in homeVisits) {
        s.addRecord(_record(v));
      }
      for (final c in flagCases) {
        _settleWell(s, c);
      }
      expect(s.roundDone, isTrue);
      expect(s.maxScore, 25);
      expect(s.score, s.maxScore);
      expect(s.rank, Rank.careful);
    });

    test('nothing done scores nothing', () {
      expect(GameSession().score, 0);
      expect(GameSession().rank, Rank.starting);
    });

    test('looking and choosing poorly beats a lucky guess', () {
      final lucky = GameSession();
      _settleWell(lucky, market, look: false);

      final looked = GameSession()..openReview(market);
      for (var i = 0; i < market.clues.length; i++) {
        looked.see(market, i);
      }
      looked.settle(market, Decision.followUp, market.followUps.first);

      expect(lucky.pointsFor(market), 2);
      expect(looked.pointsFor(market), 3);
    });

    test('the right side with another reason earns one of the two points', () {
      final s = GameSession()..openReview(market);
      s.settle(market, Decision.dismiss, _other(market.dismissals));
      expect(s.pointsFor(market), 1);
    });

    test('guessing every flag right is not the top rank', () {
      final s = GameSession();
      for (final v in homeVisits) {
        s.addRecord(_record(v));
      }
      for (final c in flagCases) {
        _settleWell(s, c, look: false);
      }
      expect(s.rank, isNot(Rank.careful));
    });

    test('the same clue counts once, and not after settling', () {
      final s = GameSession()
        ..openReview(market)
        ..see(market, 0)
        ..see(market, 0);
      expect(s.cluesSeen(market), 1);
      s.settle(market, Decision.dismiss, _fitting(market.dismissals));
      s.see(market, 1);
      expect(s.cluesSeen(market), 1);
    });

    test('a clue that does not exist is refused', () {
      final s = GameSession()..openReview(market);
      expect(() => s.see(market, 3), throwsRangeError);
    });

    test('the villager earns one point and the manager two', () {
      final s = GameSession()..doorAnswer = _other(doorQuestion.answers);
      expect(s.score, 0);
      s.doorAnswer = _fitting(doorQuestion.answers);
      s.planAnswer = _fitting(planQuestion.answers);
      expect(s.score, 2);
      s.ruleAnswer = _fitting(ruleQuestion.answers);
      expect(s.score, 3);
    });

    test('registering a household is not yet a visit', () {
      final v = homeVisits.first;
      final s = GameSession()
        ..addRecord(PhoneRecord(type: 'household', household: v.household));
      expect(s.isVisited(v), isFalse);
      expect(s.recordPoints, 0);
    });

    test('the first record of a visit is the one that counts', () {
      final v = homeVisits.first;
      final s = GameSession()
        ..addRecord(_record(v, right: false))
        ..addRecord(_record(v));
      expect(s.recordPoints, 0);
    });
  });
}
