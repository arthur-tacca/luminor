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
  late List<String> _names = widget.app.last.names;
  late List<int> _avatars = widget.app.last.avatars;
  late GameState? _saved = widget.app.last.game;
  late StagingStyle _staging = widget.app.last.staging;
  GameController? _game;

  late _Stage _stage;

  /// Whether the player has chosen to go on with the device held upright.
  bool _playingUpright = false;

  Rules get _rules => widget.app.rules;
  Kept get _kept => widget.app.kept;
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

  @override
  Widget build(BuildContext context) {
    final screen = switch (_stage) {
      _Stage.invitation => FullScreenInvitation(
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
                builder: (context, _) => TurnPrompt(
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
