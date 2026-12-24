import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import 'arrangement.dart';

/// How the lights in the tokens go up and down, in a look that has lights. It
/// is chosen where the look is.
///
/// Which one was chosen is kept under its name here, so those are never to
/// change.
enum Pulse {
  /// Not at all.
  steady('Steady'),

  /// Only one token at a time, briefly, and then none for a good while: from 10
  /// to 20 seconds after it began comes the next.
  rarely('Rarely'),

  /// Each by itself, every so often.
  nowAndThen('Now and then'),

  /// One after another, in the order of the resources.
  oneByOne('One by one'),

  /// Every other one goes up while those between them go down.
  inTurns('In turns'),

  /// All at once.
  together('Together'),

  /// Each at a pace of its own.
  drifting('Drifting');

  const Pulse(this.title);

  /// What it is called where it is chosen.
  final String title;

  /// The one there is until another is chosen.
  static const Pulse atFirst = oneByOne;

  static const int _kinds = wildKind + 1;

  /// How far up the light in the tokens of a [kind] is after so many
  /// [seconds], from 0, when it is lowest, to 1.
  double heightOf(int kind, double seconds) {
    switch (this) {
      case steady:
        return 1;
      case rarely:
        // The wait is as long as [every], but for the difference between how
        // long two of them are put off.
        const every = 15.0;
        const long = 2.0;
        final turn = (seconds / every).floor();
        if (kind != _rareOnes[turn % _rareOnes.length]) return 0;
        final putOff = _chance(turn, 1) * 5;
        return _glow((seconds % every - putOff) / long - 0.5);
      case nowAndThen:
        // Once in every so many seconds, some time in them.
        const every = 15.0;
        const long = 2.8;
        final time = seconds / every + kind / _kinds;
        final putOff = _chance(time.floor(), kind) * (every - long);
        return _glow((time % 1 * every - putOff) / long - 0.5);
      case oneByOne:
        // How many places it is from the one whose turn it is, where the last
        // is next to the first. One goes up while that before it goes down.
        final behind = (seconds / 1.5 - kind) % _kinds;
        return _glow(min(behind, _kinds - behind) / 3);
      case inTurns:
        return _breath(seconds / 5 + kind % 2 / 2);
      case together:
        return _breath(seconds / 5);
      case drifting:
        return _breath(seconds / _paces[kind] + kind / _kinds);
    }
  }

  /// Which of them it is when it is one at a time. Nobody is to see that there
  /// is an order in it.
  static const List<int> _rareOnes = [4, 1, 5, 2, 0, 3, 1, 4, 0, 5, 3, 2];

  /// How many seconds each of them takes, where they do not go together.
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

/// The lights in the tokens as they go up and down. It says so whenever any of
/// them is to be seen as it is now.
///
/// In a browser everything on the screen is drawn again for every frame in
/// which anything moves, and nothing else moves while the players think. So
/// this does not go by the clock of the screen. The lights change in steps,
/// which are just too small for anyone to see, and between two of those there
/// is nothing to draw. Where drawing takes long there are fewer of them. While
/// nobody listens it stands still.
class Lights extends ChangeNotifier {
  Lights(this.pulse, {this._reach = reachAtFirst});

  final Pulse pulse;

  /// How far down and how far up they go.
  Reach get reach => _reach;
  Reach _reach;
  set reach(Reach reach) {
    if (reach == _reach) return;
    _reach = reach;
    _seen = _now();
    notifyListeners();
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

  late List<int> _seen = _now();

  /// How strong the light in a token of a [kind] is. One that is [loose] is not
  /// in its pile. There may be others of its kind then, and where only one
  /// token at a time is to glow, that is the one on the pile.
  double strengthOf(int kind, {bool loose = false}) =>
      loose && pulse == Pulse.rarely ? _reach.least / 100 : _seen[kind] / 255;

  /// All of them, out of 255.
  List<int> _now() {
    final (:least, :most) = _reach;
    return [
      for (var kind = 0; kind <= wildKind; kind++)
        ((least + (most - least) * pulse.heightOf(kind, _time / 1000)) * 2.55)
            .round(),
    ];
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
    final now = _now();
    for (var kind = 0; kind <= wildKind; kind++) {
      if ((now[kind] - _seen[kind]).abs() < _step) continue;
      _seen = now;
      notifyListeners();
      return;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Has the lights in all the tokens in its [child] go up and down as [pulse]
/// says.
class Pulsing extends StatefulWidget {
  const Pulsing(
    this.pulse, {
    super.key,
    this.reach = reachAtFirst,
    this.onChoose,
    this.onReach,
    required this.child,
  });

  final Pulse pulse;

  /// How far down and up they go to begin with. After that it can be set where
  /// they are ([Lights.reach]), without anything being built again.
  final Reach reach;

  /// Has them do it in another way, from now on.
  final ValueChanged<Pulse>? onChoose;

  /// Is told when they have been set to go another way down or up.
  final ValueChanged<Reach>? onReach;

  final Widget child;

  static PulseScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PulseScope>();

  @override
  State<Pulsing> createState() => _PulsingState();
}

class _PulsingState extends State<Pulsing> {
  late Lights _lights = Lights(widget.pulse, reach: widget.reach);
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
    if (widget.pulse == old.pulse) return;
    final reach = _lights.reach;
    _lights.dispose();
    _lights = Lights(widget.pulse, reach: reach);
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
    onChoose: widget.onChoose,
    onReach: widget.onReach,
    child: widget.child,
  );
}

/// Says which lights the tokens under it have.
class PulseScope extends InheritedWidget {
  const PulseScope({
    super.key,
    required this.lights,
    this.onChoose,
    this.onReach,
    required super.child,
  });

  final Lights lights;
  final ValueChanged<Pulse>? onChoose;
  final ValueChanged<Reach>? onReach;

  @override
  bool updateShouldNotify(PulseScope old) => old.lights != lights;
}
