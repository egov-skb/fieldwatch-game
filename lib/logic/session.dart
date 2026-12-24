/// One playthrough: what was recorded, seen and decided, and its score.
library;

import 'flags.dart';
import 'phone.dart';
import 'roles.dart';
import 'visits.dart';

/// How a flag was answered.
class Ruling {
  const Ruling(this.decision, this.answer);

  final Decision decision;
  final Answer answer;
}

class GameSession {
  GameSession({this.part, this.cases = flagCases, this.visits = homeVisits});

  /// A game of [part] alone, or of the full story when null. What the people
  /// before [part] would have done is done already, and done well: the
  /// records from [phone]'s own flow, and the flags settled as their clues
  /// support. None of it counts in the score.
  factory GameSession.startingAt(Role? part, PhoneFlow phone) {
    final session = GameSession(part: part);
    if (part == null) return session;
    for (final role in Role.values.take(part.index)) {
      session._fillIn(role, phone);
    }
    return session;
  }

  /// Does [role]'s work for them, and does it well.
  void _fillIn(Role role, PhoneFlow phone) {
    switch (role) {
      case Role.worker:
        for (final v in visits) {
          addRecord(phone.visitRecord(v.household, v.rightStatus));
        }
      case Role.aisha:
        deskCases.forEach(_settleFitting);
      case Role.meera:
        districtCases.forEach(_settleFitting);
      case Role.villager || Role.samuel:
        break; // nobody after them needs their answers
    }
  }

  /// The only part played, or null for the full story.
  final Role? part;

  bool plays(Role role) =>
      (part == null || part == role) && !_skipped.contains(role);

  final Set<Role> _skipped = {};

  /// The people passed over in the full story, in its order.
  List<Role> get skipped => [
    for (final role in Role.values)
      if (_skipped.contains(role)) role,
  ];

  /// Whether [role] can be passed over: only in the full story, and never
  /// everyone.
  bool canSkip(Role role) =>
      part == null &&
      plays(role) &&
      (role != Role.values.last || _skipped.length < Role.values.length - 1);

  /// Passes over [role] before their part starts. Their work is done for
  /// them, and counts neither in the score nor in the most there is to get.
  void skip(Role role, PhoneFlow phone) {
    if (!canSkip(role)) throw StateError('${role.name} cannot be skipped');
    _skipped.add(role);
    _fillIn(role, phone);
  }

  final List<FlagCase> cases;
  final List<HomeVisit> visits;

  final List<PhoneRecord> _records = [];
  final Map<String, Set<int>> _seen = {};
  final Map<String, Ruling> _rulings = {};
  final Map<String, List<FlagStatus>> _history = {};

  // ── The one-question parts ─────────────────────────────────────────────

  /// What the villager said at the door, what Samuel chose to improve, and
  /// what Samuel decided about the suggested limit.
  Answer? doorAnswer;
  Answer? planAnswer;
  Answer? ruleAnswer;

  int get doorPoints => (doorAnswer?.fits ?? false) ? 1 : 0;
  int get planPoints =>
      [planAnswer, ruleAnswer].where((a) => a?.fits ?? false).length;
  static const maxPlanPoints = 2;

  // ── The morning round ─────────────────────────────────────────────────

  /// Everything made on the phone, oldest first.
  List<PhoneRecord> get records => List.unmodifiable(_records);

  void addRecord(PhoneRecord record) => _records.add(record);

  /// What was recorded at this home: the first record that says how
  /// the visit ended.
  PhoneRecord? recordOf(HomeVisit visit) => _records
      .where((r) => r.isVisit && r.household == visit.household)
      .firstOrNull;

  bool isVisited(HomeVisit visit) => recordOf(visit) != null;

  /// Whether the record says what really happened.
  bool isRecordRight(HomeVisit visit) =>
      recordOf(visit)?.status == visit.rightStatus;

  bool get roundDone => visits.every(isVisited);

  int get recordPoints => visits.where(isRecordRight).length;

  // ── The flags ─────────────────────────────────────────────────────────

  /// Every status the flag has had, oldest first.
  List<FlagStatus> historyOf(FlagCase flag) => List.unmodifiable(
    _history[flag.id] ??
        [FlagStatus.fresh, if (flag.forMeera) FlagStatus.reported],
  );

  FlagStatus statusOf(FlagCase flag) => historyOf(flag).last;

  /// The flags on Aisha's dashboard; the others were reported to Meera.
  late final List<FlagCase> deskCases = [
    for (final c in cases)
      if (!c.forMeera) c,
  ];
  late final List<FlagCase> districtCases = [
    for (final c in cases)
      if (c.forMeera) c,
  ];

  bool get deskDone => deskCases.every((c) => statusOf(c).isDone);

  int get settledCount => deskCases.where((c) => statusOf(c).isDone).length;

