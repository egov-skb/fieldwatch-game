import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:just_game_engine/just_game_engine.dart';

import '../game/stage_systems.dart';
import 'moods.dart';
import 'scene_painter.dart';

/// Marks someone whose shadow is drawn.
class CastsShadow extends Component {}

/// What the player did, as the effects see it.
enum Cheer { clue, good, think, closed, end }

/// The light, air and look laid over a scene: everything here can be turned
/// off ([enabled]) and the game plays the same.
class StageFx {
  StageFx(this.engine);

  final Engine engine;

  /// Turned off with G or the sparkle button.
  final ValueNotifier<bool> enabled = ValueNotifier(true);

  /// The device asks for less motion: light and colour stay, but nothing
  /// drifts, sways or bursts.
  bool still = false;

  final Map<String, ui.Image> _images = {};
  final List<Entity> _own = [];
  final List<(Light2DComponent, Glow)> _lights = [];
  final math.Random _random = math.Random(7);

  String? _scene;
  Mood mood = const Mood();
  ScreenMaterialComponent? _look;
  double time = 0;

  /// How many device pixels an art pixel is wide, and logical ones.
  double devicePixels = 1, zoom = 1;

  double _flash = 0;
  double _stepDust = 0;

  static const _pictures = [
    'sky_day', 'sky_night', 'sky_hills', 'sun', 'moon', 'cloud_a', 'cloud_b',
    'cloud_c', 'peaks', 'grass_day', 'grass_night', 'grass_hills', //
  ];

  static String _near(String scene) => 'assets/fx/${scene}_near.png';
  static const _lookFile = 'assets/fx/look.material2d.json';

  Future<void> load() async {
    await Future.wait([
      for (final name in _pictures)
        engine.assets.loadImage('assets/fx/$name.png').then((asset) {
          if (asset.image case final image?) _images[name] = image;
        }),
      for (final scene in Mood.scenes)
        if (Mood.of(scene).isCutOut)
          engine.assets.loadImage(_near(scene)).then((asset) {
            if (asset.image case final image?) _images[scene] = image;
          }),
    ]);
    // Read ahead, so the first scene has its look from the first frame.
    engine.world.context.material2DLibrary
      ..fileOf(_lookFile)
      ..screenProgram
      ..lightingProgram;
  }

  ui.Image? image(String name) => _images[name];

  /// The scene's width in art pixels.
  double get sceneWidth =>
      engine.world.getSystem<StageCameraSystem>()!.sceneWidth;

  /// The left edge of the view in the scene.
  double get left => engine.camera.mainCamera.position.dx - viewWidth / 2;

  /// To the nearest pixel of the screen, so moving things stay sharp.
  double snap(double v) => (v * devicePixels).roundToDouble() / devicePixels;

  /// Dresses the scene just loaded.
  void show(String scene) {
    _own.clear(); // went with the scene
    _lights.clear();
    _look = null;
    _scene = scene;
    _flash = 0;
    mood = Mood.of(scene);
    if (enabled.value) _dress();
  }

  void toggle() {
    enabled.value = !enabled.value;
    if (_scene == null) return;
    if (enabled.value) {
      _dress();
      return;
    }
    for (final entity in _own) {
      engine.world.destroyEntity(entity);
    }
    _own.clear();
    _lights.clear();
    _look = null;
    _setBackground('assets/environments/$_scene.png');
  }

  void _setBackground(String path) {
    for (final entity in engine.world.query([SpriteComponent])) {
      entity.getComponent<SpriteComponent>()!.spritePath = path;
    }
  }

  Entity _add(String name, List<Component> components) {
    final entity = engine.world.createEntityWithComponents(
      components,
      name: 'fx $name',
    );
    _own.add(entity);
    return entity;
  }

  void _paint(
    String name,
    void Function(Canvas) paint, {
    int layer = 0,
    int zOrder = 0,
  }) => _add(name, [
    TransformComponent(),
    RenderableComponent(
      renderable: CustomRenderable(onRender: (canvas, _) => paint(canvas)),
    ),
    LayerComponent(layer: layer, zOrder: zOrder),
  ]);

