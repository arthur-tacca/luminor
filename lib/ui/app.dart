import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import '../platform/immersive.dart';
import '../platform/storage.dart';
import 'game_controller.dart';
import 'game_screen.dart';
import 'palette.dart';
import 'pieces.dart';
import 'setup_screen.dart';

/// Short commit id baked in by the deploy workflow, so a glance at the screen
/// shows which build is running. Local builds show "dev".
const String buildStamp = String.fromEnvironment(
  'BUILD_SHA',
  defaultValue: 'dev',
);

/// Where things are kept between visits.
const String _namesKey = 'names';
const String _gameKey = 'game';

/// Reads what the last visit left behind and builds the app around it.
Future<LuminorApp> openApp({
  required Rules rules,
  required Storage storage,
  required Immersive immersive,
}) async {
  var names = const <String>[];
  try {
    final stored = await storage.read(_namesKey);
    if (stored != null) names = (jsonDecode(stored) as List).cast<String>();
  } on Object {
    // Unreadable names are simply forgotten.
  }
  return LuminorApp(
    rules: rules,
    storage: storage,
    immersive: immersive,
    names: names,
    savedGame: restoreGame(rules, await storage.read(_gameKey)),
  );
}

class LuminorApp extends StatelessWidget {
  const LuminorApp({
    super.key,
    required this.rules,
    required this.storage,
    required this.immersive,
    this.names = const [],
    this.savedGame,
    this.random,
  });

  final Rules rules;
  final Storage storage;
  final Immersive immersive;

  /// The names used last time, in turn order.
  final List<String> names;

  /// An unfinished game from the last visit, if there is one.
  final GameState? savedGame;

  /// The source of shuffles. Tests pass a seeded one.
  final Random? random;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Luminor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: dimTextColour,
          brightness: Brightness.dark,
        ),
      ),
      home: Scaffold(
        backgroundColor: backgroundColour,
        body: _Flow(app: this),
      ),
    );
  }
}

enum _Stage { invitation, setup, game }

/// Moves between the three screens: the full-screen invitation (phones and
/// tablets only), setting up a game, and the game itself.
class _Flow extends StatefulWidget {
  const _Flow({required this.app});

  final LuminorApp app;

  @override
  State<_Flow> createState() => _FlowState();
}

class _FlowState extends State<_Flow> {
  late final Random _random = widget.app.random ?? Random();
  late List<String> _names = widget.app.names;
  late GameState? _saved = widget.app.savedGame;
  GameController? _game;

  late _Stage _stage =
      _immersive.isHandheld && _immersive.isSupported && !_immersive.isActive
      ? _Stage.invitation
      : _Stage.setup;

  Rules get _rules => widget.app.rules;
  Storage get _storage => widget.app.storage;
  Immersive get _immersive => widget.app.immersive;

  @override
  void dispose() {
    _game?.dispose();
    super.dispose();
  }

  void _start(List<String> names) {
    _names = names;
    _storage.write(_namesKey, jsonEncode(names));
    _play(_rules.newGame(names: names, random: _random));
  }

  void _play(GameState state) {
    // A resumed game brings its own players with it.
    _names = [for (final player in state.players) player.name];
    _game?.dispose();
    _game = GameController(_rules, state, onMove: _save);
    _save(state);
    setState(() => _stage = _Stage.game);
  }

  /// Keeps the game after every move, so that reloading the page or coming
  /// back to a closed tab picks it up where it was.
  void _save(GameState state) {
    _saved = state;
    _storage.write(_gameKey, saveGame(_rules, state));
  }

  void _leave() {
    _saved = null;
    _storage.write(_gameKey, null);
    setState(() => _stage = _Stage.setup);
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    final screen = switch (_stage) {
      _Stage.invitation => _Invitation(
        onAccept: () {
          // Full screen has to be asked for while handling the tap itself.
          _immersive.enter();
          setState(() => _stage = _Stage.setup);
        },
      ),
      _Stage.setup => SetupScreen(
        playerCounts: _rules.data.playerCounts,
        names: _names,
        buildStamp: buildStamp,
        canResume: saved != null && !saved.isOver,
        onStart: _start,
        onResume: () => _play(saved!),
      ),
      _Stage.game => GameScreen(
        // A new game gets a new screen, with nothing left on the table.
        key: ObjectKey(_game),
        controller: _game!,
        immersive: _immersive,
        onPlayAgain: () => _start(_names),
        onLeave: _leave,
      ),
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        // The game is laid out for a screen on its side. A phone or tablet
        // held upright is asked to turn; a narrow window on a computer just
        // gets a small board.
        final upright = constraints.maxHeight > constraints.maxWidth;
        final askToTurn =
            upright && _immersive.isHandheld && _stage != _Stage.invitation;
        return Stack(
          fit: StackFit.expand,
          children: [screen, if (askToTurn) const _TurnPrompt()],
        );
      },
    );
  }
}

/// The first screen on a phone or tablet: one tap goes full screen.
class _Invitation extends StatelessWidget {
  const _Invitation({required this.onAccept});

  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: 'Play full screen',
      onTap: onAccept,
      child: ColoredBox(
        color: backgroundColour,
        child: Center(
          child: FractionallySizedBox(
            widthFactor: 0.8,
            heightFactor: 0.6,
            child: FittedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Luminor',
                    style: TextStyle(
                      fontSize: 56,
                      fontWeight: FontWeight.w700,
                      color: textColour,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: accentColour,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Tap to play full screen',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: inkColour,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Covers the app while a phone or tablet is held upright.
class _TurnPrompt extends StatelessWidget {
  const _TurnPrompt();

  @override
  Widget build(BuildContext context) {
    return BlockSemantics(
      child: Tappable(
        label: 'Turn your device sideways to play',
        child: ColoredBox(
          color: backgroundColour,
          child: Center(
            child: FractionallySizedBox(
              widthFactor: 0.8,
              child: FittedBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.screen_rotation, size: 64, color: accentColour),
                    SizedBox(height: 12),
                    Text(
                      'Turn your device sideways to play',
                      style: TextStyle(fontSize: 22, color: textColour),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
