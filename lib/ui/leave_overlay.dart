import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/story.dart';
import 'widgets.dart';

/// Asks before leaving a game for the characters: it cannot be picked up
/// again. Over everything else, the phone and the dashboard too.
class LeaveOverlay extends StatelessWidget {
  const LeaveOverlay({super.key, required this.story});

  final Story story;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: story,
    builder: (context, _) => !story.asking
        ? const SizedBox()
        : BlockSemantics(
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: story.stay,
                    child: const ColoredBox(color: Color(0xB31F1A2E)),
                  ),
                ),
                Center(
                  child: SizedBox(
                    width: math.min(460, MediaQuery.sizeOf(context).width - 24),
                    child: PixelPanel(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              'Choose another character?',
                              style: bodyStyle(size: 20, bold: true),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'This game stops here, and its score is not kept.',
                            style: bodyStyle(size: 16),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              PixelButton(
                                label: 'Keep playing',
                                hint: 'Enter',
                                primary: true,
                                onTap: story.stay,
                              ),
                              PixelButton(
                                label: 'Characters',
                                hint: 'C',
                                onTap: story.leave,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
  );
}

/// The way to the characters from the phone and the dashboard, which cover
/// the button in the corner.
class CharactersIcon extends StatelessWidget {
  const CharactersIcon({super.key, required this.story});

  final Story story;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Characters',
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: story.askToLeave,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Icon(Icons.groups, size: 26, color: Palette.teal),
        ),
      ),
    ),
  );
}