  void _dress() {
    if (mood.plain) return;
    final painter = ScenePainter(this);
    if (mood.isCutOut && _images.containsKey(_scene)) {
      _setBackground(_near(_scene!));
      _paint('sky', painter.sky, layer: -30);
    }
    _paint('shadows', painter.shadows, layer: -5);
    _paint('air', painter.air, zOrder: 80);
    if (mood.grass != null && !still) {
      _paint('grass', painter.grass, zOrder: 95);
    }
    _look = ScreenMaterialComponent(material: _lookFile);
    _add('look', [_look!]);
    _tune();
    if (mood.ambient case final ambient?) {
      _add('ambient', [Lighting2DComponent(ambient: ambient)]);
      for (final glow in mood.glows) {
        final light = Light2DComponent(
          color: glow.color,
          intensity: glow.power,
          radius: glow.radius,
          height: 60,
          falloff: 1.4,
          castShadows: false,
        );
        _add('light', [
          TransformComponent(position: Vector3(glow.x, glow.y, 0)),
          light,
        ]);
        _lights.add((light, glow));
      }
    }
    if (!still) _fillAir();
  }

  /// Hands the scene's look to the screen's material.
  void _tune() {
    final look = _look;
    if (look == null) return;
    look
      ..set('bloom.amount', mood.bloom + _flash * 0.9)
      ..set('bloom.threshold', mood.threshold - _flash * 0.12)
      ..set('bloom.radius', (7 * zoom).clamp(4.0, 64.0))
      ..set('grade.brightness', mood.brightness + _flash * 0.03)
      ..set('grade.contrast', mood.contrast)
      ..set('grade.saturation', mood.saturation)
      ..set('grade.tint', mood.tint.toARGB32())
      ..set('vignette.amount', mood.vignette)
      ..set('vignette.color', mood.edge.toARGB32());
  }

  // ── What floats and bursts ────────────────────────────────────────────

  void _fillAir() {
    switch (mood.air) {
      case Air.leaves:
        for (final color in const [Color(0xFF7FB65A), Color(0xFFE3A548)]) {
          _add('leaves', [
            TransformComponent(position: Vector3(330, 60, 0)),
            Particles2DComponent(
              maxParticles: 24,
              rate: 0.9,
              prewarm: 12,
              lifetime: 11,
              direction: math.pi * 0.9,
              spread: 0.5,
              speed: 26,
              speedVariation: 9,
              spin: 1.6,
              spinVariation: 1.6,
              startSize: 2.4,
              endSize: 2.4,
              sizeVariation: 0.5,
              startColor: color,
              endColor: color.withValues(alpha: 0.7),
              gravity: const Offset(-1, 1.4),
              areaWidth: 640,
              areaHeight: 90,
              shape: Particle2DShape.square,
            ),
            LayerComponent(zOrder: 70),
          ]);
        }
      case Air.dust:
        _add('dust', [
          TransformComponent(position: Vector3(160, 90, 0)),
          Particles2DComponent(
            maxParticles: 60,
            rate: 5,
            prewarm: 8,
            lifetime: 8,
            direction: -math.pi / 3,
            spread: math.pi * 2,
            speed: 3,
            speedVariation: 2,
            startSize: 1.1,
            endSize: 0.7,
            sizeVariation: 0.4,
            startColor: const Color(0x9EFFF1CC),
            endColor: const Color(0x00FFF1CC),
            areaWidth: 320,
            areaHeight: 130,
          ),
          LayerComponent(zOrder: 70),
        ]);
      case Air.fireflies || Air.mist || Air.none:
        break; // painted: see ScenePainter.air
    }
  }

  /// One puff or shower of particles at a place; it cleans up after itself.
  void _burst(
    Offset at, {
    required int count,
    required List<Color> colors,
    double speed = 60,
    double lifetime = 0.8,
    double size = 2,
    double direction = -math.pi / 2,
    double spread = math.pi * 2,
    double gravity = 60,
    double drag = 1.5,
    double spin = 0,
    double areaWidth = 0,
    double areaHeight = 0,
    double duration = 0,
    int zOrder = 85,
    Particle2DShape shape = Particle2DShape.square,
  }) {
    for (final color in colors) {
      engine.world.createEntityWithComponents([
        TransformComponent(position: Vector3(at.dx, at.dy, 0)),
        Particles2DComponent(
          maxParticles: 200,
          rate: duration > 0 ? count / colors.length / duration : 0,
          burst: duration > 0 ? 0 : (count / colors.length).ceil(),
          duration: duration,
          lifetime: lifetime,
          lifetimeVariation: lifetime * 0.35,
          direction: direction,
          spread: spread,
          speed: speed,
          speedVariation: speed * 0.45,
          spin: spin,
          spinVariation: spin,
          startSize: size,
          endSize: size * 0.4,
          sizeVariation: size * 0.3,
          startColor: color,
          endColor: color.withValues(alpha: 0),
          gravity: Offset(0, gravity),
          drag: drag,
          areaWidth: areaWidth,
          areaHeight: areaHeight,
          shape: shape,
          removeEntityWhenComplete: true,
        ),
        LayerComponent(zOrder: zOrder),
      ], name: 'fx burst');
    }
  }

