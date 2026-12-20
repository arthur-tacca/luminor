import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import '../platform/game_lock.dart';
import '../platform/immersive.dart';
import '../platform/storage.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'game_controller.dart';
import 'game_screen.dart';
import 'palette.dart';
import 'setup_screen.dart';

/// Short commit id baked in by the deploy workflow, so a glance at the screen
/// shows which build is running. Local builds show "dev".
const String buildStamp = String.fromEnvironment(
  'BUILD_SHA',
  defaultValue: 'dev',
);

/// Where things are kept between visits.
const String _namesKey = 'names';
const String _avatarsKey = 'avatars';
const String _gameKey = 'game';
const String _stagingKey = 'staging';

/// Reads what the last visit left behind and builds the app around it.
Future<LuminorApp> openApp({
  required Rules rules,
  required Storage storage,
  required Immersive immersive,
}) async {
  var names = const <String>[];
  var avatars = const <int>[];
  try {
    final stored = await storage.read(_namesKey);
    if (stored != null) names = (jsonDecode(stored) as List).cast<String>();
    final pictures = await storage.read(_avatarsKey);
    if (pictures != null) {
      avatars = [
        for (final avatar in jsonDecode(pictures) as List)
          (avatar as num).toInt(),
      ];
    }
  } on Object {
    // Unreadable names and avatars are simply forgotten.
  }
  final staging = await storage.read(_stagingKey);
  return LuminorApp(
    rules: rules,
    storage: storage,
    immersive: immersive,
    names: names,
    avatars: avatars,
    savedGame: restoreGame(rules, await storage.read(_gameKey)),
    staging: StagingStyle.values.asNameMap()[staging] ?? StagingStyle.beside,
  );
}

/// The page. The game is open in one tab at a time, its set-up screen
/// included: this is the app where this tab has the game, and until then
/// only word that it is open in another.
///
/// A tab that is waiting carries on by itself when the other is closed. It
/// reads what is kept then and not before, so that it has what the other
/// left.
class OneTab extends StatefulWidget {
  const OneTab({super.key, required this.lock, required this.open, this.app});

  /// What says which tab has the game.
  final GameLock lock;

  /// Reads what is kept and builds the app around it.
  final Future<Widget> Function() open;

  /// The app, where this tab had the game from the start.
  final Widget? app;

  @override
  State<OneTab> createState() => _OneTabState();
}

class _OneTabState extends State<OneTab> {
  late Widget? _app = widget.app;

  @override
  void initState() {
    super.initState();
    if (_app == null) _wait();
  }

  Future<void> _wait() async {
    await widget.lock.take();
    final app = await widget.open();
    if (mounted) setState(() => _app = app);
  }

  @override
  Widget build(BuildContext context) =>
      _app ?? const _Shell(child: _Elsewhere());
}

/// What every screen is drawn in.
class _Shell extends StatelessWidget {
  const _Shell({required this.child});

  final Widget child;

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
      home: Scaffold(backgroundColor: backgroundColour, body: child),
    );
  }
}

