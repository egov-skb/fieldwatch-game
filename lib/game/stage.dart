import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color, Offset;
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_game_engine/just_game_engine.dart';

import '../fx/stage_fx.dart';
import 'music.dart';
import 'stage_systems.dart';

/// A place in a scene the player can walk to and use.
class Hotspot {
  Hotspot({required this.id, required this.x, required this.label});

  final int id;
  final double x;
  final String label;
}

/// The sounds, by what they mean.
enum Sound { tap, clue, good, think, end }

/// The world as the story sees it: a scene, the people in it, and the places
/// to walk to. The only part of the game that touches the engine's entities.
class Stage {
  Stage(this.engine);

  final Engine engine;

  /// The light, shadows and particles over the scene.
  late final StageFx fx = StageFx(engine);

  late final Music music = Music(EngineLoops(engine.audio));

  /// Character art is 48x56 with the feet on row 52; people stand on row 164
  /// of a scene, so a sprite's centre is here.
  static const double _standY = 164 - 52 + 28;

  /// Even to the eye, not to the engine: it draws sprites of an even scale
  /// together as an atlas, and Flutter's web renderer always smooths those
  /// (CanvasKit's drawAtlas takes no sampling options). One drawn on its own
  /// keeps its pixels square.
  static final _crisp = Vector3(1, 1.000001, 1);

  /// Tick is small: half everyone's size, or the closest to it that still
  /// gives each of Tick's pixels a whole number of the screen's.
  static double tickScale(double devicePixels) => devicePixels < 2
      ? 0.5
      : (devicePixels / 2).roundToDouble() / devicePixels;

  /// How many of the screen's pixels an art pixel is wide.
  double devicePixels = 0;
  double _tickSizedFor = -1;

  void _sizeTick() {
    final tick = _actors['tick']?.getComponent<TransformComponent>();
    if (tick == null) return;
    final scale = tickScale(devicePixels);
    // The feet stay on row 164: they are 24 rows under the sprite's centre.
    tick
      ..position.setValues(tick.position.x, 164 - 24 * scale, 0)
      ..scale.setValues(scale, scale * 1.000001, 1);
    _tickSizedFor = devicePixels;
  }

  static const double _reach = 24;
  static const double _tapReach = 26;

  static const _cast = [
    'worker',
    'caregiver',
    'aisha',
    'ravi',
    'meera',
    'samuel',
    'tick',
    'flag', //
  ];

  /// What the player is close enough to use.
  final ValueNotifier<Hotspot?> near = ValueNotifier(null);

  /// Which sides of the view hide a place that is not used yet.
  final ValueNotifier<({bool left, bool right})> beyond = ValueNotifier(
    _nothingBeyond,
  );
  static const _nothingBeyond = (left: false, right: false);

  final Map<String, Entity> _actors = {};
  final Map<int, Entity> _markers = {};
  final Map<String, String> _scenes = {};
  List<Hotspot> _hotspots = const [];
  Set<int> _used = const {};
  WalkerComponent? _walker;
  Completer<Hotspot?>? _exploring;
  final Stopwatch _exploringFor = Stopwatch();

  /// A key pressed twice on the last screen is not meant for the place the
  /// player happens to stand at when the next one opens.
  static const _settle = Duration(milliseconds: 350);
  Hotspot? _headingFor;

  /// Reads everything the game shows, so no scene appears half drawn.
  Future<void> load() async {
    engine.input.loadAsset(InputActionAsset.parse(_inputAsset));
    engine.rendering.backgroundColor = const Color(0xFF1F1A2E);
    engine.camera.mainCamera.pixelArtUnit = 1;
    final names = await SceneLoader.loadManifest();
    await Future.wait([
      for (final name in names) ...[
        rootBundle
            .loadString(SceneAssets.pathFor(name))
            .then((json) => _scenes[name] = json),
        engine.assets.loadImage('assets/environments/$name.png'),
      ],
      for (final name in [..._cast, 'marker'])
        engine.assets.loadImage('assets/sprites/$name.png'),
      fx.load(),
    ]);
    engine.world
      ..addSystem(ParticleSystem())
      ..addSystem(FxSystem(fx));
    engine.world.getSystem<WalkSystem>()!.onStep = fx.walked;
  }

  StageCameraSystem get _camera => engine.world.getSystem<StageCameraSystem>()!;

