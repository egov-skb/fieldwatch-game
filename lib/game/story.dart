import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/flags.dart';
import '../logic/phone.dart';
import '../logic/roles.dart';
import '../logic/session.dart';
import '../logic/visits.dart';
import '../ui/tick_portrait.dart';
import 'phone_images.dart';
import 'stage.dart';

/// What the interface shows over the stage.
sealed class View {
  const View();
}

class TitleView extends View {
  const TitleView();
}

/// Picking one person to play, or the full story.
class CharacterView extends View {
  const CharacterView();

  /// The option after the five people.
  static final int fullStory = Role.values.length;
}

/// Who the player is next.
class RoleView extends View {
  const RoleView(this.role);

  final Role role;
}

class TalkView extends View {
  const TalkView(this.line, {this.good, this.visit, this.mood = TickMood.talk});

  final Line line;

  /// For Tick's answers: whether the choice fitted. Null for other lines.
  final bool? good;

  /// The home whose record is shown under the words.
  final HomeVisit? visit;

  /// How Tick looks, when Tick is the speaker.
  final TickMood mood;
}

/// The field worker's phone, over the scene.
class PhoneView extends View {
  const PhoneView(
    this.title,
    this.step, {
    this.pressed,
    this.isLast = false,
    this.skip,
    this.closing = false,
  });

  final String title;
  final PhoneStep step;

  /// The tap area being pressed, for a moment.
  final int? pressed;

  /// The way past the steps without a decision, where there is one.
  final PhoneSkip? skip;

  /// Whether the phone goes away after this screen.
  final bool isLast;

  String get hint => isLast && !step.isEnd ? 'Recorded.' : step.hint;

  /// Whether the phone is on its way down.
  final bool closing;
}

class ExploreView extends View {
  const ExploreView({
    required this.goal,
    required this.done,
    required this.total,
    this.canDecide = false,
  });

  /// Whether there is a place left to walk to.
  bool get canSkipWalk => done < total;

  final String goal;
  final int done;
  final int total;
  final bool canDecide;
}

class ChoiceView extends View {
  const ChoiceView(this.question, this.options, {this.back});

  final String question;
  final List<String> options;

  /// The label of the way back, when there is one.
  final String? back;
}

/// Aisha's, Meera's or Samuel's dashboard, over the scene.
class DashboardView extends View {
  const DashboardView(
    this.title,
    this.step, {
    this.points,
    this.skip,
    this.pressed,
    this.closing = false,
  });

  final String title;
  final PhoneStep step;

  /// What the flag earned, once it is settled.
  final String? points;

  /// The way past the steps that only save, where there is one.
  final PhoneSkip? skip;

  /// The tap area being pressed, for a moment.
  final int? pressed;

  /// Whether the dashboard is on its way down.
  final bool closing;
}

/// Nothing over the stage, while something else is on its way.
class EmptyView extends View {
  const EmptyView();
}

/// What Meera found out about a reported flag, which stays as it is.
class FindingView extends View {
  const FindingView(this.flag);

  final FlagCase flag;
}

/// The score. After a single part it asks where to go next.
class EndingView extends View {
  const EndingView();

  static const another = 0;
  static const title = 1;
}

/// The player left the game for the characters.
class _Left implements Exception {
  const _Left();
}

/// The game from title to score, written as it is played: say this, walk
/// there, choose one. Each `await` waits for the player.
class Story extends ChangeNotifier {
  Story(this.stage, this.phone, this.dashboard);

  final Stage stage;
  final PhoneFlow phone;
  final PhoneFlow dashboard;

  View _view = const TitleView();
  View get view => _view;

  /// The option the keyboard is on, where the view has options.
  int _cursor = 0;
  int get cursor => _cursor;

  /// Black over the stage while a scene changes.
  bool _dark = false;
  bool get dark => _dark;

  GameSession _session = GameSession();
  GameSession get session => _session;

  bool _disposed = false;
  Completer<int>? _waiting;

  /// How long the score stays, whatever is pressed: a quick second press of
  /// the last words' key must not skip it.
  static const _endingStays = Duration(milliseconds: 900);
  final Stopwatch _shownFor = Stopwatch()..start();

