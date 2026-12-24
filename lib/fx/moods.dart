import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color, Offset;

/// A light that shines on the scene and the people in it.
typedef Glow = ({
  double x,
  double y,
  double radius,
  Color color,
  double power,
  bool flickers,
});

/// How people's shadows fall.
enum Shade {
  /// Long, towards the eye: the sun is behind.
  sun,

  /// Only under the feet.
  soft,

  /// A shiny floor that shows them upside down.
  shiny,
}

/// What floats in the air.
enum Air { none, leaves, dust, fireflies, mist }

/// The look of a scene. Plain data, so `test/fx_test.dart` can check it.
class Mood {
  const Mood({
    this.sky,
    this.sun,
    this.moon,
    this.clouds = 0,
    this.birds = 0,
    this.peaks = false,
    this.grass,
    this.shade = Shade.soft,
    this.air = Air.none,
    this.rays = const [],
    this.rayColor = const Color(0xFFFFE7B0),
    this.ambient,
    this.glows = const [],
    this.bloom = 0.45,
    this.threshold = 0.82,
    this.tint = const Color(0x00FFFFFF),
    this.saturation = 1.08,
    this.contrast = 1.04,
    this.brightness = 0,
    this.vignette = 0.32,
    this.edge = const Color(0xFF1A1030),
    this.plain = false,
  });

  /// The sky's picture in assets/fx; null leaves the scene's own.
  final String? sky;

  /// Where the sun or the moon stands in the view.
  final Offset? sun, moon;

  /// How many clouds and birds cross the sky.
  final int clouds, birds;

  /// Whether mountains stand behind the scene.
  final bool peaks;

  /// The grass in front, a picture in assets/fx.
  final String? grass;

  final Shade shade;
  final Air air;

  /// Where beams of light fall from: a point, and where on the floor.
  final List<(Offset from, double to, double width)> rays;
  final Color rayColor;

  /// The light everywhere when [glows] are the scene's lights; null draws
  /// the scene as painted.
  final Color? ambient;
  final List<Glow> glows;

  /// The screen's look: see `look.material2d.json`.
  final double bloom, threshold, saturation, contrast, brightness, vignette;

  /// Laid over every colour; its alpha is how strongly.
  final Color tint;

  /// The colour of the darkened corners.
  final Color edge;

  /// Drawn just as painted: a screen to read.
  final bool plain;

  bool get isCutOut => sky != null;

  static Mood of(String scene) => _moods[scene] ?? const Mood();
  static Iterable<String> get scenes => _moods.keys;
}

const _lamp = Color(0xFFFFB45A);

Glow _window(double x) =>
    (x: x, y: 117, radius: 50, color: _lamp, power: 0.34, flickers: false);
Glow _lantern(double x) =>
    (x: x, y: 124, radius: 96, color: _lamp, power: 0.5, flickers: true);

