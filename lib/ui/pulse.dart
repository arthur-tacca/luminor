import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'looks/look.dart';

/// How the lights in the tokens go up and down, in a look that has lights, and
/// those on the cards if they are to do so as well. It is chosen where the look
/// is.
///
/// Which one was chosen is kept under its name here, so those are never to
/// change.
enum Pulse {
  /// Not at all.
  steady('Steady'),

  /// Only one of all there are at a time, briefly, and then none for a good
  /// while: from 10 to 20 seconds after it began comes the next.
  rarely('Rarely'),

  /// Each by itself, every so often.
  nowAndThen('Now and then'),

  /// One after another: the tokens in the order of the resources, and the cards
  /// along their rows.
  oneByOne('One by one'),

  /// Every other one goes up while those between them go down.
  inTurns('In turns'),

  /// All at once.
  together('Together'),

  /// Each at a pace of its own.
  drifting('Drifting'),

  /// Each by itself all the time, but only in the lower half of how far they
  /// go. Every so often one goes all the way up for about a second.
  flickering('Flickering');

  const Pulse(this.title);

  /// What it is called where it is chosen.
  final String title;

  /// The one there is until another is chosen.
  static const Pulse atFirst = oneByOne;

  /// How far up a [light] is after so many [seconds], from 0, when it is
  /// lowest, to 1. It goes by its number: those in the tokens have their kinds,
  /// and those on the cards have what [Place.light] says.
  ///
  /// The tokens do what they would without the cards. Only where there is one
  /// at a time does it matter whether the [cards] have their turns as well.
  double heightOf(int light, double seconds, {bool cards = false}) {
    switch (this) {
      case steady:
        return 1;
      case rarely:
        // The wait is as long as [every], but for the difference between how
        // long two of them are put off.
        const every = 15.0;
        const long = 2.0;
        final turn = (seconds / every).floor();
        final order = cards ? _rareOnesWithCards : _rareOnes;
        if (light != order[turn % order.length]) return 0;
        final putOff = _chance(turn, 1) * 5;
        return _glow((seconds % every - putOff) / long - 0.5);
      case nowAndThen:
        const long = 2.8;
        return _glow(_since(light, seconds, long) / long - 0.5);
      case oneByOne:
        // The cards in the market have a round of their own beside that of the
        // tokens, and so have those that are out anywhere else. They are half a
        // turn after the tokens, so that no card is highest when a token is.
        final (place, places) = switch (light) {
          < marketLights => (light + 0.0, tokenKinds),
          < looseLights => (light - marketLights + 0.5, tierCount * marketSize),
          _ => (light - looseLights + 0.5, tokenKinds),
        };
        // How many places it is from the one whose turn it is, where the last
        // is next to the first. One goes up while that before it goes down.
        final behind = (seconds / 1.5 - place) % places;
        return _glow(min(behind, places - behind) / 3);
      case inTurns:
        return _breath(seconds / 5 + light % 2 / 2);
      case together:
        return _breath(seconds / 5);
      case drifting:
        // Of the cards no two that are out together have nearly the same pace
        // while they begin at the same time, nor has one of them and a token.
        final (pace, after) = light < marketLights
            ? (_paces[light], light / tokenKinds)
            : (3.7 + 3 * ((light * 0.618034 + 0.1) % 1), light * 0.7549);
        return _breath(seconds / pace + after);
      case flickering:
        // All of them change at the same moments, so many times in a second.
        // So they do not have to be drawn more often than the others.
        final now = (seconds * 15).floor() / 15;
        const long = 1.6;
        const rise = 0.3;
        final since = _since(light, now, long);
        final up = (min(since, long - since) / rise).clamp(0.0, 1.0);
        final low = _flicker(light, now) / 2;
        return low + (1 - low) * up;
    }
  }

  /// How many seconds ago a [light] began to go up that does so once in every
  /// 15 seconds, some time in them, and for so [long]. Before it does, that is
  /// less than none.
  static double _since(int light, double seconds, double long) {
    const every = 15.0;
    final time = seconds / every + light / tokenKinds;
    return time % 1 * every - _chance(time.floor(), light) * (every - long);
  }

