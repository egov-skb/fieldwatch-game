import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:just_game_engine/just_game_engine.dart';

import 'moods.dart';
import 'stage_fx.dart';

/// Draws the parts of a scene that move or shine, in art pixels.
class ScenePainter {
  ScenePainter(this.fx) {
    final random = math.Random(11);
    _stars = [
      for (var i = 0; i < 70; i++)
        (
          Offset(random.nextInt(320) + 0.0, random.nextInt(92) + 0.0),
          random.nextDouble() * math.pi * 2,
          const [Color(0xFFFFFFFF), Color(0xFFB9C4FF), Color(0xFFFFE9A8)][random
              .nextInt(3)],
        ),
    ];
  }

  final StageFx fx;
  Mood get mood => fx.mood;

  late final List<(Offset, double, Color)> _stars;

  /// People stand on this row.
  static const _floor = 164.0;

  /// How much the sun moves when the view does.
  static const _sunDepth = 0.04;

  final Paint _sharp = Paint()..filterQuality = FilterQuality.none;
  final Paint _fill = Paint();
  final Paint _light = Paint()..blendMode = BlendMode.plus;
  final Paint _shadow = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Color(0x4D1A1440), BlendMode.srcIn);
  final Paint _mirror = Paint()
    ..filterQuality = FilterQuality.none
    ..color = const Color(0x2EFFFFFF);

  void _picture(Canvas canvas, String name, double x, double y) {
    final image = fx.image(name);
    if (image != null) canvas.drawImage(image, Offset(fx.snap(x), y), _sharp);
  }

  // ── Behind the scene ──────────────────────────────────────────────────

  void sky(Canvas canvas) {
    final left = fx.left, t = fx.time;
    _picture(canvas, mood.sky!, left, 0);
    if (mood.moon case final moon?) {
      for (final (at, phase, color) in _stars) {
        final shine = 0.55 + 0.45 * math.sin(t * 1.7 + phase * 3);
        _fill.color = color.withValues(alpha: shine);
        canvas.drawRect(Rect.fromLTWH(left + at.dx, at.dy, 1, 1), _fill);
      }
      _halo(
        canvas,
        Offset(left + moon.dx + 11, moon.dy + 13),
        46,
        const Color(0xFFBFC8FF),
        0.3,
      );
      _picture(canvas, 'moon', left + moon.dx, moon.dy);
      // A shooting star now and then.
      final s = t % 13;
      if (s < 0.5) {
        final head = Offset(left + 60 + s * 190, 14 + s * 44);
        _fill.color = const Color(
          0xFFFFFFFF,
        ).withValues(alpha: 1 - s * 1.6 < 0 ? 0 : 1 - s * 1.6);
        for (var i = 0; i < 9; i++) {
          canvas.drawRect(
            Rect.fromLTWH(
              (head.dx - i * 2).roundToDouble(),
              (head.dy - i * 0.5).roundToDouble(),
              2,
              1,
            ),
            _fill,
          );
        }
      }
    }
    if (mood.sun case final sun?) {
      final at = Offset(parallax(sun.dx, left, _sunDepth), sun.dy);
      _halo(
        canvas,
        at,
        74 + 3 * math.sin(t * 0.8),
        const Color(0xFFFFE9A8),
        0.3,
      );
      _picture(canvas, 'sun', at.dx - 13, at.dy - 13);
    }
    _clouds(canvas, left, t);
    if (mood.peaks) _picture(canvas, 'peaks', parallax(-20, left, 0.3), 0);
    _birds(canvas, left, t);
  }

  void _clouds(Canvas canvas, double left, double t) {
    const names = ['cloud_a', 'cloud_c', 'cloud_b'];
    final night = mood.moon != null;
    _sharp.color = Color.fromARGB(night ? 46 : 255, 255, 255, 255);
    for (var i = 0; i < mood.clouds; i++) {
      final depth = 0.08 + (i % 3) * 0.07; // nearer ones move more
      final x = wrap(i * 113.0 + t * (1.6 + i % 3) - left * depth, -90, 360);
      _picture(canvas, names[i % 3], left + x, 6 + (i * 37 % 46));
    }
    _sharp.color = const Color(0xFFFFFFFF);
  }

  void _birds(Canvas canvas, double left, double t) {
    if (fx.still) return;
    _fill.color = const Color(0xFF4A5B70);
    for (var i = 0; i < mood.birds; i++) {
      final x = (left + wrap(t * 9 + i * 11 - left * 0.2, -40, 520))
          .roundToDouble();
      final y = 34.0 + (i * 7 % 12) + (2 * math.sin(t * 0.7 + i)).round();
      final up = (t * 4 + i * 0.6) % 2 < 1;
      final wing = up ? -1.0 : 1.0;
      canvas
        ..drawRect(Rect.fromLTWH(x, y, 1, 1), _fill)
        ..drawRect(Rect.fromLTWH(x - 2, y + wing, 2, 1), _fill)
        ..drawRect(Rect.fromLTWH(x + 1, y + wing, 2, 1), _fill);
    }
  }

  // ── On the ground ─────────────────────────────────────────────────────

  void shadows(Canvas canvas) {
    final left = fx.left;
    if (mood.shade == Shade.sun && mood.clouds > 0) {
      // Clouds' shadows drift over the ground.
      canvas
        ..save()
        ..clipRect(Rect.fromLTWH(left, 141, viewWidth, 39));
      for (var i = 0; i < 2; i++) {
        final x = left + wrap(i * 260 + fx.time * 7 - left, -110, 430);
        _fill.shader = ui.Gradient.radial(
          Offset.zero,
          1,
          const [Color(0x2E1A2A50), Color(0x2E1A2A50), Color(0x001A2A50)],
          const [0, 0.55, 1],
        );
        canvas
          ..save()
          ..translate(x, 160)
          ..scale(92, 17)
          ..drawCircle(Offset.zero, 1, _fill)
          ..restore();
        _fill.shader = null;
      }
      canvas.restore();
    }
    for (final entity in fx.engine.world.query(const [CastsShadow])) {
      final at = entity.getComponent<TransformComponent>();
      final sprite = entity.getComponent<RenderableComponent>()?.renderable;
      if (at == null || sprite is! Sprite) continue;
      final image = sprite.image, from = sprite.drawnSourceRect;
      if (image == null || from == null) continue;
      final small = at.scale.y;
      final x = at.position.x;
      _fill.color = const Color(0x3D14102A);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, _floor),
          width: 27 * small,
          height: 5 * small,
        ),
        _fill,
      );
      if (mood.shade == Shade.soft) continue;
      final sunny = mood.shade == Shade.sun;
      // Laid down from the feet: away from the sun, or mirrored.
      final sunX = mood.rays.isEmpty
          ? left
          : parallax(mood.rays.first.$1.dx, left, _sunDepth);
      final lean = sunny ? ((sunX - x) / 320).clamp(-0.7, 0.7) : 0.0;
      final fall = sunny ? -0.3 : -0.72;
      canvas
        ..save()
        ..translate(x, _floor)
        ..transform(
          (Matrix4.identity()
                ..setEntry(0, 1, lean)
                ..setEntry(1, 1, fall))
              .storage,
        )
        ..scale(sprite.flipX ? -small : small, small)
        // The sprite's centre is 24 rows over the feet.
        ..drawImageRect(
          image,
          from,
          Rect.fromLTWH(
            -from.width / 2,
            -24 - from.height / 2,
            from.width,
            from.height,
          ),
          sunny ? _shadow : _mirror,
        )
        ..restore();
    }
  }

  // ── In the air ────────────────────────────────────────────────────────

  /// A soft round light.
  void _halo(Canvas canvas, Offset at, double radius, Color c, double alpha) {
    _light.shader = ui.Gradient.radial(
      at,
      radius,
      [
        c.withValues(alpha: alpha),
        c.withValues(alpha: alpha * 0.35),
        c.withValues(alpha: 0),
      ],
      const [0, 0.4, 1],
    );
    canvas.drawCircle(at, radius, _light);
    _light.shader = null;
  }

  /// A beam of light from [a] to [b] on the floor.
  void _beam(Canvas canvas, Offset a, double b, double width, double alpha) {
    _light.shader = ui.Gradient.linear(
      a,
      Offset(b, 172),
      [
        // Faint at the source, so beams do not pile up there.
        mood.rayColor.withValues(alpha: alpha * 0.25),
        mood.rayColor.withValues(alpha: alpha),
        mood.rayColor.withValues(alpha: 0),
      ],
      const [0, 0.4, 1],
    );
    // One beam inside another: a softer edge without a blur.
    for (final share in const [1.0, 0.55]) {
      canvas.drawPath(
        Path()
          ..moveTo(a.dx - 3 * share, a.dy)
          ..lineTo(a.dx + 3 * share, a.dy)
          ..lineTo(b + width * share, 172)
          ..lineTo(b - width * share, 172)
          ..close(),
        _light,
      );
    }
    _light.shader = null;
  }

  void air(Canvas canvas) {
    final left = fx.left, t = fx.time;
    for (final (i, (from, to, width)) in mood.rays.indexed) {
      // The sun is far away; the light it throws lies on the ground.
      final a = Offset(parallax(from.dx, left, _sunDepth), from.dy);
      final sway = 5 * math.sin(t * 0.35 + i * 2);
      for (final (at, strength) in beamsOn(
        to,
        width: width,
        left: left,
        sceneWidth: fx.sceneWidth,
      )) {
        _beam(
          canvas,
          a,
          at + sway,
          width,
          strength * (0.115 + 0.035 * math.sin(t * 0.6 + i * 1.9)),
        );
      }
    }
    for (final (i, glow) in mood.glows.indexed) {
      if (!glow.flickers) continue;
      _halo(
        canvas,
        Offset(glow.x, glow.y),
        24,
        glow.color,
        0.2 * flicker(t, i),
      );
    }
    switch (mood.air) {
      case Air.fireflies:
        for (var i = 0; i < 26; i++) {
          final pulse = math.sin(t * (1.1 + i % 5 * 0.13) + i * 2.1);
          if (pulse <= 0) continue;
          final at = Offset(
            (i * 53.0) % 640 +
                13 * math.sin(t * 0.31 + i) +
                5 * math.sin(t * 0.9 + i * 1.3),
            112 + (i * 17) % 58 + 7 * math.sin(t * 0.47 + i * 2.2),
          );
          if (at.dx < left - 8 || at.dx > left + viewWidth + 8) continue;
          _halo(canvas, at, 6, const Color(0xFFE2FF7A), 0.5 * pulse);
          _fill.color = const Color(0xFFF6FFC0).withValues(alpha: pulse);
          canvas.drawRect(
            Rect.fromLTWH(fx.snap(at.dx - 0.5), fx.snap(at.dy - 0.5), 1, 1),
            _fill,
          );
        }
      case Air.mist:
        for (var i = 0; i < 5; i++) {
          final x =
              left +
              wrap(i * 130 + t * (3 + i % 2 * 2) - left * 0.7, -170, 490);
          _fill.shader = ui.Gradient.radial(
            Offset.zero,
            1,
            const [Color(0x47F2F4FF), Color(0x24F2F4FF), Color(0x00F2F4FF)],
            const [0, 0.5, 1],
          );
          canvas
            ..save()
            ..translate(x, 126 + i % 3 * 9)
            ..scale(120, 11 + i % 3 * 3)
            ..drawCircle(Offset.zero, 1, _fill)
            ..restore();
          _fill.shader = null;
        }
      case Air.leaves || Air.dust || Air.none:
        break; // particles: see StageFx
    }
  }

  // ── In front ──────────────────────────────────────────────────────────

  void grass(Canvas canvas) {
    final image = fx.image(mood.grass!);
    if (image == null) return;
    const slice = 16.0, by = 1.35;
    final left = fx.left, h = image.height.toDouble();
    final start = parallax(-40, left, by);
    for (var x = 0.0; x < image.width; x += slice) {
      final at = start + x;
      if (at < left - slice || at > left + viewWidth) continue;
      // The tips bend, the roots stay.
      final wind = math.sin(fx.time * 1.4 + x * 0.045) * 1.6;
      for (final (top, share) in const [(0.0, 1.0), (12.0, 0.0)]) {
        final rows = top == 0 ? 12.0 : h - 12;
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(x, top, slice, rows),
          Rect.fromLTWH(
            fx.snap(at + wind * share),
            180 - h + 9 + top,
            slice,
            rows,
          ),
          _sharp,
        );
      }
    }
  }
}