  void _set(View view, {int cursor = 0}) {
    _view = view;
    _shownFor.reset();
    _cursor = cursor;
    if (!_disposed) notifyListeners();
  }

  /// Waits for [answer].
  Future<int> _wait() => _orLeft((_waiting = Completer<int>()).future);

  // ── Leaving for the characters ────────────────────────────────────────

  /// Fails when the player leaves the game, which ends the script wherever
  /// it is waiting.
  Completer<Never> _left = _newLeft();
  static Completer<Never> _newLeft() => Completer<Never>()..future.ignore();

  /// [something], unless the player leaves first. Every wait of the script
  /// goes through here.
  Future<T> _orLeft<T>(Future<T> something) =>
      Future.any([something, _left.future]);

  Future<void> _pause(Duration time) => _orLeft(Future<void>.delayed(time));

  /// Whether the player is asked if they really want to leave.
  bool _asking = false;
  bool get asking => _asking;

  /// Whether there is a game to leave. The score of a single part has its own
  /// way to the characters.
  bool get canLeave => switch (_view) {
    TitleView() || CharacterView() => false,
    EndingView() => _session.part == null,
    _ => true,
  };

  /// Asks first, or leaves at once when the game is over anyway.
  void askToLeave() {
    if (!canLeave || _asking) return;
    if (_view is EndingView) return leave();
    stage.sound(Sound.tap);
    _asking = true;
    notifyListeners();
  }

  void stay() {
    _asking = false;
    notifyListeners();
  }

  void leave() {
    if (!canLeave || _left.isCompleted) return;
    stage.sound(Sound.tap);
    _asking = false;
    _left.completeError(const _Left());
    notifyListeners();
  }

  /// The player's answer to what is on screen: an option's index, -1 for
  /// back, or 0 to go on. Ignored while a scene changes.
  void answer(int index) {
    final waiting = _waiting;
    if (waiting == null || waiting.isCompleted || _dark || _asking) return;
    if (_view is EndingView && _shownFor.elapsed < _endingStays) return;
    stage.sound(Sound.tap);
    _waiting = null;
    waiting.complete(index);
  }

  void moveCursor(int by) {
    final count = optionCount;
    if (count == 0) return;
    var next = _cursor;
    // Past the options that cannot be chosen.
    for (var i = 0; i < count; i++) {
      next = (next + by) % count;
      if (isOptionOpen(next)) break;
    }
    _cursor = next;
    notifyListeners();
  }

  /// Up and down where the people stand side by side: between them and the
  /// full story below.
  void moveRow({required bool down}) {
    final full = CharacterView.fullStory;
    if (down == (_cursor == full)) return;
    _cursor = down ? full : 0;
    notifyListeners();
  }

  int get optionCount => switch (_view) {
    ChoiceView(:final options) => options.length,
    CharacterView() => Role.values.length + 1,
    EndingView() => _session.part == null ? 0 : 2,
    DashboardView(:final step) => step.taps.length,
    PhoneView(:final step, :final isLast) => isLast ? 0 : step.taps.length,
    _ => 0,
  };

  bool isOptionOpen(int index) => index >= 0 && index < optionCount;

  void chooseOption(int index) {
    if (isOptionOpen(index)) answer(index);
  }

  void goBack() {
    if (_view case ChoiceView(back: _?) || CharacterView()) answer(-1);
  }

  Completer<int>? _skipping;
  static const _skipped = -2;

  /// The mouse is over an option, or has left it when [over] is false. The
  /// full story is marked again then, as it is at the start.
  void point(int index, {bool over = true}) {
    if (_view is! CharacterView || (!over && _cursor != index)) return;
    final next = over ? index : CharacterView.fullStory;
    if (_cursor == next) return;
    _cursor = next;
    notifyListeners();
  }