  /// Something from 0 to 1 that is never at rest, with no order in it.
  static double _flicker(int light, double seconds) {
    double wander(double at, int which) {
      final from = _chance(at.floor(), which);
      final to = _chance(at.floor() + 1, which);
      return to + (from - to) * _breath(at % 1 / 2);
    }

    final both =
        0.7 * wander(seconds * 4.5, light) +
        0.3 * wander(seconds * 11, light + 500);
    // As they are seldom far up or far down at once, that is stretched.
    return ((both - 0.5) * 1.6 + 0.5).clamp(0.0, 1.0);
  }

  /// Which of them it is when it is one at a time. Nobody is to see that there
  /// is an order in it.
  static const List<int> _rareOnes = [4, 1, 5, 2, 0, 3, 1, 4, 0, 5, 3, 2];
  static const List<int> _rareOnesWithCards = [
    12, 3, 17, 7, 0, 14, 10, 5, 9, 16, 2, 13, 6, 4, 15, 8, 1, 11, //
  ];

  /// How many seconds each of the tokens takes, where they do not go together.
  static const List<double> _paces = [4.3, 5.9, 3.7, 5.2, 6.7, 4.9];

  /// Up and down again, once for every whole number of [turns].
  static double _breath(double turns) => (1 + cos(2 * pi * turns)) / 2;

  /// The same only once. [away] is how far off it is from being highest, as a
  /// share of how long it takes.
  static double _glow(double away) => _breath(min(away.abs(), 0.5));

  /// Something from 0 to 1 that nobody could guess, always the same for the
  /// same two numbers.
  static double _chance(int a, int b) =>
      (sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1;
}

/// How strong the lights are when they are lowest and when they are highest,
/// both in percent of all that they have.
typedef Reach = ({int least, int most});

/// What that is until the players say something else.
const Reach reachAtFirst = (least: 50, most: 100);

/// The lights in the tokens as they go up and down, and those on the cards if
/// they do so as well. It says so whenever any of them is to be seen as it is
/// now.
///
/// In a browser everything on the screen is drawn again for every frame in
/// which anything moves, and nothing else moves while the players think. So
/// this does not go by the clock of the screen. The lights change in steps,
/// which are just too small for anyone to see, and between two of those there
/// is nothing to draw. Where drawing takes long there are fewer of them. While
/// nobody listens it stands still.
class Lights extends ChangeNotifier {
  Lights(this.pulse, {this._reach = reachAtFirst, this._cards = false});

  final Pulse pulse;

  /// Whether those on the cards go up and down as well. Otherwise they are
  /// always the same, and none of this is about them.
  bool get cards => _cards;
  bool _cards;
  set cards(bool cards) {
    if (cards == _cards) return;
    _cards = cards;
    _renew();
  }

  /// How far down and how far up they go.
  Reach get reach => _reach;
  Reach _reach;
  set reach(Reach reach) {
    if (reach == _reach) return;
    _reach = reach;
    _renew();
  }

  /// How often it is looked whether there is a step to take, in milliseconds.
  static const int _every = 33;

  /// How much one of them has to have changed for that, out of 255. It is more
  /// where they go far, as they are quicker then.
  int get _step => max(3, (_reach.most - _reach.least) * 255 ~/ 3000);

  /// How much time has passed for them, in milliseconds.
  int _time = 0;

  /// The time before which there is to be no other step.
  int _next = 0;
  Timer? _timer;
  bool _resting = false;

  /// Those that are on show, and how strong each was when it was last drawn, out
  /// of 255.
  final Map<int, int> _seen = {};

  /// How strong the light with that number is. Whoever draws it asks for that
  /// every time.
  ///
  /// A [loose] token is away from its pile. It goes with those that are there,
  /// but not where only one at a time is to glow: then it does not at all.
  double strengthOf(int light, {bool loose = false}) =>
      loose && pulse == Pulse.rarely
      ? _reach.least / 100
      : (_seen[light] ??= _now(light)) / 255;

  int _now(int light) {
    final (:least, :most) = _reach;
    final height = pulse.heightOf(light, _time / 1000, cards: _cards);
    return ((least + (most - least) * height) * 2.55).round();
  }

  /// Has all of them drawn as they are now. Only those that then are count from
  /// there on.
  void _renew() {
    _seen.clear();
    notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _run();
  }