final _moods = <String, Mood>{
  'village_day': const Mood(
    sky: 'sky_day',
    sun: Offset(272, 28),
    clouds: 5,
    birds: 3,
    grass: 'grass_day',
    shade: Shade.sun,
    air: Air.leaves,
    rays: [
      (Offset(276, 26), 150, 34),
      (Offset(276, 26), 214, 22),
      (Offset(276, 26), 70, 40),
    ],
    tint: Color(0x24FFD9A0),
  ),
  'doorstep': const Mood(
    sky: 'sky_day',
    clouds: 3,
    birds: 2,
    grass: 'grass_day',
    shade: Shade.sun,
    air: Air.leaves,
    rays: [(Offset(-20, -10), 120, 40), (Offset(-20, -10), 210, 26)],
    tint: Color(0x30FFD090),
  ),
  'market': const Mood(
    sky: 'sky_day',
    clouds: 4,
    birds: 3,
    shade: Shade.sun,
    air: Air.dust,
    rays: [
      (Offset(330, -16), 200, 34),
      (Offset(330, -16), 110, 28),
      (Offset(330, -16), 270, 16),
    ],
    tint: Color(0x2EFFCF90),
    saturation: 1.14,
  ),
  'hills_no_signal': const Mood(
    sky: 'sky_hills',
    clouds: 5,
    birds: 4,
    peaks: true,
    grass: 'grass_hills',
    shade: Shade.sun,
    air: Air.mist,
    rays: [(Offset(40, -20), 130, 40), (Offset(40, -20), 210, 26)],
    rayColor: Color(0xFFFFE3C4),
    tint: Color(0x24E8D8FF),
    saturation: 1.02,
  ),
  'village_night': Mood(
    sky: 'sky_night',
    moon: const Offset(232, 16),
    clouds: 2,
    grass: 'grass_night',
    air: Air.fireflies,
    ambient: const Color(0xFFB4BEF2),
    glows: [
      for (final x in <double>[48, 96, 198, 250, 294, 380, 432, 532, 582])
        _window(x),
      _lantern(229),
      _lantern(484),
    ],
    bloom: 0.75,
    threshold: 0.74,
    contrast: 1.08,
    saturation: 1.12,
    vignette: 0.55,
    edge: const Color(0xFF050818),
  ),
  'supply_store': const Mood(
    shade: Shade.shiny,
    air: Air.dust,
    rays: [(Offset(67, 2), 67, 46), (Offset(271, 2), 271, 46)],
    rayColor: Color(0xFFFFF6D8),
    tint: Color(0x18E8F6FF),
    threshold: 0.9,
    bloom: 0.35,
  ),
  'supervisor_office': const Mood(
    air: Air.dust,
    rays: [(Offset(50, 40), 118, 54), (Offset(50, 40), 176, 26)],
    ambient: Color(0xFFE6DCE8),
    glows: [
      (
        x: 160,
        y: 14,
        radius: 170,
        color: Color(0xFFFFD9A0),
        power: 0.32,
        flickers: false,
      ),
      (
        x: 290,
        y: 92,
        radius: 60,
        color: Color(0xFFFFC46A),
        power: 0.5,
        flickers: false,
      ),
      (
        x: 240,
        y: 90,
        radius: 56,
        color: Color(0xFF9FD8F0),
        power: 0.3,
        flickers: false,
      ),
    ],
    tint: Color(0x22FFD7A8),
    threshold: 0.88,
  ),
  'control_room': const Mood(
    shade: Shade.shiny,
    air: Air.dust,
    ambient: Color(0xFFA6AED8),
    glows: [
      (
        x: 160,
        y: 60,
        radius: 190,
        color: Color(0xFF9FDCF5),
        power: 0.75,
        flickers: false,
      ),
      (
        x: 43,
        y: 8,
        radius: 120,
        color: Color(0xFFFFE9B8),
        power: 0.45,
        flickers: false,
      ),
      (
        x: 283,
        y: 8,
        radius: 120,
        color: Color(0xFFFFE9B8),
        power: 0.45,
        flickers: false,
      ),
    ],
    rays: [(Offset(43, 2), 43, 40), (Offset(283, 2), 283, 40)],
    bloom: 0.6,
    threshold: 0.8,
    vignette: 0.5,
    edge: Color(0xFF080C20),
  ),
  'dashboard_screen': const Mood(plain: true),
};

/// The view's width, in art pixels.
const viewWidth = 320.0;

/// Where something is drawn that moves [by] times as far as the scene: 0
/// stays with the view, 1 with the scene, more is in front of it.
/// Where a beam that falls on [to] in a view's width of floor falls in a scene
/// of [sceneWidth], and how strongly it shows in the view from [left]. The
/// places belong to the ground, so they stay put when the view moves.
Iterable<(double at, double strength)> beamsOn(
  double to, {
  required double width,
  required double left,
  required double sceneWidth,
}) sync* {
  for (var at = to; at - to < sceneWidth; at += 320) {
    // Fades as it leaves the view, so none starts or stops at once.
    final outside = math.max(left - at, at - left - 320);
    final strength = (1 - outside / (2 * width)).clamp(0.0, 1.0);
    if (strength > 0) yield (at, strength);
  }
}

double parallax(double x, double left, double by) => x + left * (1 - by);

/// [value] wrapped into [from, to).
double wrap(double value, double from, double to) =>
    from + (value - from) % (to - from);

/// A lamp's flicker around 1, the same every time for a [seed].
double flicker(double time, int seed) =>
    1 +
    0.05 * math.sin(time * 9.1 + seed) +
    0.04 * math.sin(time * 14.7 + seed * 2.3) +
    0.05 * math.sin(time * 2.3 + seed * 1.7);
