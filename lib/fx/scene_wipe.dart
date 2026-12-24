import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Closes the view to a circle while a scene changes, then opens it again.
/// With [plain], it only fades.
class SceneWipe extends StatelessWidget {
  const SceneWipe({
    super.key,
    required this.dark,
    required this.color,
    this.plain = false,
  });

  final bool dark;
  final Color color;
  final bool plain;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: plain
        ? AnimatedOpacity(
            opacity: dark ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            child: ColoredBox(color: color),
          )
        : TweenAnimationBuilder<double>(
            tween: Tween(end: dark ? 0 : 1),
            duration: Duration(milliseconds: dark ? 180 : 420),
            curve: dark ? Curves.easeIn : Curves.easeOut,
            builder: (context, open, _) => open >= 1
                ? const SizedBox.expand()
                : CustomPaint(
                    size: Size.infinite,
                    painter: _WipePainter(open, color),
                  ),
          ),
  );
}

class _WipePainter extends CustomPainter {
  _WipePainter(this.open, this.color);

  final double open;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    if (open <= 0) {
      canvas.drawRect(Offset.zero & size, paint);
      return;
    }
    // In steps of eight, like the art: a circle of blocks.
    const step = 8.0;
    final centre = Offset(size.width / 2, size.height * 0.62);
    final far = Offset(size.width / 2, size.height * 0.62).distance;
    final radius = open * far;
    for (var y = 0.0; y < size.height; y += step) {
      final dy = y + step / 2 - centre.dy;
      final half = radius.abs() > dy.abs()
          ? (math.sqrt(radius * radius - dy * dy) / step).floor() * step
          : 0.0;
      canvas
        ..drawRect(Rect.fromLTRB(0, y, centre.dx - half, y + step), paint)
        ..drawRect(
          Rect.fromLTRB(centre.dx + half, y, size.width, y + step),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_WipePainter old) => old.open != open;
}
