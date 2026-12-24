import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/phone_images.dart';
import '../game/story.dart';
import '../logic/phone.dart';
import 'leave_overlay.dart';
import 'tap_pulse.dart';
import 'widgets.dart';

/// Aisha's dashboard: the real FieldWatch screens, smooth over the pixel art
/// like the phone.
class DashboardOverlay extends StatelessWidget {
  const DashboardOverlay({super.key, required this.story});

  final Story story;

  /// Smaller than this the dashboard's words cannot be read: a small window
  /// shows the part around the places to tap instead.
  static const _smallest = .66;

  /// The smallest side of a place to tap, for a finger.
  static const _finger = 44.0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: story,
    builder: (context, _) => switch (story.view) {
      final DashboardView view => LayoutBuilder(
        builder: (context, box) => _layout(view, box.biggest),
      ),
      _ => const SizedBox(),
    },
  );

  Widget _layout(DashboardView view, Size window) {
    final flow = story.dashboard;
    final unit = (window.shortestSide / 720).clamp(.8, 1.5).toDouble();
    final tall = window.width < window.height;
    final bar = tall ? 150 * unit : 64 * unit;
    final room = Size(window.width - 16, window.height - bar - 16);
    final scale = math.max(
      math.min(room.width / flow.width, room.height / flow.height),
      _smallest,
    );
    final shown = Size(
      math.min(room.width, flow.width * scale),
      math.min(room.height, flow.height * scale),
    );
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 1, end: view.closing ? 1 : 0),
      duration: Story.phoneSlide,
      curve: view.closing ? Curves.easeIn : Curves.easeOut,
      builder: (context, away, child) => ColoredBox(
        // Dims the scene behind.
        color: Palette.ink.withValues(alpha: .7 * (1 - away)),
        child: Transform.translate(
          offset: Offset(0, away * window.height),
          child: child,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: shown.width,
            height: bar,
            child: _Hint(story: story, view: view, unit: unit, tall: tall),
          ),
          Container(
            width: shown.width,
            height: shown.height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(10 * unit),
              ),
            ),
            child: _screen(view, scale, shown),
          ),
        ],
      ),
    );
  }

  Widget _screen(DashboardView view, double scale, Size shown) {
    final flow = story.dashboard;
    final step = view.step;
    final focus = step.taps
        .map((t) => Rect.fromLTWH(t.x, t.y, t.w, t.h))
        .reduce((a, b) => a.expandToInclude(b));
    // The part of the screen that is shown, when it does not fit.
    double from(double middle, double whole, double part) =>
        (middle * scale - part / 2).clamp(0, math.max(0, whole * scale - part));
    final left = from(focus.center.dx, flow.width, shown.width);
    final top = from(focus.center.dy, flow.height, shown.height);
    return Stack(
      children: [
        Positioned(
          left: -left,
          top: -top,
          width: flow.width * scale,
          height: flow.height * scale,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  switchOutCurve: const Threshold(0),
                  child: Image(
                    key: ValueKey(step.image),
                    image: PhoneImages.of(step.image),
                    semanticLabel: 'Dashboard: ${step.hint}',
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    gaplessPlayback: true,
                  ),
                ),
              ),
              if (step.autoMs == null && !view.closing)
                for (final (i, tap) in step.taps.indexed)
                  _place(view, i, tap, scale),
            ],
          ),
        ),
      ],
    );
  }

  Widget _place(DashboardView view, int i, PhoneTap tap, double scale) {
    final step = view.step;
    final box = Rect.fromLTWH(
      tap.x * scale,
      tap.y * scale,
      tap.w * scale,
      tap.h * scale,
    ).inflate(3);
    final padX = math.max(4.0, (_finger - box.width) / 2);
    // Rows are close together: their places to tap must not overlap.
    final padY = step.isChoice
        ? 4.0
        : math.max(4.0, (_finger - box.height) / 2);
    return Positioned(
      left: box.left - padX,
      top: box.top - padY,
      width: box.width + 2 * padX,
      height: box.height + 2 * padY,
      child: Semantics(
        button: true,
        label: step.isChoice ? flagName(story, tap) : step.hint,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => story.answer(i),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: padX, vertical: padY),
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  TapPulse(
                    key: ValueKey('${step.image} $i'),
                    pressed: view.pressed == i,
                    selected: step.isChoice && story.cursor == i,
                    number: null,
                    scale: scale,
                  ),
                  if (step.isChoice)
                    Positioned(
                      left: -12,
                      top: -12,
                      child: NumberBadge(i + 1, size: 24),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String flagName(Story story, PhoneTap tap) {
    final flag = story.session.deskCases.firstWhere((c) => c.id == tap.area);
    return '${flag.title}, ${flag.place}';
  }
}

/// What to do now, above the dashboard.
class _Hint extends StatelessWidget {
  const _Hint({
    required this.story,
    required this.view,
    required this.unit,
    required this.tall,
  });

  final Story story;
  final DashboardView view;
  final double unit;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final step = view.step;
    final session = story.session;
    final help = step.autoMs != null
        ? ''
        : step.isChoice && step.taps.length > 1
        ? 'Tap one, or press 1 to ${step.taps.length}.'
        : 'Tap the box, or press Enter.';
    final score =
        view.points ??
        '${session.settledCount} of ${session.deskCases.length} settled';
    final words = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          view.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: bodyStyle(size: 15 * unit, color: Palette.teal, bold: true),
        ),
        Semantics(
          liveRegion: true,
          child: Text(
            step.hint,
            maxLines: tall ? 2 : 1,
            style: bodyStyle(size: 21 * unit, bold: true),
          ),
        ),
      ],
    );
    final side = [
      Text(
        score,
        style: bodyStyle(size: 16 * unit, color: Palette.teal, bold: true),
      ),
      Text(
        help,
        style: bodyStyle(size: 15 * unit, color: Palette.grey),
      ),
    ];
    final skip = switch (view.skip) {
      final skip? when !view.closing => PixelButton(
        label: skip.label,
        hint: 'S',
        onTap: story.skip,
      ),
      _ => null,
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14 * unit),
      decoration: BoxDecoration(
        color: Palette.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(10 * unit)),
      ),
      child: tall
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                words,
                SizedBox(height: 4 * unit),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: side,
                      ),
                    ),
                    ?skip,
                    CharactersIcon(story: story),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: words),
                if (skip != null) ...[SizedBox(width: 12 * unit), skip],
                SizedBox(width: 12 * unit),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: side,
                ),
                CharactersIcon(story: story),
              ],
            ),
    );
  }
}