  /// Whether they are to stay as they are for a while, as nobody can see them.
  set resting(bool resting) {
    _resting = resting;
    _run();
  }

  /// Goes on, or stands still.
  void _run() {
    if (!hasListeners || _resting || pulse == Pulse.steady) {
      _timer?.cancel();
      _timer = null;
    } else if (_timer == null) {
      final before = _time;
      _timer = Timer.periodic(
        const Duration(milliseconds: _every),
        // It also counts the times that it had to leave out.
        (timer) => _look(before + timer.tick * _every),
      );
    }
  }

  void _look(int time) {
    // Whoever no longer listens is only missed here. While things move, those
    // who do go and come again all the time.
    _run();
    if (_timer == null) return;
    // This comes late when the screen has taken long to draw. It is then left
    // alone for twice as long, so that a slow device has time for whatever the
    // players do. Holding down the cog is the way to steady lights, and even
    // that cannot be told from a tap by a page that is always busy.
    final late = time - _time - _every;
    if (late > 0) _next = time + 2 * late;
    _time = time;
    if (time < _next) return;
    final step = _step;
    if (_seen.entries.any((was) => (_now(was.key) - was.value).abs() >= step)) {
      // With those on the cards there is always one of so many that is quick,
      // so there are never two steps at once after one another.
      if (_cards) _next = time + 2 * _every;
      _renew();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Has the lights in all the tokens in its [child] go up and down as [pulse]
/// says, and with [cards] those on the cards too.
class Pulsing extends StatefulWidget {
  const Pulsing(
    this.pulse, {
    super.key,
    this.reach = reachAtFirst,
    this.cards = false,
    this.onChoose,
    this.onReach,
    this.onCards,
    required this.child,
  });

  final Pulse pulse;
  final bool cards;

  /// How far down and up they go to begin with. After that it can be set where
  /// they are ([Lights.reach]), without anything being built again.
  final Reach reach;

  /// Has them do it in another way, from now on.
  final ValueChanged<Pulse>? onChoose;

  /// Is told when they have been set to go another way down or up.
  final ValueChanged<Reach>? onReach;

  /// Has the lights on the cards go up and down as well, or no longer.
  final ValueChanged<bool>? onCards;

  final Widget child;

  static PulseScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PulseScope>();

  /// The lights that the pieces here have, or null where they have none or
  /// those are always the same.
  static Lights? lightsOf(BuildContext context) =>
      lookOf(context).hasLights ? maybeOf(context)?.lights : null;

  @override
  State<Pulsing> createState() => _PulsingState();
}

class _PulsingState extends State<Pulsing> {
  late Lights _lights = Lights(
    widget.pulse,
    reach: widget.reach,
    cards: widget.cards,
  );
  late final AppLifecycleListener _sight;

  @override
  void initState() {
    super.initState();
    _sight = AppLifecycleListener(
      onHide: () => _lights.resting = true,
      onShow: () => _lights.resting = false,
    );
  }

  @override
  void didUpdateWidget(Pulsing old) {
    super.didUpdateWidget(old);
    if (widget.reach != old.reach) _lights.reach = widget.reach;
    _lights.cards = widget.cards;
    if (widget.pulse == old.pulse) return;
    final reach = _lights.reach;
    _lights.dispose();
    _lights = Lights(widget.pulse, reach: reach, cards: widget.cards);
  }

  @override
  void dispose() {
    _sight.dispose();
    _lights.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PulseScope(
    lights: _lights,
    cards: widget.cards,
    onChoose: widget.onChoose,
    onReach: widget.onReach,
    onCards: widget.onCards,
    child: widget.child,
  );
}

/// Says which lights the pieces under it have.
class PulseScope extends InheritedWidget {
  const PulseScope({
    super.key,
    required this.lights,
    required this.cards,
    this.onChoose,
    this.onReach,
    this.onCards,
    required super.child,
  });

  final Lights lights;

  /// Whether those on the cards are among them.
  final bool cards;
  final ValueChanged<Pulse>? onChoose;
  final ValueChanged<Reach>? onReach;
  final ValueChanged<bool>? onCards;

  @override
  bool updateShouldNotify(PulseScope old) =>
      old.lights != lights || old.cards != cards;
}
