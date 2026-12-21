import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import '../platform/game_lock.dart';
import '../platform/immersive.dart';
import '../platform/storage.dart';
import 'board_layout.dart';
import 'game_controller.dart';
import 'game_screen.dart';
import 'kept.dart';
import 'notices.dart';
import 'palette.dart';
import 'setup_screen.dart';

/// Short commit id baked in by the deploy workflow, so a glance at the screen
/// shows which build is running. Local builds show "dev".
const String buildStamp = String.fromEnvironment(
  'BUILD_SHA',
  defaultValue: 'dev',
);

/// Reads what the last visit left behind and builds the app around it.
Future<LuminorApp> openApp({
  required Rules rules,
  required Storage storage,
  required Immersive immersive,
}) async {
  final kept = Kept(storage, rules);
  return LuminorApp(
    rules: rules,
    kept: kept,
    immersive: immersive,
    last: await kept.read(),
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
      _app ?? const _Shell(child: OpenElsewhere());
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

class LuminorApp extends StatelessWidget {
  const LuminorApp({
    super.key,
    required this.rules,
    required this.kept,
    required this.immersive,
    this.last = const LastVisit(),
    this.random,
  });

  final Rules rules;

  /// Where the names, the avatars, the game and the way of staging a move
  /// are kept between visits.
  final Kept kept;
  final Immersive immersive;

  /// What the last visit left behind, for this one to start from.
  final LastVisit last;

  /// The source of shuffles. Tests pass a seeded one.
  final Random? random;

  @override
  Widget build(BuildContext context) => _Shell(child: _Flow(app: this));
}

enum _Stage { setup, game }

/// Moves between the two screens: setting up a game, and the game itself.
/// Over either, a phone or tablet may first be asked something: to go full
/// screen, or to be turned on its side.
class _Flow extends StatefulWidget {
  const _Flow({required this.app});

  final LuminorApp app;

  @override
  State<_Flow> createState() => _FlowState();
}

class _FlowState extends State<_Flow> {
  late final Random _random = widget.app.random ?? Random();
  late List<String> _names = widget.app.last.names;
  late List<int> _avatars = widget.app.last.avatars;
  late GameState? _saved = widget.app.last.game;
  late StagingStyle _staging = widget.app.last.staging;
  GameController? _game;

  late _Stage _stage;

  /// Whether the player has chosen to go on in the browser window, by
  /// turning the invitation to full screen down. It is then not made again,
  /// whatever becomes of full screen afterwards. This holds for as long as
  /// the page is open, and is not kept between visits.
  bool _playingInWindow = false;

  /// Whether the player has chosen to go on with the device held upright.
  bool _playingUpright = false;

  Rules get _rules => widget.app.rules;
  Kept get _kept => widget.app.kept;
  Immersive get _immersive => widget.app.immersive;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _game?.dispose();
    super.dispose();
  }

  /// Where the page opens: back in the game that was left unfinished, if
  /// there is one, and otherwise at setting one up.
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
    _kept.keepNames(names);
    if (avatars != null) {
      _avatars = avatars;
      _kept.keepAvatars(avatars);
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
    _kept.keepGame(state);
  }

  void _leave() {
    _saved = null;
    _kept.forgetGame();
    setState(() => _stage = _Stage.setup);
  }

  void _stageBy(StagingStyle style) {
    _kept.keepStaging(style);
    setState(() => _staging = style);
  }

  /// What the player is asked before going on, if anything. It is laid over
  /// the screen that is on show.
  ///
  /// A phone or tablet that is not full screen is invited to be made so:
  /// when the page opens, and again whenever full screen is left. Going full
  /// screen does not end that. Only turning the invitation down does, and
  /// then for good. Where there is no invitation to make, a device held
  /// [upright] is asked to be turned, until its player says to go on as it
  /// is. A narrow window on a computer is asked nothing, and just gets a
  /// small board.
  Widget? _prompt({required bool upright}) {
    if (!_immersive.isHandheld) return null;
    final canGoFullScreen = _immersive.isSupported && !_immersive.isActive;
    if (canGoFullScreen && !_playingInWindow) {
      return FullScreenInvitation(
        // A browser only goes full screen in answer to a tap, and has to be
        // asked while the tap is being handled.
        onAccept: _immersive.enter,
        onDecline: () => setState(() => _playingInWindow = true),
      );
    }
    if (upright && !_playingUpright) {
      return TurnPrompt(
        // Going full screen locks the screen on its side where the browser
        // can do that, which answers the request by itself.
        onFullScreen: canGoFullScreen ? _immersive.enter : null,
        onContinue: () => setState(() => _playingUpright = true),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final screen = switch (_stage) {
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
    // Full screen comes and goes as the browser has it, at any time, and
    // what is asked of the player goes with it.
    return ListenableBuilder(
      listenable: _immersive,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          // The game is laid out for a screen on its side.
          final upright = constraints.maxHeight > constraints.maxWidth;
          return Stack(
            fit: StackFit.expand,
            children: [
              screen,
              ?_prompt(upright: upright),
            ],
          );
        },
      ),
    );
  }
}