  /// Clears the stage and shows the scene [name].
  void show(String name) {
    assert(_exploring == null, 'a scene changed while the player explores it');
    engine.world.destroyAllEntities();
    _actors.clear();
    _markers.clear();
    _hotspots = const [];
    _walker = null;
    near.value = null;
    SceneLoader.loadString(engine.world, _scenes[name]!);
    for (final entity in engine.world.query([SpriteComponent])) {
      entity.getComponent<TransformComponent>()?.scale.setFrom(_crisp);
    }
    fx.show(name);
    music.scene(name);
    final wide = name.startsWith('village') || name == 'hills_no_signal';
    _camera
      ..sceneWidth = wide ? 640 : 320
      ..lookAt(0);
  }

  /// Puts someone in the scene. [name] is their sheet's.
  void add(
    String name,
    double x, {
    String clip = 'idle',
    bool faceLeft = false,
  }) {
    _actors[name] = engine.world.createEntityWithComponents([
      TransformComponent(position: Vector3(x, _standY, 0), scale: _crisp),
      SpriteAnimationComponent(
        atlasPath: 'assets/sprites/$name.json',
        clip: clip,
        flipX: faceLeft,
      ),
      LayerComponent(zOrder: _actors.length),
      CastsShadow(),
    ], name: name);
    if (name == 'tick') _sizeTick();
  }

  /// Puts the person the player moves in the scene.
  void addPlayer(String name, double x) {
    add(name, x);
    final walker = WalkerComponent(
      x: x,
      minX: 16,
      maxX: _camera.sceneWidth - 16,
    );
    _walker = walker;
    _actors[name]!
      ..addComponent(walker)
      ..addComponent(InputComponent())
      ..getComponent<LayerComponent>()!.zOrder = 50;
    _camera.lookAt(x);
  }

  void play(String name, String clip) {
    _actors[name]?.getComponent<SpriteAnimationComponent>()?.switchClip(clip);
    if (clip == 'closed') fx.cheer(Cheer.closed, at: _above(name));
  }

  /// Over someone's head, or null when they are not here.
  Offset? _above(String name) {
    final at = _actors[name]?.getComponent<TransformComponent>();
    return at == null ? null : Offset(at.position.x, at.position.y - 14);
  }

  /// Everyone else goes back to idle while [name] talks.
  void talk(String? name) {
    for (final actor in _actors.entries) {
      if (actor.key == 'flag') continue;
      play(actor.key, actor.key == name ? 'talk' : 'idle');
    }
  }

  /// Marks the places to use, each with a magnifier over it, or a tick when
  /// it is one of [used].
  void setHotspots(List<Hotspot> hotspots, {Set<int> used = const {}}) {
    for (final marker in _markers.values) {
      engine.world.destroyEntity(marker);
    }
    _markers.clear();
    _hotspots = hotspots;
    _used = used;
    for (final h in hotspots) {
      _markers[h.id] = engine.world.createEntityWithComponents([
        TransformComponent(position: Vector3(h.x, 104, 0), scale: _crisp),
        SpriteAnimationComponent(
          atlasPath: 'assets/sprites/marker.json',
          clip: used.contains(h.id) ? 'seen' : 'look',
        ),
        if (!used.contains(h.id)) BobComponent(104),
        LayerComponent(zOrder: 90),
      ], name: 'marker ${h.id}');
    }
  }

  // ── Exploring ─────────────────────────────────────────────────────────

  bool get isExploring => _exploring != null;

  /// Lets the player walk until they use a hotspot, or [leave] is called
  /// (null).
  Future<Hotspot?> explore() async {
    final completer = _exploring = Completer<Hotspot?>();
    _exploringFor
      ..reset()
      ..start();
    _walker!
      ..enabled = true
      ..targetX = null
      ..onArrived = _arrived;
    try {
      return await completer.future;
    } finally {
      _exploring = null;
      _headingFor = null;
      near.value = null;
      beyond.value = _nothingBeyond;
      _walker
        ?..enabled = false
        ..targetX = null;
      talk(null);
    }
  }

  void _finish(Hotspot? result) {
    final exploring = _exploring;
    if (exploring != null && !exploring.isCompleted) {
      exploring.complete(result);
    }
  }

  void leave() => _finish(null);

  /// Uses the hotspot the player stands at.
  void use() {
    final hotspot = near.value;
    if (hotspot != null && _exploringFor.elapsed >= _settle) _finish(hotspot);
  }

