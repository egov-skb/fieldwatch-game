import 'package:flutter/material.dart';

import 'widgets.dart';

/// The box around a place to tap: it swells, and fills when pressed.
class TapPulse extends StatefulWidget {
  const TapPulse({
    super.key,
    required this.pressed,
    required this.selected,
    required this.number,
    required this.scale,
  });

  final bool pressed;
  final bool selected;
  final int? number;
  final double scale;

  @override
  State<TapPulse> createState() => _TapPulseState();
}

class _TapPulseState extends State<TapPulse>
    with SingleTickerProviderStateMixin {
  late final _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _beat.stop();
    } else if (!_beat.isAnimating) {
      _beat.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  static const _orange = Color(0xFFF47738);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _beat,
    builder: (context, child) => Container(
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: _orange.withValues(alpha: widget.pressed ? .4 : .06),
        borderRadius: BorderRadius.circular(8 * widget.scale),
        border: Border.all(
          color: widget.selected ? Palette.teal : _orange,
          width: widget.selected ? 3 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: _orange.withValues(alpha: .4),
            spreadRadius: 5 * _beat.value,
            blurStyle: BlurStyle.outer,
            blurRadius: 1,
          ),
        ],
      ),
      child: child,
    ),
    child: widget.number == null
        ? null
        : Padding(
            padding: EdgeInsets.only(left: 8 * widget.scale),
            child: NumberBadge(widget.number!, size: 28 * widget.scale),
          ),
  );
}

/// The key that picks a place to tap.
class NumberBadge extends StatelessWidget {
  const NumberBadge(this.number, {super.key, required this.size});

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Palette.teal,
      shape: BoxShape.circle,
    ),
    child: Text(
      '$number',
      style: bodyStyle(size: size * .6, color: Palette.paper, bold: true),
    ),
  );
}