  /// Passes over what is on screen, where that is offered: a walk, steps with
  /// no decision on the phone or the dashboard, or a person's whole part.
  void skip() {
    switch (_view) {
      case ExploreView(canSkipWalk: true):
        if (!_dark) stage.skipWalk();
      case RoleView(:final role) when _session.canSkip(role):
        answer(_skipped);
      case PhoneView() || DashboardView():
        final skipping = _skipping;
        if (skipping == null || skipping.isCompleted) return;
        stage.sound(Sound.tap);
        skipping.complete(_skipped);
      default:
        break;
    }
  }

  /// The tap on [step], 0 once its time is over, or [_skipped].
  Future<int> _tapOn(PhoneStep step, PhoneSkip? skip) async {
    final skipping = skip == null ? null : _skipping = Completer<int>();
    final tapped = Future.any([
      if (step.autoMs case final ms?)
        Future.delayed(Duration(milliseconds: ms), () => 0)
      else
        _wait(),
      ?skipping?.future,
    ]);
    final pick = await _orLeft(tapped);
    _skipping = null;
    _waiting = null;
    return pick;
  }

  void decide() {
    if (_view case ExploreView(canDecide: true)) {
      stage.sound(Sound.tap);
      stage.leave();
    }
  }

  // ── The script's verbs ────────────────────────────────────────────────

  Future<void> _change(void Function() scene) async {
    _dark = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (_disposed) return;
    scene();
    // Two frames, so the new sprites are in place before the light.
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (_disposed) return;
    _dark = false;
    notifyListeners();
  }

  static const _sheetOf = {
    'Tick': 'tick',
    'Field worker': 'worker',
    'Villager': 'caregiver',
    'Aisha': 'aisha',
    'Ravi': 'ravi',
    'Meera': 'meera',
    'Samuel': 'samuel',
  };

  /// Every speaker's sheet.
  static Iterable<String> get sheets => _sheetOf.values;

  /// The sheet of who is speaking, for their portrait.
  static String sheetOf(String speaker) => _sheetOf[speaker] ?? 'tick';

  /// [mood] is Tick's, for the lines Tick says.
  Future<void> _say(List<Line> lines, {TickMood mood = TickMood.talk}) async {
    for (final line in lines) {
      stage.talk(_sheetOf[line.speaker]);
      if (line.speaker == 'Tick') stage.play('tick', mood.name);
      _set(TalkView(line, mood: mood));
      await _wait();
    }
    stage.talk(null);
  }

  Future<void> _feedback(String words, bool fits) async {
    final mood = fits ? TickMood.happy : TickMood.think;
    stage
      ..talk('tick')
      ..play('tick', mood.name)
      ..sound(fits ? Sound.good : Sound.think);
    _set(TalkView(Line('Tick', words), good: fits, mood: mood));
    await _wait();
    stage.talk(null);
  }

  Future<int> _choose(String question, List<String> options, {String? back}) {
    _set(ChoiceView(question, options, back: back));
    return _wait();
  }

  /// Shows the phone from a chapter's first step, or [from], to its end, and
  /// keeps the records it makes.
  Future<void> _phone(String chapter, {String? from}) async {
    final title = phone.chapters[chapter]!.title;
    var id = from ?? phone.chapters[chapter]!.start;
    var recorded = false;
    while (!_disposed) {
      final step = phone.steps[id]!;
      // The picture first, so that a step never flickers.
      await _orLeft(PhoneImages.ready(step.image));
      if (_disposed) return;
      phone.imagesFrom(id).forEach(PhoneImages.ready);
      // The screens after a visit is recorded only lead back to the menu.
      final isLast = step.isEnd || recorded;
      final skip = isLast ? null : phone.skipFrom(id);
      _set(PhoneView(title, step, isLast: isLast, skip: skip));
      if (isLast) {
        await Future.any([
          _wait(),
          Future<void>.delayed(const Duration(milliseconds: 1600)),
        ]);
        _waiting = null;
        _set(PhoneView(title, step, isLast: true, closing: true));
        await _pause(phoneSlide);
        return;
      }
      final pick = await _tapOn(step, skip);
      if (_disposed) return;
      if (pick == _skipped) {
        skip!.records.forEach(_session.addRecord);
        recorded = skip.records.any((r) => r.isVisit);
        stage.sound(Sound.clue);
        id = skip.to;
        continue;
      }
      if (step.autoMs == null) {
        _set(PhoneView(title, step, pressed: pick, skip: skip));
        await _pause(const Duration(milliseconds: 90));
      }
      final tap = step.taps[pick];
      if (tap.record case final record?) {
        _session.addRecord(record);
        recorded = record.isVisit;
        stage.sound(record.synced == false ? Sound.think : Sound.clue);
      }
      id = tap.to;
    }
  }