  /// A tap at [x], in art pixels from the left of the view: walk there, and
  /// use the hotspot there, if any.
  void tapAt(double x) {
    final walker = _walker;
    if (_exploring == null || walker == null) return;
    final sceneX =
        x +
        engine.camera.mainCamera.position.dx -
        StageCameraSystem.viewWidth / 2;
    _headingFor = _closest(sceneX, _tapReach);
    walker.targetX = _headingFor?.x ?? sceneX;
  }

  /// Walks to the closest place not used yet, and uses it.
  void walkToNext() {
    final walker = _walker;
    if (_exploring == null || walker == null) return;
    final todo = _hotspots.where((h) => !_used.contains(h.id)).toList()
      ..sort(
        (a, b) => (a.x - walker.x).abs().compareTo((b.x - walker.x).abs()),
      );
    if (todo.isEmpty) return;
    _headingFor = todo.first;
    walker.targetX = todo.first.x;
  }

  /// Puts the walker at the closest place not used yet, and uses it.
  void skipWalk() {
    final walker = _walker;
    if (walker == null || _exploringFor.elapsed < _settle) return;
    walkToNext();
    final target = _headingFor;
    if (_exploring == null || target == null) return;
    walker.x = target.x;
    _finish(target);
  }

  void _arrived() {
    final hotspot = _headingFor;
    if (hotspot != null) _finish(hotspot);
  }

  Hotspot? _closest(double x, double reach) {
    Hotspot? best;
    for (final h in _hotspots) {
      final gap = (h.x - x).abs();
      if (gap <= reach && (best == null || gap < (best.x - x).abs())) best = h;
    }
    return best;
  }

  /// Once a frame, from the game's widget, [seconds] after the last one.
  void tick(double seconds) {
    music.tick(seconds);
    if (_tickSizedFor != devicePixels) _sizeTick();
    final walker = _walker;
    if (_exploring == null || walker == null) return;
    near.value = _closest(walker.x, _reach);
    final view = engine.camera.mainCamera.position.dx;
    const half = StageCameraSystem.viewWidth / 2;
    final todo = _hotspots.where((h) => !_used.contains(h.id));
    beyond.value = (
      left: todo.any((h) => h.x < view - half),
      right: todo.any((h) => h.x > view + half),
    );
    if (walker.targetX == null) _headingFor = null;
  }

  // ── Sound ─────────────────────────────────────────────────────────────

  final ValueNotifier<bool> muted = ValueNotifier(false);

  /// All sound, the music too.
  void toggleMute() {
    muted.value = !muted.value;
    muted.value ? engine.audio.mute() : engine.audio.unmute();
  }

  /// The music alone. With all sound off, asking for it brings sound back.
  void toggleMusic() {
    if (muted.value) {
      toggleMute();
      if (!music.on.value) music.toggle();
    } else {
      music.toggle();
    }
  }

  void sound(Sound sound) {
    switch (sound) {
      case Sound.clue:
        final x = near.value?.x ?? _walker?.x;
        fx.cheer(Cheer.clue, at: x == null ? null : Offset(x, 104));
      case Sound.good:
        // A closed flag has its own.
        if (!_flagClosed) fx.cheer(Cheer.good, at: _above('tick'));
      case Sound.end:
        fx.cheer(Cheer.end);
      case Sound.tap || Sound.think:
        break;
    }
    if (muted.value) return;
    unawaited(
      engine.sfx
          .play('assets/audio/${sound.name}.wav')
          .then<void>(
            (_) {},
            onError: (Object e) => debugPrint('No sound: $e'),
          ),
    );
  }

  bool get _flagClosed =>
      _actors['flag']?.getComponent<SpriteAnimationComponent>()?.playingClip ==
      'closed';

  void dispose() {
    fx.dispose();
    music.dispose();
    near.dispose();
    beyond.dispose();
    muted.dispose();
  }
}

/// Walking; every other key is the interface's (see `GameScreen`).
const _inputAsset = '''
{
  "format": "just_inputs", "version": 3, "nextId": 9, "name": "fieldwatch",
  "maps": [{"id": "m1", "name": "player", "actions": [
    {"id": "a1", "name": "move", "type": "vector2", "bindings": [
      {"id": "b1", "composite": "2DVector", "parts": [
        {"id": "b2", "part": "left", "path": "<Keyboard>/leftArrow"},
        {"id": "b3", "part": "right", "path": "<Keyboard>/rightArrow"}]},
      {"id": "b4", "composite": "2DVector", "parts": [
        {"id": "b5", "part": "left", "path": "<Keyboard>/a"},
        {"id": "b6", "part": "right", "path": "<Keyboard>/d"}]}
    ]}
  ]}]
}
''';
