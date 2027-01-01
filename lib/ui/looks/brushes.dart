import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../controls.dart';
import 'look.dart';

// What more than one look draws with.

RRect rounded(Rect place, double corner) =>
    RRect.fromRectAndRadius(place, Radius.circular(corner));

Paint stroke(double width, Color colour) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = colour;

/// From [top] at the top of a place to [foot] at its foot.
Paint downward(Rect place, Color top, Color foot) => Paint()
  ..shader = ui.Gradient.linear(place.topCenter, place.bottomCenter, [
    top,
    foot,
  ]);

/// The dots that count the [tier] on the back of a card, each [dot] wide. They are one
/// above another in its left half. The other half is out of sight in a draw pile, and may
/// be under another card in a hand.
void tierDots(Canvas canvas, Size card, int tier, double dot, Color colour) {
  final w = card.width;
  for (var i = 0; i < tier; i++) {
    canvas.drawCircle(
      Offset(w * 0.29, card.height / 2 + (i - (tier - 1) / 2) * w * 0.26),
      dot / 2,
      Paint()..color = colour,
    );
  }
}

/// A slot in the table for a draw pile to stand in, seen from straight above, where a card
/// is one [unit] wide. It is dark [inside], and has a line round it.
void slot(
  Canvas canvas,
  Rect place,
  double unit, {
  required Color inside,
  required Color line,
}) {
  final hole = rounded(place.deflate(unit * 0.012), unit * 0.05);
  canvas.drawRRect(
    hole.inflate(unit * 0.03),
    Paint()..color = const Color(0x33000000),
  );
  canvas.drawRRect(hole, Paint()..color = inside);
  canvas.drawRRect(hole, stroke(max(0.8, unit * 0.018), line));
}

/// Light that spreads from the edge of a shape, or shade, and has gone
/// [reach] away from it. The shape itself is to be drawn over it. Shade may lie
/// lower than the shape by [down], and there is no gap between the two then.
///
/// It is made of triangles whose colours fade, as anything blurred would have
/// to be blurred again for every frame.
void spread(
  Canvas canvas,
  RRect shape,
  double reach,
  Color colour, {
  double strength = 0.5,
  double down = 0,
}) {
  // Rings of points round the shape, each fainter than the one inside it,
  // with the colour going evenly from one to the next: how far out each is, as
  // a share of [reach], and how much lower than the shape.
  final rings = [
    if (down > 0) (0.0, 0.0),
    for (var ring = 0; ring <= 5; ring++) (ring / 5, down),
  ];
  const turns = 6;
  const around = 4 * (turns + 1);
  // What is thin is no rounder at its ends than that lets it be.
  final round = min(shape.blRadiusX, shape.shortestSide / 2);
  // From a little inside, where the shape will cover it.
  final corner = max(0.0, round - 1);
  final middle = shape.outerRect.deflate(round);
  final corners = [
    middle.bottomRight,
    middle.bottomLeft,
    middle.topLeft,
    middle.topRight,
  ];
  final points = <Offset>[];
  final colours = <Color>[];
  final triangles = <int>[];
  for (final (ring, (far, low)) in rings.indexed) {
    final light = colour.withValues(alpha: strength * pow(1 - far, 2));
    for (var i = 0; i < around; i++) {
      final quarter = i ~/ (turns + 1);
      final angle = (quarter + i % (turns + 1) / turns) * pi / 2;
      points.add(
        corners[quarter] +
            Offset(0, low) +
            Offset.fromDirection(angle, corner + reach * far),
      );
      colours.add(light);
      if (ring == rings.length - 1) continue;
      final a = ring * around + i;
      final b = ring * around + (i + 1) % around;
      triangles.addAll([a, b, a + around, b, a + around, b + around]);
    }
  }
  canvas.drawVertices(
    ui.Vertices(
      VertexMode.triangles,
      points,
      colors: colours,
      indices: triangles,
    ),
    BlendMode.dst,
    Paint(),
  );
}

/// Where one is after going [far] round the edge of [shape], clockwise from
/// its top left corner, and which way one is going there.
(Offset, double) pointOn(RRect shape, double far) {
  final r = shape.blRadiusX;
  final middle = shape.outerRect.deflate(r);
  final sides = [
    (middle.topLeft, middle.width, middle.topRight),
    (middle.topRight, middle.height, middle.bottomRight),
    (middle.bottomRight, middle.width, middle.bottomLeft),
    (middle.bottomLeft, middle.height, middle.topLeft),
  ];
  final corner = r * pi / 2;
  for (final (i, (from, long, to)) in sides.indexed) {
    final way = i * pi / 2;
    final out = Offset.fromDirection(way - pi / 2, r);
    if (far <= long) {
      return (from + out + Offset.fromDirection(way, far), way);
    }
    far -= long;
    if (far <= corner || i == sides.length - 1) {
      final turned = r == 0 ? 0.0 : min(far, corner) / r;
      return (
        to + Offset.fromDirection(way - pi / 2 + turned, r),
        way + turned,
      );
    }
    far -= corner;
  }
  throw StateError('A shape has four sides');
}

/// How far it is round the edge of [shape].
double wayAround(RRect shape) {
  final r = shape.blRadiusX;
  return 2 * (shape.width + shape.height) - 8 * r + 2 * pi * r;
}

/// A cord round the edge of [shape], twisted out of a [dark] strand and a [pale]
/// one. It throws a little [shade].
void cord(
  Canvas canvas,
  RRect shape,
  double thick,
  Color dark,
  Color pale,
  Color shade,
) {
  canvas.drawRRect(
    shape.shift(Offset(0, thick * 0.25)),
    stroke(thick, shade.withValues(alpha: 0.28)),
  );
  canvas.drawRRect(shape, stroke(thick, dark));
  final whole = wayAround(shape);
  final count = (whole / (thick * 0.74)).round();
  final path = Path();
  for (var i = 0; i < count; i++) {
    final (at, way) = pointOn(shape, whole * i / count);
    final along = Offset.fromDirection(way, thick * 0.3);
    final across = Offset.fromDirection(way + pi / 2, thick * 0.27);
    final (a, b) = (at - along + across, at + along - across);
    path
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
  }
  canvas.drawPath(
    path,
    stroke(thick * 0.42, pale)..strokeCap = StrokeCap.round,
  );
}

/// The [name] of the game as a [picture], or in the letters that everything is
/// written in while that is not there. They are [size] large, and stand where
/// letters would: whatever goes on beyond them in the picture does so here.
class PictureOfName extends StatelessWidget {
  const PictureOfName(
    this.name,
    this.picture, {
    super.key,
    required this.letters,
    required this.scale,
    required this.size,
    required this.alignment,
  });

  final String name;
  final ui.Image? picture;

  /// Where the letters are in the picture, and how large it is to be drawn for
  /// them to have the right size.
  final Rect letters;
  final double scale;

  final double size;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final picture = this.picture;
    if (picture == null) {
      return FitText(name, size: size, bold: true, alignment: alignment);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Semantics(
        label: name,
        child: Drawn(
          (_, canvas, _) => canvas.drawImageRect(
            picture,
            Offset.zero &
                Size(picture.width.toDouble(), picture.height.toDouble()),
            -letters.topLeft * scale &
                Size(picture.width * scale, picture.height * scale),
            Paint()..filterQuality = FilterQuality.medium,
          ),
          of: (picture, scale),
          size: letters.size * scale,
        ),
      ),
    );
  }
}