  /// Shows a chapter of the dashboard. The area of the last tap.
  Future<String> _dash(
    String chapter, {
    String? title,
    String? points,
    bool stay = false,
  }) async {
    final PhoneChapter(title: name, :start) = dashboard.chapters[chapter]!;
    var id = start;
    while (true) {
      final step = dashboard.steps[id]!;
      await _orLeft(PhoneImages.ready(step.image));
      if (_disposed) return '';
      dashboard.imagesFrom(id).forEach(PhoneImages.ready);
      final skip = dashboard.skipFrom(id);
      DashboardView view({int? pressed, bool closing = false}) => DashboardView(
        title ?? name,
        step,
        points: points,
        skip: skip,
        pressed: pressed,
        closing: closing,
      );
      _set(view());
      final pick = await _tapOn(step, skip);
      if (_disposed) return '';
      if (pick == _skipped) {
        stage.sound(Sound.clue);
        id = skip!.to;
        continue;
      }
      if (step.autoMs == null) {
        _set(view(pressed: pick), cursor: pick);
        await _pause(const Duration(milliseconds: 90));
        if (_disposed) return '';
      }
      final tap = step.taps[pick];
      id = tap.to;
      if (dashboard.steps.containsKey(id)) {
        if (step.autoMs == null) stage.sound(Sound.clue);
        continue;
      }
      if (!stay) {
        _set(view(closing: true));
        await _pause(phoneSlide);
      }
      return tap.area;
    }
  }

  static const phoneSlide = Duration(milliseconds: 260);

  // ── The story ─────────────────────────────────────────────────────────

  /// Runs until the widget goes away: every ending leads back to the title.
  Future<void> run() async {
    var fromTitle = true;
    while (!_disposed) {
      if (fromTitle) await _title();
      final pick = await _pickCharacter();
      fromTitle = true;
      if (pick < 0) continue;
      final part = pick == CharacterView.fullStory ? null : Role.values[pick];
      _session = GameSession.startingAt(part, phone);
      try {
        if (part == null) await _welcome();
        for (final role in Role.values) {
          if (_session.plays(role)) await _play(role);
          if (_disposed) return;
        }
        _set(const EndingView());
        final next = await _wait();
        fromTitle = part == null || next == EndingView.title;
      } on _Left {
        stage.leave(); // someone may have been walking
        _waiting = _skipping = null;
        _left = _newLeft();
        fromTitle = false;
      }
    }
  }

  Future<void> _play(Role role) => switch (role) {
    Role.villager => _villager(),
    Role.worker => _morningRound(),
    Role.aisha => _desk(),
    Role.meera => _district(),
    Role.samuel => _campaign(),
  };

  void _titleScene() => stage
    ..show('village_day')
    ..add('worker', 128, clip: 'act')
    ..add('tick', 190, clip: 'act')
    ..add('flag', 250, clip: 'medium');

  Future<void> _title() async {
    _set(const TitleView());
    await _change(_titleScene);
    await _wait();
  }

  /// The person's index, [CharacterView.fullStory], or -1 for the title.
  Future<int> _pickCharacter() async {
    await _change(() {
      _titleScene();
      _set(const CharacterView(), cursor: CharacterView.fullStory);
    });
    return _wait();
  }

  Future<void> _welcome() async {
    await _say(const [
      Line(
        'Tick',
        'Hi, I am Tick! Today you play five people, from a home in the '
            'village to the campaign office.',
      ),
    ], mood: TickMood.wave);
  }

  /// Shows [role]'s card over [scene]. False when the player passes over them.
  Future<bool> _become(Role role, void Function() scene) async {
    await _change(() {
      scene();
      _set(RoleView(role));
    });
    if (await _wait() != _skipped) return true;
    _session.skip(role, phone);
    return false;
  }

