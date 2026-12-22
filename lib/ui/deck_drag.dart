import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Lets the cards of a deck be dragged off it, to the right, and back on
/// again, from anywhere on this. Let go of in the middle of a movement, they
/// go on for a while by themselves. They always come to rest with every card
/// in a place, and none half turned over. A tap while they are moving only
/// stops them.
///
/// This draws nothing. It only says how many cards are off the deck.
class DeckDrag extends StatefulWidget {
  const DeckDrag({
    super.key,
    required this.off,
    required this.least,
    required this.most,
    required this.step,
    required this.child,
  });

  /// How many cards are off the deck, from [least] to [most].
  final ValueNotifier<double> off;
  final int least;
  final int most;

  /// How far the finger goes to bring one card more.
  final double step;
  final Widget child;

  @override
  State<DeckDrag> createState() => _DeckDragState();
}

class _DeckDragState extends State<DeckDrag>
    with SingleTickerProviderStateMixin {
  /// What of their speed the cards would keep after a second, left to
  /// themselves.
  static const double _slowing = 0.1;

  /// Slower than this, in cards a second, they are drawn into place.
  static const double _slow = 2;
  static final SpringDescription _drawn = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 160,
  );

  late final AnimationController _going = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => _move(_going.value));

  /// Whether they are moving by themselves.
  bool _goesOn = false;

  @override
  void dispose() {
    _going.dispose();
    super.dispose();
  }

  void _move(double off) => widget.off.value = off.clamp(
    widget.least.toDouble(),
    widget.most.toDouble(),
  );

  void _stop() {
    _going.stop();
    if (_goesOn) setState(() => _goesOn = false);
  }

  /// Lets them go at that [speed], in cards a second, to the place that is
  /// nearest to where they would come to rest.
  void _letGo(double speed) {
    final from = widget.off.value;
    final to = (from - speed / log(_slowing))
        .clamp(widget.least.toDouble(), widget.most.toDouble())
        .roundToDouble();
    if (to == from) return;
    final onward = speed.abs() > _slow && speed.sign == (to - from).sign;
    setState(() => _goesOn = true);
    _going
        .animateWith(
          onward
              ? FrictionSimulation.through(from, to, speed, speed.sign * 0.5)
              : SpringSimulation(
                  _drawn,
                  from,
                  to,
                  speed,
                  tolerance: const Tolerance(distance: 0.005, velocity: 0.05),
                ),
        )
        // This is only heard if nothing has stopped them before.
        .then((_) {
          _move(to);
          setState(() => _goesOn = false);
        });
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onHorizontalDragDown: (_) => _stop(),
    onHorizontalDragUpdate: (details) =>
        _move(widget.off.value + details.primaryDelta! / widget.step),
    onHorizontalDragEnd: (details) =>
        _letGo(details.primaryVelocity! / widget.step),
    onHorizontalDragCancel: () => _letGo(0),
    child: AbsorbPointer(absorbing: _goesOn, child: widget.child),
  );
}
