import 'package:flutter/material.dart';

import '../fx/scene_wipe.dart';
import '../game/stage.dart';
import '../game/story.dart';
import '../logic/flags.dart';
import '../logic/roles.dart';
import '../logic/session.dart';
import '../logic/visits.dart';
import 'hcm_logo.dart';
import 'tick_portrait.dart';
import 'widgets.dart';

/// Everything drawn over the stage, on a 640x360 canvas: two units an art
/// pixel, scaled with it.
class GameInterface extends StatelessWidget {
  const GameInterface({super.key, required this.story, required this.stage});

  final Story story;
  final Stage stage;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: story,
    builder: (context, _) => Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SceneWipe(
            dark: story.dark,
            color: Palette.ink,
            plain: stage.fx.still || !stage.fx.enabled.value,
          ),
          switch (story.view) {
            TitleView() => _Title(story),
            CharacterView() => ValueListenableBuilder(
              valueListenable: stage.fx.enabled,
              builder: (context, on, _) =>
                  _Characters(story, still: stage.fx.still || !on),
            ),
            RoleView(:final role) => _RoleCard(story, role),
            TalkView(:final line, :final good, :final visit, :final mood) =>
              _Talk(story, line, good, visit, mood),
            PhoneView() => const SizedBox(), // see PhoneOverlay
            final ExploreView view => _Explore(story, stage, view),
            final ChoiceView view => _Choice(story, view),
            // see DashboardOverlay
            DashboardView() || EmptyView() => const SizedBox(),
            FindingView(:final flag) => _Finding(story, flag),
            EndingView() => _Ending(story),
          },
          Positioned(
            right: 8,
            bottom: 8,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // The phone and the dashboard have their own.
                if (story.canLeave &&
                    story.view is! PhoneView &&
                    story.view is! DashboardView) ...[
                  PixelButton(
                    label: 'Characters',
                    hint: 'C',
                    onTap: story.askToLeave,
                  ),
                  const SizedBox(width: 10),
                ],
                _Switches(stage),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// A tap anywhere goes on.
class _TapToGoOn extends StatelessWidget {
  const _TapToGoOn({required this.story, required this.child});

  final Story story;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => story.answer(0),
    child: child,
  );
}

/// Effects, music and all sound, each on or off.
class _Switches extends StatelessWidget {
  const _Switches(this.stage);

  final Stage stage;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ValueListenableBuilder(
        valueListenable: stage.fx.enabled,
        builder: (context, on, _) => _Switch(
          label: on ? 'Turn effects off' : 'Turn effects on',
          icon: on ? Icons.auto_awesome : Icons.auto_awesome_outlined,
          crossed: !on,
          onTap: stage.fx.toggle,
        ),
      ),
      const SizedBox(width: 4),
      ListenableBuilder(
        listenable: Listenable.merge([stage.music.on, stage.muted]),
        builder: (context, _) {
          final heard = stage.music.on.value && !stage.muted.value;
          return _Switch(
            label: heard ? 'Turn music off' : 'Turn music on',
            icon: heard ? Icons.music_note : Icons.music_off,
            onTap: stage.toggleMusic,
          );
        },
      ),
      const SizedBox(width: 4),
      ValueListenableBuilder(
        valueListenable: stage.muted,
        builder: (context, muted, _) => _Switch(
          label: muted ? 'Turn sound on' : 'Turn sound off',
          icon: muted ? Icons.volume_off : Icons.volume_up,
          onTap: stage.toggleMute,
        ),
      ),
    ],
  );
}