  Future<void> _villager() async {
    final plays = await _become(Role.villager, () {
      stage
        ..show('village_day')
        ..addPlayer('caregiver', 170)
        ..setHotspots([Hotspot(id: 0, x: 73, label: 'Go home')]);
    });
    if (!plays) return;
    _set(const ExploreView(goal: 'Villager: go home', done: 0, total: 1));
    while (await _orLeft(stage.explore()) == null) {
      if (_disposed) return;
    }
    stage.sound(Sound.clue);
    _set(const TalkView(Line('Villager', 'Knock, knock... Who is there?')));
    await _change(() {
      stage
        ..show('doorstep')
        ..add('tick', 40)
        ..add('worker', 142)
        ..add('caregiver', 200, faceLeft: true);
    });
    await _say(const [
      Line(
        'Field worker',
        'Good morning! I am from the health campaign. How many young children '
            'live here?',
      ),
    ]);
    final answer = _session.doorAnswer = await _ask(doorQuestion);
    await _feedback(answer.feedback, answer.fits);
  }

  Future<Answer> _ask(Question question) async {
    final pick = await _choose(question.text, [
      for (final a in question.answers) a.label,
    ]);
    return question.answers[pick];
  }

  Future<void> _morningRound() async {
    final plays = await _become(Role.worker, () {
      stage
        ..show('village_day')
        ..add('worker', 24);
    });
    if (!plays) return;
    var x = 24.0;
    // One home at a time: the phone's clock moves on with each.
    for (final visit in _session.visits) {
      if (visit.inHills) x = 24;
      await _walkTo(visit, x);
      if (_disposed) return;
      x = visit.x;
      await _visit(visit);
      if (_disposed) return;
      if (visit.inHills) await _phone('sync_fail');
      if (_disposed) return;
    }
    await _eveningSync();
  }

  /// The day's only sync: back in town, where there is a network.
  Future<void> _eveningSync() async {
    await _change(() {
      stage
        ..show('supply_store')
        ..add('tick', 76)
        ..add('worker', 133);
      _set(
        const TalkView(
          Line(
            'Field worker',
            'Nine more homes, and back at the station. Here is the first '
                'network all day. Now I can send everything.',
          ),
        ),
      );
    });
    await _wait();
    await _phone('sync_ok');
    if (_disposed) return;
    await _say(const [
      Line(
        'Tick',
        'All sent! Each record keeps the time of its visit, so an evening '
            'sync is not late, and not "too fast".',
      ),
    ], mood: TickMood.happy);
  }

  static String _sceneOf(HomeVisit visit) =>
      visit.inHills ? 'hills_no_signal' : 'village_day';

  /// The player walks to the home from [x] and knocks.
  Future<void> _walkTo(HomeVisit visit, double x) async {
    final homes = [
      for (final v in _session.visits)
        if (v.inHills == visit.inHills) v,
    ];
    final done = {
      for (final (i, v) in homes.indexed)
        if (_session.isVisited(v)) i,
    };
    await _change(() {
      stage
        ..show(_sceneOf(visit))
        ..addPlayer('worker', x)
        ..setHotspots([
          for (final (i, v) in homes.indexed)
            if (v == visit || done.contains(i))
              Hotspot(
                id: i,
                x: v.x,
                label: done.contains(i) ? 'Already visited' : 'Knock',
              ),
        ], used: done);
    });
    while (!_disposed) {
      _set(
        ExploreView(
          goal: visit.inHills
              ? 'Field worker: visit the home in the hills'
              : 'Field worker: visit the next home',
          done: _session.visits.where(_session.isVisited).length,
          total: _session.visits.length,
        ),
      );
      final spot = await _orLeft(stage.explore());
      if (spot == null) continue;
      if (homes[spot.id] == visit) return;
      await _say(const [
        Line('Field worker', 'I have been to this home already.'),
      ]);
    }
  }