/// All that a tab shows while the game is open in another. There is nothing
/// to press: it carries on by itself when the other is closed.
class _Elsewhere extends StatelessWidget {
  const _Elsewhere();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: backgroundColour,
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.8,
          heightFactor: 0.7,
          child: FittedBox(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Luminor',
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w700,
                    color: textColour,
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'Game is open on another tab.',
                  style: TextStyle(fontSize: 22, color: textColour),
                ),
                SizedBox(height: 6),
                Text(
                  'Close that tab to play here.',
                  style: TextStyle(fontSize: 22, color: textColour),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LuminorApp extends StatelessWidget {
  const LuminorApp({
    super.key,
    required this.rules,
    required this.storage,
    required this.immersive,
    this.names = const [],
    this.avatars = const [],
    this.savedGame,
    this.staging = StagingStyle.beside,
    this.random,
  });

  final Rules rules;
  final Storage storage;
  final Immersive immersive;

  /// The names used last time, in turn order, and the avatars those players
  /// had.
  final List<String> names;
  final List<int> avatars;

  /// An unfinished game from the last visit, if there is one.
  final GameState? savedGame;

  /// Where a move is put together: the way chosen last time, of those being
  /// tried out.
  final StagingStyle staging;

  /// The source of shuffles. Tests pass a seeded one.
  final Random? random;

  @override
  Widget build(BuildContext context) => _Shell(child: _Flow(app: this));
}

enum _Stage { invitation, setup, game }

/// Moves between the three screens: the full-screen invitation (phones and
/// tablets only), setting up a game, and the game itself. Over any of them,
/// a phone or tablet held upright is asked to turn.
class _Flow extends StatefulWidget {
  const _Flow({required this.app});

  final LuminorApp app;

  @override
  State<_Flow> createState() => _FlowState();
}

class _FlowState extends State<_Flow> {
  late final Random _random = widget.app.random ?? Random();
  late List<String> _names = widget.app.names;
  late List<int> _avatars = widget.app.avatars;
  late GameState? _saved = widget.app.savedGame;
  late StagingStyle _staging = widget.app.staging;
  GameController? _game;

  late _Stage _stage;

  /// Whether the player has chosen to go on with the device held upright.
  bool _playingUpright = false;

  Rules get _rules => widget.app.rules;
  Storage get _storage => widget.app.storage;
  Immersive get _immersive => widget.app.immersive;

  @override
  void initState() {
    super.initState();
    // A phone or tablet is first invited to go full screen: a browser only
    // allows that in answer to a tap.
    if (_immersive.isHandheld &&
        _immersive.isSupported &&
        !_immersive.isActive) {
      _stage = _Stage.invitation;
    } else {
      _open();
    }
  }

  @override
  void dispose() {
    _game?.dispose();
    super.dispose();
  }

  /// Where the page goes once it is past the invitation, or without one:
  /// back into the game that was left unfinished, if there is one, and
  /// otherwise to setting one up.
  void _open() {
    final saved = _saved;
    if (saved != null && !saved.isOver) {
      _enter(saved);
    } else {
      _stage = _Stage.setup;
    }
  }

  /// Deals a new game for [names]. The player at [first] in that list goes
  /// first; without one, who goes first is drawn at random. The [avatars]
  /// the players chose are kept for next time, like their names.
  void _start(List<String> names, [int? first, List<int>? avatars]) {
    _names = names;
    _storage.write(_namesKey, jsonEncode(names));
    if (avatars != null) {
      _avatars = avatars;
      _storage.write(_avatarsKey, jsonEncode(avatars));
    }
    _play(_rules.newGame(names: names, random: _random, firstPlayer: first));
  }

  void _play(GameState state) => setState(() => _enter(state));

  /// Puts [state] on the table as the game being played.
  void _enter(GameState state) {
    // A game that is come back to brings its own players with it.
    _names = [for (final player in state.players) player.name];
    _game?.dispose();
    _game = GameController(_rules, state, onMove: _save);
    _save(state);
    _stage = _Stage.game;
  }

  /// Keeps the game after every move, so that reloading the page or coming
  /// back to a closed tab opens in it, where it was.
  void _save(GameState state) {
    _saved = state;
    _storage.write(_gameKey, saveGame(_rules, state));
  }

  void _leave() {
    _saved = null;
    _storage.write(_gameKey, null);
    setState(() => _stage = _Stage.setup);
  }

  void _stageBy(StagingStyle style) {
    _storage.write(_stagingKey, style.name);
    setState(() => _staging = style);
  }

  @override
  Widget build(BuildContext context) {
    final screen = switch (_stage) {
      _Stage.invitation => _Invitation(
        onAccept: () {
          // Full screen has to be asked for while handling the tap itself.
          _immersive.enter();
          setState(_open);
        },
        onDecline: () => setState(_open),
      ),
      _Stage.setup => SetupScreen(
        playerCounts: _rules.data.playerCounts,
        names: _names,
        avatars: _avatars,
        buildStamp: buildStamp,
        onStart: _start,
      ),
      _Stage.game => GameScreen(
        // A new game gets a new screen, with nothing left on the table.
        key: ObjectKey(_game),
        controller: _game!,
        immersive: _immersive,
        onPlayAgain: () => _start(_names),
        onLeave: _leave,
        staging: _staging,
        onStaging: _stageBy,
      ),
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        // The game is laid out for a screen on its side. A phone or tablet
        // held upright is asked to turn, unless its player has said to go
        // on as it is; a narrow window on a computer just gets a small
        // board.
        final upright = constraints.maxHeight > constraints.maxWidth;
        final askToTurn =
            upright &&
            _immersive.isHandheld &&
            _stage != _Stage.invitation &&
            !_playingUpright;
        return Stack(
          fit: StackFit.expand,
          children: [
            screen,
            if (askToTurn)
              // Going full screen locks the screen on its side where the
              // browser can do that, which answers the request by itself.
              ListenableBuilder(
                listenable: _immersive,
                builder: (context, _) => _TurnPrompt(
                  onFullScreen: _immersive.isSupported && !_immersive.isActive
                      ? _immersive.enter
                      : null,
                  onContinue: () => setState(() => _playingUpright = true),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The first screen on a phone or tablet: an invitation to go full screen,
/// which can be turned down.
class _Invitation extends StatelessWidget {
  const _Invitation({required this.onAccept, required this.onDecline});

  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColour,
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.8,
          heightFactor: 0.7,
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
                _MainButton(label: 'Play full screen', onTap: onAccept),
                const SizedBox(height: 6),
                _TextButton(label: 'Continue', onTap: onDecline),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Covers the app while a phone or tablet is held upright. It asks for the
/// device to be turned, offers full screen where that is to be had, and lets
/// the player go on upright all the same.
class _TurnPrompt extends StatelessWidget {
  const _TurnPrompt({required this.onFullScreen, required this.onContinue});

  /// Null when full screen is not on offer: it cannot be had here, or the
  /// page is full screen already.
  final VoidCallback? onFullScreen;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final onFullScreen = this.onFullScreen;
    return BlockSemantics(
      // Nothing underneath can be tapped while this is up.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {},
        child: ColoredBox(
          color: backgroundColour,
          child: Center(
            child: FractionallySizedBox(
              widthFactor: 0.8,
              heightFactor: 0.7,
              child: FittedBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.screen_rotation,
                      size: 64,
                      color: accentColour,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Turn your device sideways to play',
                      style: TextStyle(fontSize: 22, color: textColour),
                    ),
                    const SizedBox(height: 18),
                    if (onFullScreen != null) ...[
                      _MainButton(label: 'Full screen', onTap: onFullScreen),
                      const SizedBox(height: 6),
                    ],
                    _TextButton(label: 'Continue', onTap: onContinue),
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

/// The button to press on a screen that asks something of the player.
class _MainButton extends StatelessWidget {
  const _MainButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: label,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        decoration: BoxDecoration(
          color: accentColour,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: inkColour,
          ),
        ),
      ),
    );
  }
}

/// The way past such a screen without doing what it asks: plain text, with
/// room around it to be hit.
class _TextButton extends StatelessWidget {
  const _TextButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: label,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 17,
            color: textColour,
            decoration: TextDecoration.underline,
            decorationColor: dimTextColour,
          ),
        ),
      ),
    );
  }
}
