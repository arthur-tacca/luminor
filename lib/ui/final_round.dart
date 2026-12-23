import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'controls.dart';
import 'looks/look.dart';

/// Says over the middle of the table that the final round has begun: large,
/// for a moment, and then no more.
///
/// It is said once, when the move that brought it about has been carried out
/// on the table, and only to those who were there: a game that is come back
/// to in its final round does not say it again. Nor is it said when that
/// move was the last of the game. There is nothing to press, and taps go
/// through to what is under it.
///
/// It fills whatever room it is given, which is that of the table.
class FinalRoundNotice extends StatefulWidget {
  const FinalRoundNotice({
    super.key,
    required this.state,
    required this.atRest,
  });

  final GameState state;

  /// Whether the last move has been carried out on the table.
  final bool atRest;

  @override
  State<FinalRoundNotice> createState() => _FinalRoundNoticeState();
}

class _FinalRoundNoticeState extends State<FinalRoundNotice>
    with SingleTickerProviderStateMixin {
  static const double _coming = 200;
  static const double _staying = 2000;
  static const double _going = 500;

  /// Runs from 0 to 1 while it is on show, and stands still at one or the
  /// other while it is not.
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_coming + _staying + _going).round()),
    // This is time to read in, which nobody wants less of for having asked
    // for less movement.
    animationBehavior: AnimationBehavior.preserve,
  );

  late final Animation<double> _strength = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: _coming),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: _staying),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: _going),
  ]).animate(_time);

  /// Whether the final round has begun and has yet to be announced.
  bool _due = false;

  @override
  void didUpdateWidget(FinalRoundNotice old) {
    super.didUpdateWidget(old);
    final state = widget.state;
    if (!state.finalRound || state.isOver) {
      // The move was taken back, or the game has ended meanwhile.
      _due = false;
      if (_time.isAnimating) _time.value = 0;
    } else if (!old.state.finalRound) {
      _due = true;
    }
    if (_due && widget.atRest) {
      _due = false;
      _time.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) => AnimatedBuilder(
          animation: _time,
          builder: (context, words) => _time.value == 0 || _time.value == 1
              ? const SizedBox.shrink()
              : Opacity(opacity: _strength.value, child: words),
          child: _words(constraints.biggest),
        ),
      ),
    );
  }

  Widget _words(Size room) {
    final size = min(room.width * 0.12, room.height * 0.2);
    return Center(
      child: Semantics(
        container: true,
        // Read out when it comes up, without being gone to.
        liveRegion: true,
        label: 'Final round',
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: room.width * 0.94),
          child: Drawn(
            (look, canvas, box) => look.sheet(canvas, box, corner: size * 0.3),
            of: size,
            child: Padding(
              // With room for a line round it.
              padding: EdgeInsets.symmetric(
                horizontal: size * 0.6 + 1.5,
                vertical: size * 0.4 + 1.5,
              ),
              child: FitText('Final round', size: size, bold: true),
            ),
          ),
        ),
      ),
    );
  }
}