  Future<void> _visit(HomeVisit visit) async {
    phone
        .imagesFrom(visit.phoneFrom ?? phone.chapters[visit.id]!.start)
        .forEach(PhoneImages.ready);
    stage.sound(Sound.clue);
    _set(const TalkView(Line('Field worker', 'Knock, knock...')));
    await _change(() {
      if (visit.inHills) {
        stage
          ..show(_sceneOf(visit))
          ..add('tick', 40)
          ..add('caregiver', visit.x)
          ..add('worker', visit.x + 45, faceLeft: true);
      } else {
        stage
          ..show('doorstep')
          ..add('worker', 142);
        if (visit.someoneHome) stage.add('caregiver', 200, faceLeft: true);
        stage.add('tick', 40);
      }
    });
    await _say(visit.lines);
    await _phone(visit.id, from: visit.phoneFrom);
    if (_disposed) return;
    final right = _session.isRecordRight(visit);
    await _feedback(right ? visit.whenFits : visit.whenNot, right);
  }

  Future<void> _desk() async {
    final plays = await _become(Role.aisha, () {
      stage
        ..show('supervisor_office')
        ..add('tick', 76)
        ..add('aisha', 133);
    });
    if (!plays) return;
    await _say(const [
      Line(
        'Tick',
        'The phones synced in the evening. Only then could FieldWatch check '
            'the records, and it raised three flags.',
      ),
    ]);
    while (!_session.deskDone) {
      await _change(() {
        stage.show('dashboard_screen');
        _set(const EmptyView());
      });
      final id = await _dash(_session.listChapter, stay: true);
      if (_disposed) return;
      final flag = _session.deskCases.firstWhere((c) => c.id == id);
      await _dash('open_$id', title: flag.title);
      if (_disposed) return;
      await _investigate(flag, 'aisha');
    }
  }

  /// One flag waited too long, so it was reported. It is read-only now: Meera
  /// finds out why and acts on the cause.
  Future<void> _district() async {
    final plays = await _become(Role.meera, () {
      stage
        ..show('supervisor_office')
        ..add('aisha', 90)
        ..add('meera', 145, faceLeft: true);
    });
    if (!plays) return;
    for (final flag in _session.districtCases) {
      await _change(() {
        stage.show('dashboard_screen');
        _set(const EmptyView());
      });
      await _dash('reported', points: 'Read only');
      if (_disposed) return;
      await _investigate(flag, 'meera');
    }
  }

  Future<void> _campaign() async {
    final plays = await _become(Role.samuel, () {
      stage
        ..show('control_room')
        ..add('meera', 235, faceLeft: true)
        ..add('tick', 286)
        ..addPlayer('samuel', 60)
        ..setHotspots([Hotspot(id: 0, x: 160, label: 'Look at the week')]);
    });
    if (!plays) return;
    _set(
      const ExploreView(goal: 'Samuel: look at the week', done: 0, total: 1),
    );
    while (await _orLeft(stage.explore()) == null) {
      if (_disposed) return;
    }
    stage
      ..sound(Sound.clue)
      ..setHotspots([Hotspot(id: 0, x: 160, label: '')], used: {0});
    await _dash(_session.weekChapter, points: 'Whole campaign');
    if (_disposed) return;
    await _say(weekLines);
    final answer = _session.planAnswer = await _ask(planQuestion);
    await _feedback(answer.feedback, answer.fits);
    await _say(ruleLines);
    await _dash('learned', points: 'Next campaign');
    if (_disposed) return;
    final rule = _session.ruleAnswer = await _ask(ruleQuestion);
    if (_session.ruleChapter case final chapter?) {
      await _dash(chapter, points: 'Next campaign');
    }
    if (_disposed) return;
    await _feedback(rule.feedback, rule.fits);
    stage
      ..sound(Sound.end)
      ..play('samuel', 'act')
      ..play('meera', 'act')
      ..play('tick', TickMood.happy.name);
  }

