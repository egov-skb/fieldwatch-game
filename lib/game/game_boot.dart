import 'package:just_game_engine/just_game_engine.dart';

import 'stage_systems.dart';
import 'store_extensions.g.dart';

/// Brings up the engine: shared by the game and the editor, so both run the
/// same world.
abstract final class GameBoot {
  /// Makes and initialises an engine with the game's systems. Each call
  /// makes a new one; the caller disposes it.
  static Future<Engine> boot() async {
    final engine = Engine(config: config);
    await engine.initialize();
    registerSystems(engine);
    return engine;
  }

  /// What the game teaches its engine: the components a level can hold.
  static const extensions = <ContextExtension>[...storeExtensions];

  static const config = EngineConfig(
    extensions: extensions,
    defaultSystems: DefaultSystems.all,
  );

  /// The game's own systems, added to the standard ones.
  static List<System> systems(Engine engine) => [
    WalkSystem(),
    BobSystem(),
    StageCameraSystem(engine),
  ];

  /// Adds [systems] to [engine]'s world.
  static void registerSystems(Engine engine) =>
      systems(engine).forEach(engine.world.addSystem);

  /// Adds the [systems] the world doesn't have yet: after a hot reload, a
  /// new system runs without a restart.
  static void addMissingSystems(Engine engine) {
    final running = {for (final s in engine.world.systems) s.runtimeType};
    for (final system in systems(engine)) {
      if (!running.contains(system.runtimeType)) {
        engine.world.addSystem(system);
      }
    }
  }

  /// People are placed by the story, not by spawn points in the scenes.
  static List<Spawner> get spawners => const [];
}