class _Switch extends StatelessWidget {
  const _Switch({
    required this.label,
    required this.icon,
    required this.onTap,
    this.crossed = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  /// Struck through, for an icon with no "off" of its own.
  final bool crossed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 32,
          height: 28,
          color: const Color(0xCC1F1A2E),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 20, color: Palette.paper),
              if (crossed)
                Transform.rotate(
                  angle: -0.8,
                  child: Container(width: 24, height: 2, color: Palette.paper),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.story);

  final Story story;

  @override
  Widget build(BuildContext context) => _TapToGoOn(
    story: story,
    child: Column(
      children: [
        const SizedBox(height: 24),
        PixelPanel(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
          child: Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Side by side, as on FieldWatch's login page.
                  const HcmLogo(),
                  Container(
                    width: 2,
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    color: const Color(0xFFD6D5D4),
                  ),
                  Text(
                    'FieldWatch',
                    style: pixelStyle(48, color: const Color(0xFFC84C0E)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'A flag means "worth checking". Can you find out why?',
                style: bodyStyle(size: 16),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PixelButton(
          label: 'Start',
          hint: 'Enter',
          primary: true,
          onTap: () => story.answer(0),
        ),
        const Spacer(),
        Container(
          width: double.infinity,
          color: const Color(0xE61F1A2E),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'Walk: arrow keys, A and D, or tap a place.   Use: E, Enter or tap.',
            textAlign: TextAlign.center,
            style: bodyStyle(size: 14, color: Palette.paper),
          ),
        ),
      ],
    ),
  );
}

/// The five people side by side, and the full story under them.
class _Characters extends StatelessWidget {
  const _Characters(this.story, {required this.still});

  final Story story;

  /// Without movement.
  final bool still;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xD91F1A2E),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Column(
        children: [
          SizedBox(
            height: 36,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: HoverLift(
                    still: still,
                    child: PixelButton(
                      label: 'Back',
                      hint: 'Esc',
                      onTap: story.goBack,
                    ),
                  ),
                ),
                Text(
                  'Choose your character',
                  style: pixelStyle(24, color: Palette.paper),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final role in Role.values) ...[
                if (role.index > 0) const SizedBox(width: 8),
                Expanded(
                  child: _CharacterCard(
                    role: role,
                    selected: story.cursor == role.index,
                    still: still,
                    onHover: (over) => story.point(role.index, over: over),
                    onTap: () => story.chooseOption(role.index),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          HoverLift(
            still: still,
            onHover: (_) => story.point(CharacterView.fullStory),
            child: PixelButton(
              label: 'Play the full story',
              hint: '${CharacterView.fullStory + 1}',
              selected: story.cursor == CharacterView.fullStory,
              onTap: () => story.chooseOption(CharacterView.fullStory),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'One person plays only their part. The full story plays all five.',
            style: bodyStyle(size: 14, color: Palette.paper),
          ),
        ],
      ),
    ),
  );
}

class _CharacterCard extends StatelessWidget {
  const _CharacterCard({
    required this.role,
    required this.selected,
    required this.still,
    required this.onHover,
    required this.onTap,
  });

  final Role role;

  /// Without movement.
  final bool still;
  final ValueChanged<bool> onHover;

  /// Where the keyboard or the mouse is: marked with an arrow as well as a colour.
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: HoverLift(
      up: selected,
      still: still,
      onHover: onHover,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: PixelPanel(
            color: selected ? const Color(0xFFFFE9DD) : Palette.paper,
            border: selected ? const Color(0xFFC84C0E) : Palette.ink,
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                SizedBox(
                  height: 22,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      KeyCap('${role.index + 1}'),
                      if (selected)
                        Container(
                          color: const Color(0xFFC84C0E),
                          child: const Icon(
                            Icons.arrow_downward,
                            size: 20,
                            color: Palette.paper,
                          ),
                        ),
                    ],
                  ),
                ),
                if (selected && !still)
                  WalkingFrame(sheet: role.sheet)
                else
                  SheetFrame(sheet: role.sheet),
                const SizedBox(height: 4),
                Text(role.who, style: pixelStyle(12)),
                const SizedBox(height: 2),
                SizedBox(
                  height: 38,
                  child: Text(
                    role.job,
                    textAlign: TextAlign.center,
                    style: bodyStyle(size: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RoleCard extends StatelessWidget {
  const _RoleCard(this.story, this.role);

  final Story story;
  final Role role;

  @override
  Widget build(BuildContext context) => _TapToGoOn(
    story: story,
    child: Align(
      alignment: const Alignment(0, -0.75),
      child: SizedBox(
        width: 520,
        child: PixelPanel(
          color: Palette.teal,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              ColoredBox(
                color: Palette.mist,
                child: SheetFrame(sheet: role.sheet),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      story.session.part == null
                          ? 'Part ${role.index + 1} of ${Role.values.length}: '
                                'you are'
                          : 'You are',
                      style: bodyStyle(size: 14, color: Palette.paper),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      role.title,
                      style: pixelStyle(18, color: Palette.paper),
                    ),
                    const SizedBox(height: 6),
                    Text(role.goal, style: bodyStyle(color: Palette.paper)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        PixelButton(
                          label: 'Go',
                          hint: 'Enter',
                          onTap: () => story.answer(0),
                        ),
                        if (story.session.canSkip(role)) ...[
                          const SizedBox(width: 12),
                          PixelButton(
                            label: 'Skip this part',
                            hint: 'S',
                            onTap: story.skip,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Talk extends StatelessWidget {
  const _Talk(this.story, this.line, this.good, this.visit, this.mood);

  final Story story;
  final Line line;
  final bool? good;
  final HomeVisit? visit;
  final TickMood mood;

  @override
  Widget build(BuildContext context) => _TapToGoOn(
    story: story,
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: PixelPanel(
          child: Row(
            children: [
              ColoredBox(
                color: Palette.mist,
                child: line.speaker == 'Tick'
                    ? TickPortrait(mood: mood, text: line.text)
                    : SheetFrame(
                        sheet: Story.sheetOf(line.speaker),
                        face: true,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 82),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            line.speaker,
                            style: pixelStyle(12, color: Palette.teal),
                          ),
                          if (good case final good?) ...[
                            const SizedBox(width: 10),
                            Icon(
                              good ? Icons.check_circle : Icons.lightbulb,
                              size: 16,
                              color: good ? Palette.green : Palette.amber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              good ? 'Good call' : 'Not quite',
                              style: bodyStyle(
                                size: 13,
                                bold: true,
                                color: good ? Palette.green : Palette.amber,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(line.text, style: bodyStyle(size: 16)),
                      if (visit case final visit?) _OwnRecord(story, visit),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              PixelButton(
                label: 'Next',
                primary: true,
                onTap: () => story.answer(0),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A record made on the phone, back again.
class _OwnRecord extends StatelessWidget {
  const _OwnRecord(this.story, this.visit);

  final Story story;
  final HomeVisit visit;

  @override
  Widget build(BuildContext context) {
    final record = story.session.recordOf(visit)!;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Palette.mist,
        border: Border.all(color: Palette.teal, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${story.session.plays(Role.worker) ? 'Your' : 'The'} record: '
            '${record.area}, ${visit.savedAt}',
            style: bodyStyle(color: Palette.teal, bold: true),
          ),
          Text(
            '${record.status == 'delivered' ? '${record.quantity} pack given' : 'Not delivered'}. '
            'GPS within ${record.gpsAccuracy} m. '
            'Saved offline, sent the same evening.',
            style: bodyStyle(),
          ),
        ],
      ),
    );
  }
}

class _Explore extends StatelessWidget {
  const _Explore(this.story, this.stage, this.view);

  final Story story;
  final Stage stage;
  final ExploreView view;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        // A screen reader's tap has no position: it goes to the next place.
        child: Semantics(
          button: true,
          label: 'Walk to the next place',
          onTap: stage.walkToNext,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            // Two interface units an art pixel.
            onTapUp: (tap) => stage.tapAt(tap.localPosition.dx / 2),
          ),
        ),
      ),
      Positioned(
        left: 12,
        top: 12,
        child: IgnorePointer(
          child: PixelPanel(
            color: Palette.teal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Text(
                  view.goal,
                  style: bodyStyle(color: Palette.paper, bold: true),
                ),
                const SizedBox(width: 12),
                Text(
                  '${view.done}/${view.total}',
                  style: pixelStyle(18, color: Palette.paper),
                ),
              ],
            ),
          ),
        ),
      ),
      if (view.canDecide)
        Positioned(
          right: 12,
          top: 12,
          child: PixelButton(
            label: 'Decide',
            hint: 'F',
            selected: view.done == view.total,
            onTap: story.decide,
          ),
        ),
      if (view.canSkipWalk)
        Positioned(
          left: 12,
          bottom: 8,
          child: PixelButton(
            label: 'Skip the walk',
            hint: 'S',
            onTap: story.skip,
          ),
        ),
      Positioned.fill(
        child: IgnorePointer(
          child: ValueListenableBuilder(
            valueListenable: stage.beyond,
            builder: (context, beyond, _) => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _More(left: true, visible: beyond.left),
                _More(left: false, visible: beyond.right),
              ],
            ),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 62,
        child: ValueListenableBuilder(
          valueListenable: stage.near,
          builder: (context, near, _) => Center(
            child: near == null
                ? null
                : PixelButton(label: near.label, hint: 'E', onTap: stage.use),
          ),
        ),
      ),
    ],
  );
}

/// Points to a place still to use, past the edge of the view.
class _More extends StatelessWidget {
  const _More({required this.left, required this.visible});

  final bool left;
  final bool visible;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: visible ? 1 : 0,
    child: Container(
      margin: const EdgeInsets.all(6),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      color: const Color(0xE61F1A2E),
      child: Row(
        children: [
          if (left)
            const Icon(Icons.arrow_back, size: 18, color: Palette.paper),
          Text(' More ', style: bodyStyle(size: 14, color: Palette.paper)),
          if (!left)
            const Icon(Icons.arrow_forward, size: 18, color: Palette.paper),
        ],
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice(this.story, this.view);

  final Story story;
  final ChoiceView view;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        width: 440,
        child: PixelPanel(
          color: Palette.mist,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(view.question, style: bodyStyle(size: 17, bold: true)),
              const SizedBox(height: 8),
              for (final (i, option) in view.options.indexed) ...[
                PixelButton(
                  label: option,
                  hint: '${i + 1}',
                  expand: true,
                  selected: story.cursor == i,
                  onTap: () => story.chooseOption(i),
                ),
                const SizedBox(height: 7),
              ],
              if (view.back case final back?)
                Align(
                  alignment: Alignment.centerRight,
                  child: PixelButton(
                    label: back,
                    hint: 'Esc',
                    onTap: story.goBack,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// What Meera found out. The flag's own status does not change.
class _Finding extends StatelessWidget {
  const _Finding(this.story, this.flag);

  final Story story;
  final FlagCase flag;

  @override
  Widget build(BuildContext context) => _TapToGoOn(
    story: story,
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: PixelPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      flag.title,
                      style: bodyStyle(size: 16, bold: true),
                    ),
                  ),
                  StatusChip(story.session.statusOf(flag)),
                  const SizedBox(width: 6),
                  Text('The flag stays as it is.', style: bodyStyle(size: 14)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (name, note) in story.session.notesOf(flag))
                          Text.rich(
                            TextSpan(
                              text: '$name: ',
                              style: bodyStyle(bold: true),
                              children: [
                                TextSpan(text: note, style: bodyStyle()),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    '+${story.session.pointsFor(flag)} of '
                    '${GameSession.maxPointsFor(flag)}',
                    style: pixelStyle(18, color: Palette.teal),
                  ),
                  const SizedBox(width: 12),
                  PixelButton(
                    label: 'Next',
                    primary: true,
                    onTap: () => story.answer(0),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Ending extends StatelessWidget {
  const _Ending(this.story);

  final Story story;

  @override
  Widget build(BuildContext context) {
    final s = story.session;
    final part = s.part;
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: PixelPanel(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (part != null) ...[
                    ColoredBox(
                      color: Palette.mist,
                      child: SheetFrame(sheet: part.sheet, face: true),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          part != null
                              ? '${part.who}: done'
                              : s.playedCases.isEmpty
                              ? 'The end'
                              : s.rank.title,
                          style: pixelStyle(24, color: Palette.teal),
                        ),
                        Text(
                          part?.outro ??
                              (s.playedCases.isEmpty
                                  ? 'You skipped the flags. Play Aisha or '
                                        'Meera to check some.'
                                  : s.rank.note),
                          style: bodyStyle(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text('${s.score}/${s.maxScore}', style: pixelStyle(36)),
                ],
              ),
              const Divider(height: 10, color: Palette.grey),
              if (s.plays(Role.villager))
                _line(
                  'Villager',
                  '${s.doorPoints}/1',
                  detail: s.doorAnswer?.label,
                ),
              if (s.plays(Role.worker))
                _line(
                  'Field worker',
                  '${s.recordPoints}/${s.visits.length}',
                  detail: 'Visits recorded on the phone',
                ),
              for (final flag in s.playedCases)
                _line(
                  flag.title,
                  '${s.pointsFor(flag)}/${GameSession.maxPointsFor(flag)}',
                  detail: s.rulingOf(flag)!.answer.label,
                  status: s.statusOf(flag),
                ),
              if (s.plays(Role.samuel))
                _line(
                  'Samuel',
                  '${s.planPoints}/${GameSession.maxPlanPoints}',
                  detail: s.planAnswer?.label,
                ),
              if (s.skipped.isNotEmpty)
                _line(
                  'Skipped, not scored',
                  '',
                  detail: s.skipped.map((r) => r.who).join(', '),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.playedCases.isEmpty
                          ? ''
                          : 'You checked ${s.cluePoints} of '
                                '${s.maxCluePoints} clues. Look first, judge '
                                'after.',
                      style: bodyStyle(size: 14, color: Palette.grey),
                    ),
                  ),
                  if (part == null)
                    PixelButton(
                      label: 'Play again',
                      hint: 'Enter',
                      primary: true,
                      onTap: () => story.answer(0),
                    )
                  else
                    for (final (i, label) in const [
                      (EndingView.another, 'Choose another'),
                      (EndingView.title, 'Title'),
                    ]) ...[
                      const SizedBox(width: 8),
                      PixelButton(
                        label: label,
                        hint: '${i + 1}',
                        selected: story.cursor == i,
                        onTap: () => story.chooseOption(i),
                      ),
                    ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(
    String label,
    String points, {
    String? detail,
    FlagStatus? status,
  }) => SizedBox(
    height: 25,
    child: Row(
      children: [
        SizedBox(
          width: 206,
          child: Text(label, style: bodyStyle(size: 14, bold: true)),
        ),
        if (status != null)
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerLeft,
              child: StatusChip(status),
            ),
          ),
        Expanded(
          child: Text(
            detail ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: bodyStyle(size: 14),
          ),
        ),
        Text(points, style: pixelStyle(18)),
      ],
    ),
  );
}
