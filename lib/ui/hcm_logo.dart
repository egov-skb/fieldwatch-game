import 'package:flutter/material.dart';

/// The HCM logo, drawn as FieldWatch's login page draws it (`HcmLogo.jsx`),
/// in the same units. For light backgrounds.
class HcmLogo extends StatelessWidget {
  const HcmLogo({super.key, this.height = 42});

  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'HCM',
    image: true,
    child: CustomPaint(
      size: Size(height * _LogoPainter.width / _LogoPainter.height, height),
      painter: const _LogoPainter(),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  static const double width = 156;
  static const double height = 42;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / width, size.height / height);
    final amber = Paint()..color = const Color(0xFFF9A11B);
    final blue = Paint()..color = const Color(0xFF0B75BC);
    final green = Paint()..color = const Color(0xFF12A150);
    canvas
      ..drawCircle(const Offset(6, 6), 5.5, amber)
      ..drawRRect(
        RRect.fromLTRBR(15, 0.5, 33, 11.5, const Radius.circular(5.5)),
        amber,
      )
      ..drawCircle(const Offset(14, 20), 5.5, blue)
      ..drawCircle(const Offset(27.5, 20), 5.5, blue)
      ..drawCircle(const Offset(27.5, 34), 5.5, green);

    // The letters sit on the line y = 38 and are fitted to 112 units.
    final letters = TextPainter(
      text: const TextSpan(
        text: 'HCM',
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 52,
          fontWeight: FontWeight.w700,
          color: Color(0xFF14526B),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas
      ..translate(43, 38)
      ..scale(112 / letters.width, 1);
    letters
      ..paint(
        canvas,
        Offset(
          0,
          -letters.computeDistanceToActualBaseline(TextBaseline.alphabetic),
        ),
      )
      ..dispose();
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}