  /// [player] is the sheet of whoever checks the flag.
  Future<void> _investigate(FlagCase flag, String player) async {
    if (!flag.forMeera) _session.openReview(flag);
    await _change(() {
      _set(TalkView(Line('Tick', flag.intro), mood: TickMood.wow));
      stage.show(flag.scene);
      switch (flag.id) {
        case 'market':
          stage
            ..add('flag', 292, clip: 'high')
            ..add('worker', 100, clip: 'act')
            ..addPlayer(player, 30);
        case 'stock':
          stage
            ..add('flag', 292, clip: 'low')
            ..add('ravi', 232, faceLeft: true)
            ..addPlayer(player, 120);
        case 'night':
          stage
            ..add('flag', 84, clip: 'high')
            ..add('worker', 178)
            ..add('caregiver', 378, faceLeft: true)
            ..addPlayer(player, 30);
        case 'hills':
          stage
            ..add('flag', 84, clip: 'medium')
            ..add('ravi', 150)
            ..add('worker', 456, faceLeft: true)
            ..addPlayer(player, 30);
      }
    });
    await _wait();
    stage.talk(null);

    final (decision, answer) = await _look(flag);
    if (_disposed) return;
    flag.forMeera
        ? _session.resolve(flag, answer)
        : _session.settle(flag, decision, answer);
    await _feedback(answer.feedback, answer.fits);
    if (!_session.allCluesSeen(flag)) {
      await _say(const [
        Line(
          'Tick',
          'You decided before seeing every clue. A little more looking makes '
              'a decision safer.',
        ),
      ], mood: TickMood.think);
    }
    if (flag.forMeera) {
      _set(FindingView(flag));
      await _wait();
      return;
    }
    stage
      ..play('flag', 'closed')
      ..sound(Sound.good);
    await _dash(
      _session.settledChapter(flag),
      title: flag.title,
      points:
          '+${_session.pointsFor(flag)} of ${GameSession.maxPointsFor(flag)} '
          'points',
    );
  }

  /// The player walks, looks and asks until they settle on an answer.
  Future<(Decision, Answer)> _look(FlagCase flag) async {
    while (true) {
      final seen = {
        for (var i = 0; i < flag.clues.length; i++)
          if (_session.hasSeen(flag, i)) i,
      };
      stage.setHotspots([
        for (final (i, clue) in flag.clues.indexed)
          Hotspot(id: i, x: clue.x, label: clue.label),
      ], used: seen);
      _set(
        ExploreView(
          goal: seen.length == flag.clues.length
              ? 'All clues seen: now decide'
              : 'Look at the clues',
          done: seen.length,
          total: flag.clues.length,
          canDecide: true,
        ),
      );
      final spot = await _orLeft(stage.explore());
      if (_disposed) return (Decision.followUp, flag.followUps.first);
      if (spot != null) {
        if (!seen.contains(spot.id)) stage.sound(Sound.clue);
        _session.see(flag, spot.id);
        await _tell(flag.clues[spot.id]);
        continue;
      }

      if (flag.forMeera) {
        final pick = await _choose(districtQuestion, [
          for (final a in flag.followUps) a.label,
        ], back: 'Keep looking');
        if (pick < 0) continue;
        return (Decision.followUp, flag.followUps[pick]);
      }
      final side = await _choose('What do you do with this flag?', const [
        'Follow up',
        'Dismiss with a reason',
      ], back: 'Keep looking');
      if (side < 0) continue;
      final decision = side == 0 ? Decision.followUp : Decision.dismiss;
      final answers = flag.answersFor(decision);
      final pick = await _choose(
        decision == Decision.followUp
            ? 'What is the follow-up?'
            : 'What is the reason?',
        [for (final a in answers) a.label],
        back: 'Keep looking',
      );
      if (pick >= 0) return (decision, answers[pick]);
    }
  }

  /// Says a clue's lines, with the field worker's record where it has one.
  Future<void> _tell(Clue clue) async {
    final own = _session.visits.where((v) => v.id == clue.ownRecord);
    if (own.isEmpty || !_session.isVisited(own.first)) return _say(clue.lines);
    await _say(clue.lines.sublist(0, clue.lines.length - 1));
    stage.talk(_sheetOf[clue.lines.last.speaker]);
    _set(TalkView(clue.lines.last, visit: own.first));
    await _wait();
    stage.talk(null);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
