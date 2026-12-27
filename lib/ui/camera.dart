import 'dart:math';

import 'package:flutter/widgets.dart';

/// How the table is seen: by an eye above it and a little in front, looking
/// down at the middle of it.
///
/// This is real perspective. Things further off are drawn smaller, lines
/// that run away from the viewer draw together, round things look oval, and
/// whatever stands up from the table shows its near side and leans a little
/// outward from the middle of the view.
///
/// Places on the table are measured flat, as on a plan: x to the right, y
/// towards the viewer, and height above the table. One unit of the table is
/// one pixel of the screen at the point the eye looks at.
class Camera {
  Camera._(this.lookAt, this.centre, this.distance);

  /// The camera that shows [ground], a stretch of the table, in the middle
  /// of [view] on the screen. A stretch no larger than [roomIn] the view
  /// fits inside it.
  factory Camera.over(Rect ground, Rect view) {
    final half = ground.height / 2;
    final near = half * _cos / (1 - _reach);
    final far = half * _cos / (1 + _reach);
    return Camera._(
      ground.center,
      Offset(view.center.dx, view.center.dy - (near - far) / 2),
      max(1, half) * _sin / _reach,
    );
  }

  /// How far from straight overhead the eye looks down, in radians.
  static const double tilt = 0.4;

  /// How large the far edge of the table is drawn, next to the near edge.
  static const double farScale = 0.85;

  static final double _sin = sin(tilt);
  static final double _cos = cos(tilt);

  /// How much nearer the near edge is than the middle, as a share of the
  /// distance to the middle. The far edge is as much further off.
  static const double _reach = (1 - farScale) / (1 + farScale);

  /// The largest stretch of table that can be shown in a view of this size.
  /// It is narrower than the view, because its near edge is drawn larger
  /// than life, and deeper, because depth is seen foreshortened.
  static Size roomIn(Size view) => Size(
    view.width * (1 - _reach),
    view.height * (1 - _reach * _reach) / _cos,
  );

  /// How far in from the side of such a [room] something reaches at its far edge,
  /// if that is so far [inward] from the side of the view. There the table is seen
  /// narrower than the view, so it is not as far.
  static double reachOver(Size room, double inward) {
    final view = room.width / (1 - _reach);
    return room.width / 2 - (view / 2 - inward) * (1 + _reach);
  }

  /// The point of the table the eye looks at, and where on the screen that
  /// point is seen.
  final Offset lookAt;
  final Offset centre;

  /// How far the eye is from that point.
  final double distance;

  /// How near something is: 1 at the point looked at, less when nearer the
  /// eye, more when further off. Sizes on the screen go by one over this.
  double _nearness(Offset at, double height) =>
      1 - ((at.dy - lookAt.dy) * _sin + height * _cos) / distance;

  /// Where on the screen a point of the table is seen, [height] above it.
  Offset project(Offset at, [double height = 0]) {
    final w = _nearness(at, height);
    return Offset(
      centre.dx + (at.dx - lookAt.dx) / w,
      centre.dy + ((at.dy - lookAt.dy) * _cos - height * _sin) / w,
    );
  }

  /// The point of the table straight under the eye, and how high the eye is above
  /// that.
  late final Offset under = lookAt + Offset(0, distance * _sin);
  late final double high = distance * _cos;

  /// Where on the table the top of something is seen that stands at [foot] and is so
  /// high, and the other way round, where it stands if its top is [seen] there.
  Offset topOf(Offset foot, double height) =>
      foot + (foot - under) * (height / (high - height));
  Offset footOf(Offset seen, double height) =>
      seen + (under - seen) * (height / high);

  /// How far a point is seen from another that is one unit under it, at that place on
  /// the table. The upper one is always seen further off.
  Offset leanAt(Offset at) => (at - under) / high;

  /// How many pixels wide one unit is drawn at a point of the table.
  double scaleAt(Offset at, [double height = 0]) => 1 / _nearness(at, height);

  /// The point of the table that is seen at a point of the screen.
  Offset unproject(Offset onScreen) {
    final down = onScreen.dy - centre.dy;
    final towards = down * distance / (distance * _cos + down * _sin);
    final w = 1 - towards * _sin / distance;
    return Offset(
      lookAt.dx + (onScreen.dx - centre.dx) * w,
      lookAt.dy + towards,
    );
  }

  /// Takes a point of the table, with its height as z, to the screen. A
  /// widget drawn through this lies flat on the table; moved up along z
  /// first, it floats that high above it.
  late final Matrix4 matrix = () {
    final s = _sin / distance;
    final c = _cos / distance;
    final k = 1 + lookAt.dy * s;
    return Matrix4.zero()
      ..setEntry(0, 0, 1)
      ..setEntry(0, 1, -centre.dx * s)
      ..setEntry(0, 2, -centre.dx * c)
      ..setEntry(0, 3, centre.dx * k - lookAt.dx)
      ..setEntry(1, 1, _cos - centre.dy * s)
      ..setEntry(1, 2, -_sin - centre.dy * c)
      ..setEntry(1, 3, centre.dy * k - lookAt.dy * _cos)
      ..setEntry(2, 2, 1)
      ..setEntry(3, 1, -s)
      ..setEntry(3, 2, -c)
      ..setEntry(3, 3, k);
  }();
}
