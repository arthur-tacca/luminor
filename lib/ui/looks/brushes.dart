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

/// Light that spreads from the edge of a shape, or shade, and has gone
/// [reach] away from it. The shape itself is to be drawn over it.
///
/// It is made of triangles whose colours fade, as anything blurred would have
/// to be blurred again for every frame.
void spread(
  Canvas canvas,
  RRect shape,
  double reach,
  Color colour, {
  double strength = 0.5,
}) {
  // Rings of points round the shape, each fainter than the one inside it,
  // with the colour going evenly from one to the next.
  const rings = 5;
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
  for (var ring = 0; ring <= rings; ring++) {
    final far = ring / rings;
    final light = colour.withValues(alpha: strength * pow(1 - far, 2));
    for (var i = 0; i < around; i++) {
      final quarter = i ~/ (turns + 1);
      final angle = (quarter + i % (turns + 1) / turns) * pi / 2;
      points.add(
        corners[quarter] + Offset.fromDirection(angle, corner + reach * far),
      );
      colours.add(light);
      if (ring == rings) continue;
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

/// The name of the game as a [picture], or in the letters that everything is
/// written in while that is not there. They are [size] large, and stand where
/// letters would: whatever goes on beyond them in the picture does so here.
class PictureOfName extends StatelessWidget {
  const PictureOfName(
    this.picture, {
    super.key,
    required this.letters,
    required this.scale,
    required this.size,
    required this.alignment,
  });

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
      return FitText('Luminor', size: size, bold: true, alignment: alignment);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Semantics(
        label: 'Luminor',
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
