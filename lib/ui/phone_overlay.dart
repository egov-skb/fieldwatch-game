import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/phone_images.dart';
import '../game/story.dart';
import '../logic/phone.dart';
import 'leave_overlay.dart';
import 'tap_pulse.dart';
import 'widgets.dart';

/// The field worker's phone. Unlike the rest of the game it is not pixel
/// art: it is drawn over it, smooth, at the window's own resolution.
class PhoneOverlay extends StatelessWidget {
  const PhoneOverlay({super.key, required this.story, required this.canvas});

  final Story story;

  /// Where the pixel art is in the window.
  final Rect canvas;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: story,
    builder: (context, _) => switch (story.view) {
      final PhoneView view => LayoutBuilder(
        builder: (context, box) => _layout(view, box.biggest),
      ),
      _ => const SizedBox(),
    },
  );

  Widget _layout(PhoneView view, Size window) {
    final flow = story.phone;
    final ratio = flow.width / flow.height;
    final tall = window.width < window.height;
    // Beside the hint; or under it, in a window that is taller than wide.
    final hintHeight = tall ? 150.0 : 0.0;
    final height = math.min(
      (window.height - hintHeight) * .96,
      window.width * (tall ? .9 : .4) / ratio,
    );
    final width = height * ratio;
    final left = tall
        ? (window.width - width) / 2
        : canvas.left + canvas.width * .925 - width;
    final top = hintHeight + (window.height - hintHeight - height) / 2;
    final hintLeft = tall ? 12.0 : canvas.left + 12;
    return Stack(
      children: [
        Positioned(
          left: hintLeft,
          top: tall ? 8 : canvas.top + 12,
          width: math.min(tall ? window.width - 24 : left - hintLeft - 20, 460),
          child: _Hint(
            story: story,
            view: view,
            unit: (window.shortestSide / 720).clamp(.8, 1.5),
          ),
        ),
        Positioned(
          left: left,
          top: top,
          width: width,
          height: height,
          child: TweenAnimationBuilder(
            tween: Tween<double>(begin: 1, end: view.closing ? 1 : 0),
            duration: Story.phoneSlide,
            curve: view.closing ? Curves.easeIn : Curves.easeOut,
            builder: (context, away, child) => Transform.translate(
              offset: Offset(0, away * (window.height - top)),
              child: child,
            ),
            child: _Phone(
              story: story,
              view: view,
              scale: height / flow.height,
            ),
          ),
        ),
      ],
    );
  }
}

/// What to do now, beside the phone.
class _Hint extends StatelessWidget {
  const _Hint({required this.story, required this.view, required this.unit});

  final Story story;
  final PhoneView view;
  final double unit;

  @override
  Widget build(BuildContext context) {
    final step = view.step;
    final count = story.session.records.where((r) => r.synced == null).length;
    return Container(
      padding: EdgeInsets.all(16 * unit),
      decoration: BoxDecoration(
        color: Palette.paper,
        borderRadius: BorderRadius.circular(12 * unit),
        boxShadow: const [
          BoxShadow(
            color: Color(0x551F1A2E),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  view.title,
                  style: bodyStyle(
                    size: 17 * unit,
                    color: Palette.teal,
                    bold: true,
                  ),
                ),
              ),
              CharactersIcon(story: story),
            ],
          ),
          SizedBox(height: 4 * unit),
          Semantics(
            liveRegion: true,
            child: Text(
              view.hint,
              style: bodyStyle(size: 25 * unit, bold: true),
            ),
          ),
          SizedBox(height: 8 * unit),
          Text(
            step.isChoice
                ? 'You decide: tap one, or press 1 or 2.'
                : view.isLast || step.autoMs != null
                ? ' '
                : 'Tap the box on the phone, or press Enter.',
            style: bodyStyle(size: 16 * unit, color: Palette.grey),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Records you made: $count',
                  style: bodyStyle(size: 16 * unit, color: Palette.grey),
                ),
              ),
              if (view.skip case final skip?)
                PixelButton(label: skip.label, hint: 'S', onTap: story.skip),
            ],
          ),
        ],
      ),
    );
  }
}

class _Phone extends StatelessWidget {
  const _Phone({required this.story, required this.view, required this.scale});

  final Story story;
  final PhoneView view;

  /// Logical pixels for each unit of the flow.
  final double scale;

  /// The smallest side of a place to tap, for a finger.
  static const _finger = 44.0;

  @override
  Widget build(BuildContext context) {
    final step = view.step;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Only the last screen closes from anywhere.
            onTap: view.isLast ? () => story.answer(0) : null,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(48 * scale),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x661F1A2E),
                    blurRadius: 28,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              // The new screen fades in over the old one, which stays whole.
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                switchOutCurve: const Threshold(0),
                child: Image(
                  key: ValueKey(step.image),
                  image: PhoneImages.of(step.image),
                  semanticLabel: 'Phone: ${view.hint}',
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
        ),
        if (step.autoMs == null && !view.isLast)
          for (final (i, tap) in step.taps.indexed) _place(step, i, tap),
      ],
    );
  }

  Widget _place(PhoneStep step, int i, PhoneTap tap) {
    final area = Rect.fromLTWH(tap.x, tap.y, tap.w, tap.h).inflate(4);
    final box = Rect.fromLTRB(
      area.left * scale,
      area.top * scale,
      area.right * scale,
      area.bottom * scale,
    );
    final padX = math.max(4.0, (_finger - box.width) / 2);
    final padY = math.max(4.0, (_finger - box.height) / 2);
    return Positioned(
      left: box.left - padX,
      top: box.top - padY,
      width: box.width + 2 * padX,
      height: box.height + 2 * padY,
      child: Semantics(
        button: true,
        label: step.isChoice
            ? switch (tap.area) {
                'deliver' => 'Record delivery',
                'unable' => 'Unable to deliver',
                'beneficiaries' => 'Beneficiaries',
                'closed' => 'Closed household',
                final other => other,
              }
            : view.hint,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => story.answer(i),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: padX, vertical: padY),
              child: TapPulse(
                key: ValueKey('${step.image} $i'),
                pressed: view.pressed == i,
                number: step.isChoice ? i + 1 : null,
                selected: step.isChoice && story.cursor == i,
                scale: scale,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
