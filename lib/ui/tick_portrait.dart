import 'dart:async';

import 'package:flutter/material.dart';

/// Tick's moods: the rows of `assets/sprites/tick.png`, in order, as
/// `tool/make_tick.py` draws them.
enum TickMood {
  idle(12, 190),
  talk(12, 120),
  act(12, 210),
  walk(6, 100),
  happy(12, 100, still: 7),
  think(12, 230, still: 2),
  wave(8, 150),
  wow(12, 190, still: 3);

  const TickMood(this.frames, this.ms, {this.still = 0});

  final int frames;

  /// How long each frame shows.
  final int ms;

  /// The frame that says it best, for people who turn animations off.
  final int still;
}

/// Tick's face in a conversation, moving with the words. A talking or
/// greeting Tick goes quiet after [text] could have been said.
class TickPortrait extends StatefulWidget {
  const TickPortrait({super.key, required this.mood, required this.text});

  final TickMood mood;
  final String text;

  /// The art pixels shown: the head, and room for the signs beside it.
  static const window = Size(40, 36);
  static const _left = 5.0;
  static const _scale = 2.0;
  static const _columns = 12;

  @override
  State<TickPortrait> createState() => _TickPortraitState();
}

class _TickPortraitState extends State<TickPortrait> {
  Timer? _timer;
  late TickMood _mood;
  int _frame = 0;
  int _elapsed = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(TickPortrait old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood || old.text != widget.text) _start();
  }

  void _start() {
    _timer?.cancel();
    _mood = widget.mood;
    _frame = 0;
    _elapsed = 0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _frame = _mood.still;
    } else {
      _next();
    }
  }

  void _next() => _timer = Timer(Duration(milliseconds: _mood.ms), () {
    setState(() {
      _elapsed += _mood.ms;
      _frame = (_frame + 1) % _mood.frames;
      final speaks = _mood == TickMood.talk || _mood == TickMood.wave;
      if (speaks && _frame == 0 && _elapsed > widget.text.length * 40) {
        _mood = TickMood.idle;
      }
    });
    _next();
  });

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const scale = TickPortrait._scale;
    return ExcludeSemantics(
      child: SizedBox(
        width: TickPortrait.window.width * scale,
        height: TickPortrait.window.height * scale,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: Transform.translate(
              offset: Offset(
                -(TickPortrait._left + _frame * 48) * scale,
                -_mood.index * 56 * scale,
              ),
              child: Image.asset(
                'assets/sprites/tick.png',
                width: TickPortrait._columns * 48 * scale,
                height: TickMood.values.length * 56 * scale,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.none,
                gaplessPlayback: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
