import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// Something on the screen that can be tapped. It is announced to screen
/// readers, and to tests, by its [label]. Without [onTap] it is only
/// announced.
class Tappable extends StatelessWidget {
  const Tappable({
    super.key,
    required this.label,
    required this.child,
    this.onTap,
  });

  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}

/// Text that shrinks to fit the space it is given instead of overflowing.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    this.size = 14,
    this.colour = textColour,
    this.outline,
    this.bold = false,
    this.figures = false,
    this.alignment = Alignment.center,
  });

  final String text;
  final double size;
  final Color colour;

  /// The colour of a line round each letter, or null for none.
  final Color? outline;
  final bool bold;

  /// Whether it is only figures. Those have nothing below the line, and no
  /// room is kept for it, so that they can be larger in the same height.
  final bool figures;
  final Alignment alignment;

  /// How wide the line round a letter is, as a share of [size].
  static const double _outlineWidth = 0.065;

  /// The line is the letter itself, drawn under it a little way off in every
  /// direction. So there is only one text, and it takes no more room.
  static const int _outlineSteps = 16;

  @override
  Widget build(BuildContext context) {
    final outline = this.outline;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: size,
          height: figures ? 0.76 : 1.1,
          leadingDistribution: figures ? TextLeadingDistribution.even : null,
          color: colour,
          shadows: outline == null
              ? null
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
      ),
    );
  }
}

/// A plain rectangular button drawn to whatever size it is given.
class BoardButton extends StatelessWidget {
  const BoardButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.text,
    this.content,
    this.strong = false,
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

  /// Drawn filled in, as the thing to press next.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fill = strong && enabled ? accentColour : backgroundColour;
    final ink = strong && enabled ? inkColour : textColour;
    return Tappable(
      label: label,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          return Opacity(
            opacity: enabled ? 1 : 0.4,
            child: Container(
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(
                horizontal: h * 0.2,
                vertical: h * 0.12,
              ),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(h * 0.2),
                border: Border.all(
                  color: strong && enabled ? accentColour : cardLineColour,
                  width: 1.5,
                ),
              ),
              child: content != null
                  ? content!(ink, h)
                  : icon != null
                  // Shrunk to fit where the button is narrow, as text is.
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Icon(icon, size: h * 0.6, color: ink),
                    )
                  : FitText(
                      text ?? label,
                      size: h * 0.42,
                      colour: ink,
                      bold: true,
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
