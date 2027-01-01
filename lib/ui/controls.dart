import 'dart:math';

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:material_ui/material_ui.dart';

import 'looks/look.dart';

/// Something on the screen that can be tapped. It is announced to screen
/// readers, and to tests, by its [label]. Without [onTap] it is only
/// announced.
class Tappable extends StatelessWidget {
  const Tappable({
    super.key,
    required this.label,
    required this.child,
    this.onTap,
    this.onLongPress,
  });

  final String label;
  final Widget child;
  final VoidCallback? onTap;

  /// Something else that it does when it is held down. Nobody is told of
  /// that.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: switch (onLongPress) {
        null => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: child,
        ),
        final onLongPress => _Holdable(
          onTap: onTap,
          onLongPress: onLongPress,
          child: child,
        ),
      },
    );
  }
}

/// What does something else when it is held down than when it is tapped.
///
/// A page that is busy may hear that a finger has come down only when that has
/// been lifted again, and would take it for a tap however long it was. So this
/// also goes by when the two happened.
class _Holdable extends StatefulWidget {
  const _Holdable({
    required this.onTap,
    required this.onLongPress,
    required this.child,
  });

  final VoidCallback? onTap;
  final VoidCallback onLongPress;
  final Widget child;

  @override
  State<_Holdable> createState() => _HoldableState();
}

class _HoldableState extends State<_Holdable> {
  Duration _down = Duration.zero;
  bool _wasLong = false;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) => _down = event.timeStamp,
    onPointerUp: (event) =>
        _wasLong = event.timeStamp - _down >= kLongPressTimeout,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _wasLong ? widget.onLongPress() : widget.onTap?.call(),
      onLongPress: widget.onLongPress,
      child: widget.child,
    ),
  );
}

/// What is behind everything on a screen, with [child] in front of it.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, this.inGame = false, required this.child});

  final bool inGame;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Still(
        (look, canvas, size) => look.backdrop(canvas, size, inGame: inGame),
        of: inGame,
      ),
      child,
    ],
  );
}

/// Makes everything under it darker, or paler, while there is something over it. It goes
/// on to the very edges of the screen, where nothing else is, as beside the notch of a
/// phone.
class Dimness extends StatelessWidget {
  const Dimness({super.key});

  @override
  Widget build(BuildContext context) => Drawn(
    (look, canvas, size) => canvas.drawRect(
      (Offset.zero & size).inflate(size.longestSide),
      Paint()..color = look.dimming,
    ),
    child: const SizedBox.expand(),
  );
}

/// What is round words of this [size] that lie on nothing but the [Backdrop].
/// With it they can be read whatever there is to see there.
List<Shadow> haloOf(Look look, double size) => [
  for (var i = 0; i < 3; i++)
    Shadow(color: look.ground, blurRadius: size * 0.38),
];

/// Text that shrinks to fit the space it is given instead of overflowing.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    this.size = 14,
    this.colour,
    this.outline,
    this.bold = false,
    this.figures = false,
    this.onBackdrop = false,
    this.alignment = Alignment.center,
    this.alike = const [],
  });

  final String text;
  final double size;

  /// Other words that are to come out as large as these where each has as much
  /// room. All of them then shrink as the longest has to.
  final List<String> alike;

  /// That of all other words, if it has none of its own.
  final Color? colour;

  /// The colour of a line round each letter, or null for none.
  final Color? outline;
  final bool bold;

  /// Whether it is only figures. Those have nothing below the line, and no
  /// room is kept for it, so that they can be larger in the same height.
  final bool figures;

  /// Whether it lies on nothing but what is behind everything ([haloOf]).
  final bool onBackdrop;
  final Alignment alignment;

  /// How wide the line round a letter is, as a share of [size].
  static const double _outlineWidth = 0.065;

  /// The line is the letter itself, drawn under it a little way off in every
  /// direction. So there is only one text, and it takes no more room.
  static const int _outlineSteps = 16;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(context);
    final outline = this.outline;
    Widget written(String words) => Text(
      words,
      maxLines: 1,
      style: TextStyle(
        fontSize: size,
        height: figures ? look.figureHeight : 1.1,
        leadingDistribution: figures ? TextLeadingDistribution.even : null,
        color: colour ?? look.words,
        shadows: outline == null
            ? (onBackdrop ? haloOf(look, size) : null)
            : [
                for (var i = 0; i < _outlineSteps; i++)
                  Shadow(
                    color: outline,
                    offset: Offset.fromDirection(
                      2 * pi * i / _outlineSteps,
                      size * _outlineWidth,
                    ),
                  ),
              ],
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: alike.isEmpty
          ? written(text)
          // Only the first is seen, but it has the room of the longest.
          : IndexedStack(
              alignment: alignment,
              children: [
                for (final words in [text, ...alike]) written(words),
              ],
            ),
    );
  }
}

/// A rectangular button drawn to whatever size it is given.
class BoardButton extends StatelessWidget {
  const BoardButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.text,
    this.content,
    this.strong = false,
    this.low = false,
    this.alike = const [],
  });

  /// What the button does, for screen readers and tests.
  final String label;

  /// Null when the button cannot be used right now.
  final VoidCallback? onTap;
  final IconData? icon;
  final String? text;

  /// Draws what is on the button, where an icon or a line of text will not
  /// do: in the colour [ink], on a button [height] high.
  final Widget Function(Color ink, double height)? content;

  /// Drawn to stand out, as the thing to press next.
  final bool strong;

  /// Whether it is so low that what is on it is to have nearly all of its height.
  final bool low;

  /// What is on other buttons of the same size, where the words on all of them
  /// are to be equally large.
  final List<String> alike;

  /// Room for a line round the button.
  static const double _line = 1.5;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final strong = this.strong && enabled;
    final ink = lookOf(context).buttonInk(strong: strong);
    return Tappable(
      label: label,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          return Opacity(
            opacity: enabled ? 1 : 0.4,
            child: Drawn(
              (look, canvas, size) => look.button(canvas, size, strong: strong),
              of: strong,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: h * 0.2 + _line,
                    vertical: h * (low ? 0.04 : 0.12) + _line,
                  ),
                  child: content != null
                      ? content!(ink, h)
                      : icon != null
                      // Shrunk to fit where the button is narrow, as text is.
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Icon(
                            icon,
                            size: h * (low ? 0.72 : 0.6),
                            color: ink,
                          ),
                        )
                      : FitText(
                          text ?? label,
                          size: h * (low ? 0.53 : 0.42),
                          colour: ink,
                          bold: true,
                          alike: alike,
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A place in an order, as it is written: 1st, 2nd, 3rd, 4th.
String ordinal(int place) => switch (place) {
  1 => '1st',
  2 => '2nd',
  3 => '3rd',
  _ => '${place}th',
};
