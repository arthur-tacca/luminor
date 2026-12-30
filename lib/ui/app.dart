import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import '../platform/android_app.dart';
import '../platform/game_lock.dart';
import '../platform/immersive.dart';
import '../platform/storage.dart';
import 'avatars.dart';
import 'game_controller.dart';
import 'game_screen.dart';
import 'kept.dart';
import 'looks/look.dart';
import 'looks/looks.dart';
import 'looks/retries.dart';
import 'notices.dart';
import 'pulse.dart';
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
  AndroidApp androidApp = const NoAndroidApp(),
}) async {
  final kept = Kept(storage, rules);
  return LuminorApp(
    rules: rules,
    kept: kept,
    immersive: immersive,
    androidApp: androidApp,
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
    final look = lookOf(context);
    return MaterialApp(
      // Whatever it is called in the look: this is said in the tab of a browser
      // and among the open apps of a phone, where the icon is always the same too.
      title: 'Plunder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: look.font,
        colorScheme: ColorScheme.fromSeed(
          seedColor: look.seed,
          brightness: look.brightness,
        ),
      ),
      // Whoever reads small letters badly can have a phone set all of them
      // larger. Here words and figures are as large as the room that the layout
      // gives them, and larger ones would only spoil that.
      builder: (_, app) => MediaQuery.withNoTextScaling(child: app!),
      home: Scaffold(backgroundColor: look.ground, body: child),
    );
  }
}

class LuminorApp extends StatefulWidget {
  const LuminorApp({
    super.key,
    required this.rules,
    required this.kept,
    required this.immersive,
    this.androidApp = const NoAndroidApp(),
    this.last = const LastVisit(),
    this.random,
  });

  final Rules rules;

  /// Where the names, the avatars and the game are kept between visits.
  final Kept kept;
  final Immersive immersive;
  final AndroidApp androidApp;

  /// What the last visit left behind, for this one to start from.
  final LastVisit last;

  /// The source of shuffles. Tests pass a seeded one.
  final Random? random;

  /// The look it opens in.
  Look get look => lookNamed(last.look);

  /// How the lights in the tokens go up and down.
  Pulse get pulse => Pulse.values.asNameMap()[last.pulse] ?? Pulse.atFirst;

  @override
  State<LuminorApp> createState() => _LuminorAppState();
}

class _LuminorAppState extends State<LuminorApp> {
  late Look _look = widget.look;
  late Pulse _pulse = widget.pulse;
  late bool _cardLights = widget.last.cardLights;

  /// How often the look had been given what it draws with when all of this was
  /// last drawn.
  int _fetched = 0;
  final Retries _retries = Retries();
  late final AppLifecycleListener _sight;

  @override
  void initState() {
    super.initState();
    _fetched = _look.fetched;
    Look.arrivals.addListener(_drawAgain);
    _sight = AppLifecycleListener(
      onHide: () => _retries.resting = true,
      onShow: () => _retries.resting = false,
    );
    _fetch();
  }

  @override
  void dispose() {
    _sight.dispose();
    _retries.dispose();
    Look.arrivals.removeListener(_drawAgain);
    super.dispose();
  }

  /// Gives everything another look, which is kept for the next visit.
  void _choose(Look look) {
    widget.kept.keepLook(look.id);
    setState(() {
      _look = look;
      _fetched = look.fetched;
    });
    _fetch();
  }

  /// Has the lights in the tokens go up and down in another way, and keeps that
  /// for the next visit as well.
  void _choosePulse(Pulse pulse) {
    widget.kept.keepPulse(pulse.name);
    setState(() => _pulse = pulse);
  }

  /// The same for whether the lights on the cards go with them.
  void _chooseCardLights(bool cardLights) {
    widget.kept.keepCardLights(cardLights);
    setState(() => _cardLights = cardLights);
  }

  /// Asks the look for what it draws with: for all of that at first, and again
  /// for whatever did not come, should it have been left short of something.
  void _fetch() => _look.isReady ? _look.again() : _look.ready;

  /// A look draws with what it has at once, and with its pictures as soon as
  /// they are there, also where some of them come later than the rest.
  void _drawAgain() {
    if (_look.fetched == _fetched) return;
    setState(() => _fetched = _look.fetched);
  }

  @override
  Widget build(BuildContext context) => LookScope(
    look: _look,
    onChoose: _choose,
    child: Pulsing(
      _pulse,
      reach: widget.last.reach ?? reachAtFirst,
      flicker: widget.last.flicker ?? flickerAtFirst,
      cards: _cardLights,
      onChoose: _choosePulse,
      onReach: widget.kept.keepReach,
      onFlicker: widget.kept.keepFlicker,
      onCards: _chooseCardLights,
      child: _Shell(child: _Flow(app: widget)),
    ),
  );
}

