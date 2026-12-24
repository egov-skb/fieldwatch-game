import 'dart:math' as math;

import 'package:flutter/painting.dart' show Offset;
import 'package:just_game_engine/just_game_engine.dart';

/// Someone the player walks left and right, with the arrow keys, A and D, or
/// by tapping a place to walk to.
class WalkerComponent extends Component {
  WalkerComponent({required this.x, required this.minX, required this.maxX});

  /// Where the walker is, in art pixels. The transform gets it rounded, so
  /// the sprite stays on whole pixels.
  double x;
  double minX;
  double maxX;

  /// Where a tap sent the walker; null when nowhere.
  double? targetX;

  /// Off while something is being said or chosen.
  bool enabled = false;

  /// Called once when [targetX] is reached.
  void Function()? onArrived;
}

/// Moves the [WalkerComponent] and plays its walk or idle clip.
class WalkSystem extends System {
  /// Called for each step taken: where, which way and for how long.
  void Function(double x, double direction, double deltaTime)? onStep;

  /// Art pixels a second.
  static const double speed = 84;

  @override
  int get priority => SystemPriorities.playerControl;

  @override
  List<Type> get requiredComponents => const [
    WalkerComponent,
    InputComponent,
    TransformComponent,
    SpriteAnimationComponent,
  ];

  @override
  void update(double deltaTime) {
    void Function()? arrived;
    for (final entity in entities) {
      final walker = entity.getComponent<WalkerComponent>()!;
      if (!walker.enabled) continue;
      final sprite = entity.getComponent<SpriteAnimationComponent>()!;
      var direction = entity.getComponent<InputComponent>()!.vector('move').dx;
      if (direction.abs() > 0.2) {
        walker.targetX = null; // the keys win over an earlier tap
        direction = direction.sign;
      } else {
        direction = 0;
      }

      final target = walker.targetX?.clamp(walker.minX, walker.maxX);
      final step = speed * deltaTime;
      if (target != null) {
        final gap = target - walker.x;
        if (gap.abs() <= step) {
          walker
            ..x = target.toDouble()
            ..targetX = null;
          arrived = walker.onArrived;
        } else {
          direction = gap.sign;
        }
      }

      walker.x = (walker.x + direction * step).clamp(walker.minX, walker.maxX);
      if (direction == 0) {
        sprite.switchClip('idle');
      } else {
        sprite
          ..switchClip('walk')
          ..playingFlipX = direction < 0;
        onStep?.call(walker.x, direction, deltaTime);
      }
      entity.getComponent<TransformComponent>()!.position.x = walker.x
          .roundToDouble();
    }
    // After the loop: arriving may change the scene.
    arrived?.call();
  }
}

/// Bobs a clue's marker up and down by whole art pixels.
class BobComponent extends Component {
  BobComponent(this.baseY);

  final double baseY;
  double time = 0;
}

class BobSystem extends System {
  @override
  int get priority => SystemPriorities.effects;

  @override
  List<Type> get requiredComponents => const [BobComponent, TransformComponent];

  @override
  void update(double deltaTime) {
    for (final entity in entities) {
      final bob = entity.getComponent<BobComponent>()!..time += deltaTime;
      entity.getComponent<TransformComponent>()!.position.y =
          bob.baseY + (math.sin(bob.time * 4) * 2).roundToDouble();
    }
  }
}

/// Keeps the view on the walker, and inside the scene.
class StageCameraSystem extends System {
  StageCameraSystem(this.engine);

  static const double viewWidth = 320;
  static const double viewHeight = 180;

  final Engine engine;

  /// The scene's width in art pixels; its height is always [viewHeight].
  double sceneWidth = viewWidth;

  @override
  int get priority => SystemPriorities.camera;

  @override
  List<Type> get requiredComponents => const [WalkerComponent];

  @override
  void update(double deltaTime) {
    var x = viewWidth / 2;
    for (final entity in entities) {
      x = entity.getComponent<WalkerComponent>()!.x;
    }
    lookAt(x);
  }

  void lookAt(double x) {
    engine.camera.mainCamera.position = Offset(
      x.clamp(viewWidth / 2, sceneWidth - viewWidth / 2).roundToDouble(),
      viewHeight / 2,
    );
  }
}
