import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'palette.dart';

// Each resource has a shape as well as a colour, and so has the wild token.
// They are what is printed on the tokens and the cards on the table. The
// symbols that count things, in a hand or a cost, do not show them.

/// How far each shape is turned clockwise, in degrees, so that none of them
/// lies square to what it is printed on. It is the same wherever it is shown.
double tiltOf(Resource? resource) => switch (resource) {
  Resource.white => 14,
  Resource.blue => -22,
  Resource.green => 16,
  Resource.red => -13,
  Resource.black => -18,
  null => 12,
};

/// The outline of the shape of [resource], or of the wild token when it is
/// null, at its tilt and as large as fits in the circle inside [box].
Path shapeOf(Resource? resource, Rect box) {
  final centre = box.center;
  final radius = box.shortestSide / 2;
  Path corners(List<(double, double)> points) => Path()
    ..addPolygon([
      for (final (x, y) in points) centre + Offset(x, y) * radius,
    ], true);

  /// A rectangle that reaches [x] and [y] from the middle, with [cut] taken
  /// off each side at every corner.
  Path rectangle(double x, double y, [double cut = 0]) => corners([
    (-x + cut, -y),
    (x - cut, -y),
    if (cut > 0) (x, -y + cut),
    (x, y - cut),
    if (cut > 0) (x - cut, y),
    (-x + cut, y),
    if (cut > 0) (-x, y - cut),
    (-x, -y + cut),
  ]);

  final upright = switch (resource) {
    // A triangle standing on its point, with the other two corners cut off.
    Resource.white => corners(const [
      (-0.52, -0.7),
      (0.52, -0.7),
      (0.95, -0.27),
      (0, 0.95),
      (-0.95, -0.27),
    ]),
    Resource.blue =>
      Path()..addOval(
        Rect.fromCenter(
          center: centre,
          width: radius * 1.96,
          height: radius * 1.36,
        ),
      ),
    Resource.green => rectangle(0.88, 0.62, 0.26),
    Resource.red => rectangle(0.78, 0.78, 0.3),
    Resource.black => rectangle(0.84, 0.54),
    null => rectangle(0.7, 0.7),
  };
  return upright.transform(
    (Matrix4.translationValues(centre.dx, centre.dy, 0)
          ..rotateZ(tiltOf(resource) * pi / 180)
          ..multiply(Matrix4.translationValues(-centre.dx, -centre.dy, 0)))
        .storage,
  );
}

/// Draws that shape in its colour, with a thin line round it.
void paintShape(
  Canvas canvas,
  Resource? resource,
  Rect box, {
  required Color line,
}) {
  final shape = shapeOf(resource, box);
  canvas.drawPath(
    shape,
    Paint()..color = resource == null ? wildColour : colourOf(resource),
  );
  canvas.drawPath(
    shape,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.miter
      ..strokeWidth = max(0.75, box.shortestSide * 0.05)
      ..color = line,
  );
}

/// The shape of a resource in its colour, as it is on a card.
class ShapeSymbol extends StatelessWidget {
  const ShapeSymbol(this.resource, {super.key, required this.size});

  final Resource resource;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _ShapePainter(resource));
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.resource);

  final Resource resource;

  @override
  void paint(Canvas canvas, Size size) => paintShape(
    canvas,
    resource,
    Offset.zero & size,
    line: shapeLineOnCardOf(resource),
  );

  @override
  bool shouldRepaint(_ShapePainter old) => old.resource != resource;
}