enum _Stage { setup, game }

/// Moves between the two screens: setting up a game, and the game itself.
/// Over either, a phone or tablet may first be invited to go full screen.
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

  /// What those have who sat the last game out, for when they join again.
  late List<String> _otherNames = widget.app.last.otherNames;
  late List<int> _otherAvatars = widget.app.last.otherAvatars;
  GameController? _game;

  late _Stage _stage;

  /// Whether the player has chosen to go on in the browser window, by
  /// turning the invitation to full screen down. It is then not made again,
  /// whatever becomes of full screen afterwards. This holds for as long as
  /// the page is open, and is not kept between visits.
  bool _playingInWindow = false;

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

  /// Where the page opens: back in the game that nobody has left yet, if
  /// there is one, and otherwise at setting one up. A game that is over is
  /// there to be looked at until it is left, like any other.
  void _open() {
    final saved = widget.app.last.game;
    if (saved != null) {
      _enter(saved.state, before: saved.before);
    } else {
      _stage = _Stage.setup;
    }
  }

  /// Deals a new game for [names]. The player at [first] in that list goes
  /// first; without one, who goes first is drawn at random. The [avatars]
  /// the players chose are kept for next time, like their names, and so is
  /// what those have who sit this game out.
  void _start(
    List<String> names,
    int? first,
    List<int> avatars,
    List<String> otherNames,
    List<int> otherAvatars,
  ) {
    _names = names;
    _kept.keepNames(names);
    _avatars = avatars;
    _kept.keepAvatars(avatars);
    _otherNames = otherNames;
    _otherAvatars = otherAvatars;
    _kept.keepOthers(otherNames, otherAvatars);
    _play(_rules.newGame(names: names, random: _random, firstPlayer: first));
  }

  void _play(GameState state) => setState(() => _enter(state));

  /// Puts [state] on the table as the game being played. A game that is
  /// come back to may have a turn that can be taken back: it is how the
  /// game stood [before] that turn.
  void _enter(GameState state, {GameState? before}) {
    // A game that is come back to brings its own players with it. Their
    // avatars are kept beside it, and whoever has none gets the first that
    // nobody has.
    _names = [for (final player in state.players) player.name];
    _avatars = avatarsFor(_avatars, state.players.length);
    _game?.dispose();
    _game = GameController(_rules, state, before: before, onChange: _save);
    _save(state, before);
    _stage = _Stage.game;
  }

  /// Keeps the game after every move, and after a turn is taken back, so
  /// that reloading the page or coming back to a closed tab opens in it,
  /// where it was, with the same turn to take back.
  void _save(GameState state, GameState? before) =>
      _kept.keepGame(state, before: before);

  void _leave() {
    _kept.forgetGame();
    setState(() => _stage = _Stage.setup);
  }

  /// The invitation to full screen, when there is one to make. It is laid
  /// over the screen that is on show.
  ///
  /// A phone or tablet that is not full screen is invited to be made so:
  /// when the page opens, and again whenever full screen is left. Going full
  /// screen does not end that. Only turning the invitation down does, and
  /// then for good. Nothing else is asked: a device held upright has the
  /// game laid out upright, and a computer is not invited at all.
  Widget? _invitation() {
    if (!_immersive.offersFullScreen || _playingInWindow) return null;
    final androidApp = widget.app.androidApp;
    return FullScreenInvitation(
      // A browser only goes full screen in answer to a tap, and has to be
      // asked while the tap is being handled.
      onAccept: _immersive.enter,
      onDecline: () => setState(() => _playingInWindow = true),
      onInstall: androidApp.isOffered ? androidApp.download : null,
    );
  }

  /// The screen that is on show. On a phone or tablet each has a small
  /// button for full screen in its top right corner, for as long as the page
  /// is not full screen.
  Widget _screen() => switch (_stage) {
    _Stage.setup => SetupScreen(
      playerCounts: _rules.data.playerCounts,
      names: _names,
      avatars: _avatars,
      otherNames: _otherNames,
      otherAvatars: _otherAvatars,
      buildStamp: buildStamp,
      onStart: _start,
      onFullScreen: _immersive.offersFullScreen ? _immersive.enter : null,
    ),
    _Stage.game => GameScreen(
      // A new game gets a new screen, with nothing left on the table.
      key: ObjectKey(_game),
      controller: _game!,
      avatars: _avatars,
      immersive: _immersive,
      onLeave: _leave,
    ),
  };

  @override
  Widget build(BuildContext context) {
    // Full screen comes and goes as the browser has it, at any time. The
    // button for it and the invitation to it go with that.
    return ListenableBuilder(
      listenable: _immersive,
      builder: (context, _) =>
          Stack(fit: StackFit.expand, children: [_screen(), ?_invitation()]),
    );
  }
}
