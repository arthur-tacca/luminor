import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';

// Each resource has a shape as well as a colour, and so has the wild token.
// They are for a look to print on the tokens and the cards on the table. The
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

  /// A triangle that stands on one of its sides, its corners a little rounded.
  Path triangle() {
    final path = Path();
    for (final corner in const [-90, 30, 150]) {
      path.arcTo(
        Rect.fromCircle(
          center:
              centre + Offset.fromDirection(corner * pi / 180, radius * 0.85),
          radius: radius * 0.14,
        ),
        (corner - 60) * pi / 180,
        120 * pi / 180,
        false,
      );
    }
    return path..close();
  }

  final upright = switch (resource) {
    Resource.white => triangle(),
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
  return tilted(upright, resource, centre);
}

/// The [upright] shape of [resource] at its tilt, turned about [centre].
Path tilted(Path upright, Resource? resource, Offset centre) =>
    turned(upright, tiltOf(resource), centre);

/// A [path] turned about [centre] by so many [degrees] to the right.
Path turned(Path path, num degrees, Offset centre) => path.transform(
  (Matrix4.translationValues(centre.dx, centre.dy, 0)
        ..rotateZ(degrees * pi / 180)
        ..multiply(Matrix4.translationValues(-centre.dx, -centre.dy, 0)))
      .storage,
);

/// On which side of a line from [a] to [b] something is: more than nothing for what is to
/// the right of it, as one goes along it.
double sideOf(Offset a, Offset b, Offset at) =>
    (b.dx - a.dx) * (at.dy - a.dy) - (b.dy - a.dy) * (at.dx - a.dx);

/// Those of some [things] that are on the outside of all of them, clockwise as it is seen
/// on the screen, where y goes down.
List<T> outermost<T>(Iterable<T> things, Offset Function(T) at) {
  final all = things.toList()
    ..sort((a, b) {
      final order = at(a).dx.compareTo(at(b).dx);
      return order != 0 ? order : at(a).dy.compareTo(at(b).dy);
    });
  // One side of them, without the last there.
  Iterable<T> side(Iterable<T> things) {
    final line = <T>[];
    for (final next in things) {
      while (line.length > 1 &&
          sideOf(at(line[line.length - 2]), at(line.last), at(next)) <= 1e-7) {
        line.removeLast();
      }
      line.add(next);
    }
    return line.take(max(0, line.length - 1));
  }

  return [...side(all), ...side(all.reversed)];
}