  /// Answers what the player did with light.
  void cheer(Cheer what, {Offset? at}) {
    if (!enabled.value || mood.plain) return;
    final centre = at ?? Offset(left + viewWidth / 2, 110);
    switch (what) {
      case Cheer.clue:
        _flash = 0.35;
      case Cheer.good || Cheer.closed:
        _flash = 0.8;
      case Cheer.end:
        _flash = 1;
      case Cheer.think:
        return;
    }
    if (still) return;
    switch (what) {
      case Cheer.clue:
        _burst(
          centre,
          count: 18,
          colors: const [Color(0xFFFFC933), Color(0xFFFFF3B8)],
          speed: 52,
          lifetime: 1,
          size: 5,
          gravity: 20,
          shape: Particle2DShape.star,
        );
      case Cheer.good:
        _burst(
          centre,
          count: 34,
          colors: const [
            Color(0xFFFFC22E),
            Color(0xFF1FA968),
            Color(0xFFF47738),
          ],
          speed: 90,
          lifetime: 1.4,
          size: 6,
          gravity: 70,
          shape: Particle2DShape.star,
        );
      case Cheer.closed:
        _burst(
          centre,
          count: 30,
          colors: const [Color(0xFF39C882), Color(0xFFC8FFDF)],
          speed: 66,
          lifetime: 1.4,
          size: 4,
          gravity: -14,
        );
      case Cheer.end:
        _burst(
          Offset(left + viewWidth / 2, -8),
          count: 260,
          colors: const [
            Color(0xFFF47738), Color(0xFFFFD166), Color(0xFF39A9C8),
            Color(0xFF39C882), Color(0xFFE86F9A), //
          ],
          speed: 26,
          lifetime: 5,
          size: 3.4,
          direction: math.pi / 2,
          spread: 1.2,
          gravity: 16,
          drag: 0.4,
          spin: 5,
          areaWidth: viewWidth,
          duration: 5,
        );
      case Cheer.think:
        break;
    }
  }

  /// Once a fixed step.
  void update(double dt) {
    if (!still) time += dt;
    if (_flash > 0) {
      _flash = math.max(0, _flash - dt * 1.6);
      _tune();
    }
    for (final (i, (light, glow)) in _lights.indexed) {
      if (glow.flickers && !still) {
        light.intensity = glow.power * flicker(time, i);
      }
    }
  }

  /// A step at [x]: dust behind the feet, outdoors.
  void walked(double x, double direction, double dt) {
    if (!enabled.value || still || !mood.isCutOut) return;
    _stepDust += dt;
    if (_stepDust < 0.2) return;
    _stepDust = 0;
    final night = mood.moon != null;
    _burst(
      Offset(x - direction * 5 + _random.nextDouble() * 3, 163),
      count: 4,
      colors: [night ? const Color(0x99847A90) : const Color(0xB8F0D9AE)],
      speed: 11,
      lifetime: 0.55,
      size: 2.6,
      direction: direction > 0 ? -math.pi * 0.85 : -math.pi * 0.15,
      spread: 0.9,
      gravity: -4,
      zOrder: 49,
      shape: Particle2DShape.circle,
    );
  }

  /// When the window is resized.
  void resized(double zoom, double devicePixels) {
    if (this.zoom == zoom && this.devicePixels == devicePixels) return;
    this.zoom = zoom;
    this.devicePixels = devicePixels;
    _tune();
  }

  void dispose() => enabled.dispose();
}

/// Runs [StageFx] with the world.
class FxSystem extends System {
  FxSystem(this.fx);

  final StageFx fx;

  @override
  int get priority => SystemPriorities.effects;

  @override
  List<Type> get requiredComponents => const [];

  @override
  void update(double deltaTime) => fx.update(deltaTime);
}
