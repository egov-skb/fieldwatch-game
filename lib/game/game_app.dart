import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:just_game_engine/just_game_engine.dart';

import '../logic/phone.dart';
import '../ui/dashboard_overlay.dart';
import '../ui/leave_overlay.dart';
import '../ui/phone_overlay.dart';
import '../ui/views.dart';
import 'game_boot.dart';
import 'stage.dart';
import 'story.dart';

/// The game: the engine's world, scaled by whole pixels, with the interface
/// over it.
class GameApp extends StatefulWidget {
  const GameApp({super.key});

  @override
  State<GameApp> createState() => _GameAppState();
}

class _GameAppState extends State<GameApp> with SingleTickerProviderStateMixin {
  Engine? _engine;
  Stage? _stage;
  Story? _story;
  Object? _error;
  late final Ticker _ticker = createTicker(_tick);
  Duration _lastTick = Duration.zero;

  /// Around the engine's widget, which only hears keys while it has focus.
  final FocusScopeNode _gameFocus = FocusScopeNode(debugLabel: 'game');

  /// The screens over the game may have taken the focus: walking needs it back.
  void _keepFocus() {
    if (_story?.view is ExploreView && !_gameFocus.hasFocus) {
      _gameFocus.requestFocus();
    }
  }

  void _tick(Duration elapsed) {
    final seconds = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    // A long pause, such as a hidden page, counts as one slow frame.
    _stage?.tick(math.min(seconds, 0.1));
  }

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      final engine = await GameBoot.boot();
      final stage = Stage(engine)
        ..fx.still = WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;
      await stage.load();
      final phone = PhoneFlow.parse(
        await rootBundle.loadString('${PhoneFlow.phoneFolder}/flow.json'),
      );
      final dashboard = PhoneFlow.parse(
        await rootBundle.loadString('${PhoneFlow.dashboardFolder}/flow.json'),
        folder: PhoneFlow.dashboardFolder,
      );
      // The portraits, so that none is blank the first time it shows.
      if (!mounted) return;
      await Future.wait([
        for (final sheet in Story.sheets)
          precacheImage(AssetImage('assets/sprites/$sheet.png'), context),
      ]);
      engine.start();
      if (!mounted) {
        stage.dispose();
        await engine.dispose();
        return;
      }
      final story = Story(stage, phone, dashboard)..addListener(_keepFocus);
      setState(() {
        _engine = engine;
        _stage = stage;
        _story = story;
      });
      HardwareKeyboard.instance.addHandler(_onKey);
      unawaited(_ticker.start());
      unawaited(story.run());
    } catch (e, stack) {
      debugPrint('The game could not start: $e\n$stack');
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _ticker.dispose();
    _gameFocus.dispose();
    _story?.dispose();
    _stage?.dispose();
    _engine?.dispose();
    super.dispose();
  }

  static final _digits = {
    for (final (i, keys) in [
      (LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1),
      (LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2),
      (LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3),
      (LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4),
      (LogicalKeyboardKey.digit5, LogicalKeyboardKey.numpad5),
      (LogicalKeyboardKey.digit6, LogicalKeyboardKey.numpad6),
    ].indexed) ...{keys.$1: i, keys.$2: i},
  };

  static final _confirm = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.keyE,
  };

  /// The interface's keys. Walking is read by the engine's own input.
  bool _onKey(KeyEvent event) {
    final story = _story, stage = _stage;
    if (event is! KeyDownEvent || story == null || stage == null) return false;
    stage.music.wake();
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyN) {
      stage.toggleMusic();
      return false;
    }
    if (key == LogicalKeyboardKey.keyM) {
      stage.toggleMute();
      return false;
    }
    if (key == LogicalKeyboardKey.keyG) {
      stage.fx.toggle();
      return false;
    }
    if (story.asking) {
      if (key == LogicalKeyboardKey.keyC) {
        story.leave();
      } else if (_confirm.contains(key) || key == LogicalKeyboardKey.escape) {
        story.stay();
      }
      return false;
    }
    if (key == LogicalKeyboardKey.keyC) {
      story.askToLeave();
      return false;
    }
    // Not where S moves between options.
    if (key == LogicalKeyboardKey.keyS &&
        (story.view is! DashboardView || story.optionCount < 2)) {
      story.skip();
    }
    switch (story.view) {
      case ExploreView():
        if (_confirm.contains(key)) stage.use();
        if (key == LogicalKeyboardKey.keyF) story.decide();
      case CharacterView()
          when key == LogicalKeyboardKey.arrowDown ||
              key == LogicalKeyboardKey.keyS:
        story.moveRow(down: true);
      case CharacterView()
          when key == LogicalKeyboardKey.arrowUp ||
              key == LogicalKeyboardKey.keyW:
        story.moveRow(down: false);
      case EndingView() when story.optionCount == 0:
        if (_confirm.contains(key)) story.answer(0);
      case CharacterView() || EndingView()
          when key == LogicalKeyboardKey.arrowRight ||
              key == LogicalKeyboardKey.keyD:
        story.moveCursor(1);
      case CharacterView() || EndingView()
          when key == LogicalKeyboardKey.arrowLeft ||
              key == LogicalKeyboardKey.keyA:
        story.moveCursor(-1);
      case ChoiceView() || DashboardView() || CharacterView() || EndingView():
        if (_digits[key] case final index?) {
          story.chooseOption(index);
        } else if (_confirm.contains(key)) {
          story.chooseOption(story.cursor);
        } else if (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.keyS) {
          story.moveCursor(1);
        } else if (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.keyW) {
          story.moveCursor(-1);
        } else if (key == LogicalKeyboardKey.escape ||
            key == LogicalKeyboardKey.backspace) {
          story.goBack();
        }
      case PhoneView(:final step):
        if (step.isChoice) {
          if (_digits[key] case final index?) {
            story.chooseOption(index);
          } else if (key == LogicalKeyboardKey.arrowDown) {
            story.moveCursor(1);
          } else if (key == LogicalKeyboardKey.arrowUp) {
            story.moveCursor(-1);
          }
        }
        if (_confirm.contains(key)) story.answer(story.cursor);
      case EmptyView():
        break;
      case TitleView() || RoleView() || TalkView() || FindingView():
        if (_confirm.contains(key)) story.answer(0);
    }
    return false; // the engine still sees every key
  }

  @override
  Widget build(BuildContext context) {
    final engine = _engine, stage = _stage, story = _story;
    if (engine == null || stage == null || story == null) {
      return Center(
        child: Text(
          _error == null
              ? 'Loading...'
              : 'The game could not start. Reload the page to try again.',
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final ratio = MediaQuery.devicePixelRatioOf(context);
        final fit = math.min(
          constraints.maxWidth * ratio / 320,
          constraints.maxHeight * ratio / 180,
        );
        // Whole device pixels for each art pixel, where one fits at all.
        final scale = (fit >= 1 ? fit.floorToDouble() : fit) / ratio;
        engine.camera.mainCamera.zoom = scale;
        stage
          ..devicePixels = scale * ratio
          ..fx.resized(scale, scale * ratio);
        final width = 320 * scale, height = 180 * scale;
        double snap(double v) => (v * ratio).floorToDouble() / ratio;
        final canvas = Rect.fromLTWH(
          snap((constraints.maxWidth - width) / 2),
          snap((constraints.maxHeight - height) / 2),
          width,
          height,
        );
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => stage.music.wake(),
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: canvas,
                child: ClipRect(
                  child: FocusScope(
                    node: _gameFocus,
                    child: GameWidget(
                      engine: engine,
                      showFPS: false,
                      overlay: FittedBox(
                        child: SizedBox(
                          width: 640,
                          height: 360,
                          child: GameInterface(story: story, stage: stage),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // A phone held upright: under the scene, where nothing else is.
              if (constraints.maxWidth < 600 &&
                  constraints.maxHeight > constraints.maxWidth)
                Positioned(
                  left: 16,
                  right: 16,
                  top: canvas.bottom + 16,
                  child: ListenableBuilder(
                    listenable: story,
                    builder: (context, hint) => switch (story.view) {
                      PhoneView() || DashboardView() => const SizedBox(),
                      _ => hint!,
                    },
                    child: const Text(
                      'Turn your phone sideways for a bigger picture.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
              // Focus stays with the game, or the arrow keys stop walking.
              for (final overlay in [
                PhoneOverlay(story: story, canvas: canvas),
                DashboardOverlay(story: story),
                LeaveOverlay(story: story),
              ])
                Positioned.fill(
                  child: ExcludeFocus(
                    child: Material(
                      type: MaterialType.transparency,
                      child: overlay,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