  /// The dashboard's list as it is now: `list_` and a letter for each flag,
  /// o for open, c for closed or d for dismissed.
  String get listChapter =>
      'list_${deskCases.map((c) => switch (statusOf(c)) {
        FlagStatus.closed => 'c',
        FlagStatus.dismissed => 'd',
        _ => 'o',
      }).join()}';

  /// Samuel's campaign review, with the flags as Aisha settled them.
  String get weekChapter => listChapter.replaceFirst('list_', 'week_');

  /// The dashboard saving Samuel's answer about the rule. Null for a limit
  /// FieldWatch does not offer, as it would hide flags that were confirmed.
  String? get ruleChapter =>
      switch (ruleQuestion.answers.indexOf(ruleAnswer!)) {
        1 => 'learned_accept',
        2 => 'learned_reject',
        _ => null,
      };

  /// The dashboard saving the player's answer to [flag]: d or f for the
  /// decision, the answer's place, and for a follow-up whether every clue was
  /// seen (s) or some were missed (m).
  String settledChapter(FlagCase flag) {
    final Ruling(:decision, :answer) = _rulings[flag.id]!;
    final i = flag.answersFor(decision).indexOf(answer);
    return decision == Decision.dismiss
        ? '${flag.id}_d$i'
        : '${flag.id}_f$i${allCluesSeen(flag) ? 's' : 'm'}';
  }

  void openReview(FlagCase flag) {
    if (statusOf(flag) == FlagStatus.fresh) {
      _history[flag.id] = [FlagStatus.fresh, FlagStatus.inReview];
    }
  }

  bool hasSeen(FlagCase flag, int clue) =>
      _seen[flag.id]?.contains(clue) ?? false;

  int cluesSeen(FlagCase flag) => _seen[flag.id]?.length ?? 0;

  bool allCluesSeen(FlagCase flag) => cluesSeen(flag) == flag.clues.length;

  /// Notes a clue. Clues found after the flag is settled do not count:
  /// checking comes before judging.
  void see(FlagCase flag, int clue) {
    if (_rulings.containsKey(flag.id)) return;
    RangeError.checkValidIndex(clue, flag.clues);
    (_seen[flag.id] ??= {}).add(clue);
  }

  /// Settles a flag in review: a follow-up is validated, acted on and
  /// closed; the other way out is dismissed, which always has a reason.
  void settle(FlagCase flag, Decision decision, Answer answer) {
    if (statusOf(flag) != FlagStatus.inReview) {
      throw StateError('${flag.id} is not in review');
    }
    if (!flag.answersFor(decision).contains(answer)) {
      throw ArgumentError('"${answer.label}" does not belong to $decision');
    }
    _rulings[flag.id] = Ruling(decision, answer);
    _history[flag.id]!.addAll(
      decision == Decision.followUp
          ? const [FlagStatus.validated, FlagStatus.action, FlagStatus.closed]
          : const [FlagStatus.dismissed],
    );
  }

  /// What Meera does about the cause of a reported flag. It changes nothing
  /// on the flag.
  void resolve(FlagCase flag, Answer answer) {
    if (!flag.forMeera || _rulings.containsKey(flag.id)) {
      throw StateError('${flag.id} is not waiting for Meera');
    }
    if (!flag.followUps.contains(answer)) {
      throw ArgumentError('"${answer.label}" does not belong to ${flag.id}');
    }
    _rulings[flag.id] = Ruling(Decision.followUp, answer);
  }

  void _settleFitting(FlagCase flag) {
    if (!flag.forMeera) openReview(flag);
    for (var i = 0; i < flag.clues.length; i++) {
      see(flag, i);
    }
    final decision = flag.fittingDecision;
    if (flag.forMeera) {
      return resolve(flag, flag.followUps.firstWhere((a) => a.fits));
    }
    settle(flag, decision, flag.answersFor(decision).firstWhere((a) => a.fits));
  }

  Ruling? rulingOf(FlagCase flag) => _rulings[flag.id];

  /// What there is to say about an answered flag: a dismissal's reason, or
  /// what was found, what was done and what changed.
  List<(String, String)> notesOf(FlagCase flag) {
    final Ruling(:decision, :answer) = _rulings[flag.id]!;
    if (decision == Decision.dismiss) return [('Reason', answer.label)];
    return [
      (
        'Found',
        allCluesSeen(flag) ? flag.finding : 'Not every clue was checked.',
      ),
      ('Action', answer.label),
      ('Changed', answer.outcome ?? 'The cause is still there.'),
    ];
  }

  // ── The score ─────────────────────────────────────────────────────────

  /// One point a clue, one for the decision the clues support, and one for
  /// the fitting reason or action. A lucky guess is worth less than a look.
  /// A reported flag has no decision left, only the action.
  int pointsFor(FlagCase flag) {
    final ruling = _rulings[flag.id];
    if (ruling == null) return 0;
    return cluesSeen(flag) +
        (!flag.forMeera && ruling.decision == flag.fittingDecision ? 1 : 0) +
        (ruling.answer.fits ? 1 : 0);
  }

  static int maxPointsFor(FlagCase flag) =>
      flag.clues.length + (flag.forMeera ? 1 : 2);

  /// The flags the player checks in this game.
  List<FlagCase> get playedCases => [
    if (plays(Role.aisha)) ...deskCases,
    if (plays(Role.meera)) ...districtCases,
  ];

  int get cluePoints => playedCases.fold(0, (sum, c) => sum + cluesSeen(c));
  int get maxCluePoints =>
      playedCases.fold(0, (sum, c) => sum + c.clues.length);

  /// Only the parts played count, in both.
  int get score =>
      (plays(Role.villager) ? doorPoints : 0) +
      (plays(Role.worker) ? recordPoints : 0) +
      (plays(Role.samuel) ? planPoints : 0) +
      playedCases.fold(0, (sum, c) => sum + pointsFor(c));
  int get maxScore =>
      (plays(Role.villager) ? 1 : 0) +
      (plays(Role.worker) ? visits.length : 0) +
      (plays(Role.samuel) ? maxPlanPoints : 0) +
      playedCases.fold(0, (sum, c) => sum + maxPointsFor(c));

  /// Three ranks, all kind: the point is to try again and look closer.
  Rank get rank {
    final share = score / maxScore;
    if (share >= 0.85) return Rank.careful;
    if (share >= 0.55) return Rank.goodEye;
    return Rank.starting;
  }
}

enum Rank {
  careful('Careful checker', 'You looked first and judged after.'),
  goodEye('Good eye', 'You are close. A few more clues would help.'),
  starting('Getting started', 'Next time, look at every clue first.');

  const Rank(this.title, this.note);

  final String title;
  final String note;
}
