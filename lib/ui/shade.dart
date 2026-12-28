import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'board_layout.dart';

/// A point on the outside of something solid: where it is as seen from straight above,
/// and how high over the foot of the thing.
typedef Corner = (Offset, double);

/// The shadow that something solid throws on whatever is flat under it.
///
/// It begins at the foot of the thing, where it is sharp, and gets softer the higher
/// that is which throws it, as the sun is no point. All of it is made of triangles whose
/// colours fade: nothing blurred would be sharp at one end and soft at the other.
///
/// Everything here is in some unit, such as the width of a token, from the middle of the
/// thing.
class Shade {
  /// That of a thing by its corners. If it has hollows it is in several parts that have
  /// none, and stands on the first.
  Shade(List<List<Corner>> parts)
    : _parts = [for (final corners in parts) _Part(corners)],
      _foot = _Part([
        for (final corner in parts.first)
          if (corner.$2 == 0) corner,
      ]);

  /// That of something round that is one unit across, such as a pile of chips.
  factory Shade.round(double high) => _round[high] ??= () {
    final outline = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: 0.5));
    return Shade([
      [...ring(outline, 0), ...ring(outline, high)],
    ]);
  }();
  static final Map<double, Shade> _round = {};

  /// That of something that is as wide as this [box] from its foot to its top.
  Shade.box(Rect box, double high)
    : this([
        [
          for (final up in [0.0, high])
            for (final corner in [
              box.topLeft,
              box.topRight,
              box.bottomRight,
              box.bottomLeft,
            ])
              (corner, up),
        ],
      ]);

  final List<_Part> _parts;
  final _Part _foot;

  /// The corners of something that has that [outline] at some height.
  static List<Corner> ring(Path outline, double high) {
    // How far it is along a path is only found out to a part of a point. So one that is
    // no more than a few points across is measured when it is much larger.
    const larger = 100.0;
    final large = outline.transform(
      Matrix4.diagonal3Values(larger, larger, 1).storage,
    );
    return [
      for (final line in large.computeMetrics())
        for (var i = 0; i < _around; i++)
          (
            line.getTangentForOffset(line.length * i / _around)!.position /
                larger,
            high,
          ),
    ];
  }

  static const int _around = 64;

  /// How far it goes, for a thing whose middle is over that point and which is so far
  /// [above] the ground.
  Rect reach(Offset at, double unit, double above) {
    final all = _parts
        .map((part) => part.reach(above))
        .followedBy([_foot.reach(0).inflate(_footReach)])
        .reduce((a, b) => a.expandToInclude(b));
    return Rect.fromLTRB(
      at.dx + all.left * unit - 1,
      at.dy + all.top * unit - 1,
      at.dx + all.right * unit + 1,
      at.dy + all.bottom * unit + 1,
    );
  }

  /// Draws it, all of it as dark as that. On something that is so much [nearer] to the
  /// thing than the ground is, it is sharper.
  void draw(
    Canvas canvas,
    Offset at,
    double unit,
    double above, {
    double dark = darkness,
    double nearer = 0,
  }) {
    // Where two parts of a thing throw one, that is no darker.
    final asOne = _parts.length > 1;
    if (asOne) {
      canvas.saveLayer(
        reach(at, unit, above),
        Paint()..color = Color.fromRGBO(0, 0, 0, dark),
      );
    }
    for (final part in _parts) {
      part.draw(canvas, at, unit, above, asOne ? 1 : dark, nearer);
    }
    if (asOne) canvas.restore();
  }

  /// Draws the darkness round the foot of the thing, where little of the sky is seen. It
  /// goes as soon as that leaves the ground.
  void drawFoot(Canvas canvas, Offset at, double unit, double above) {
    final dark = _footDark * (1 - above / _footReach);
    if (dark > 0) _foot.glow(canvas, at, unit, _footReach, dark);
  }

  /// How dark a shadow is at its darkest, that of a card or a tile as well, and how wide
  /// its edge is for each unit that whatever throws it is above the ground.
  static const double darkness = 0.225;
  static const double _soft = 0.17;

  /// The same for what is round the foot, and how far that goes.
  static const double _footDark = 0.105;
  static const double _footReach = 0.26;
}

/// A corner of something dark on the ground, and how far it is from being all dark to not
/// being dark at all there.
typedef _Edge = ({Offset at, double soft});

/// All that is dark because of one solid thing that has no hollows.
class _Part {
  _Part(List<Corner> corners) {
    // Where the light takes each of them on the ground.
    final all =
        [for (final (at, high) in corners) (at + lightSlant * high, high)]
          ..sort((a, b) {
            final order = a.$1.dx.compareTo(b.$1.dx);
            return order != 0 ? order : a.$1.dy.compareTo(b.$1.dy);
          });
    // Clockwise as it is seen on the screen, where y goes down.
    _outline.addAll(
      _distinct([
        ..._chain(all),
        ..._chain(all.reversed),
      ], (corner) => corner.$1),
    );
  }

  /// The outside of all that, and how high each corner of it is which throws it.
  final List<Corner> _outline = [];

  /// Of two points that are next to nothing apart one will do: which way it goes from the
  /// one to the other says little.
  static List<T> _distinct<T>(List<T> points, Offset Function(T) at) {
    const least = 0.008;
    final apart = <T>[];
    for (final next in points) {
      if (apart.isEmpty || (at(next) - at(apart.last)).distance > least) {
        apart.add(next);
      }
    }
    while (apart.length > 1 &&
        (at(apart.first) - at(apart.last)).distance <= least) {
      apart.removeLast();
    }
    return apart.length < 3 ? const [] : apart;
  }

  /// On which side of a line from [a] to [b] something is: more than nothing for what is
  /// to the right of it, as one goes along it.
  static double _side(Offset a, Offset b, Offset at) =>
      (b.dx - a.dx) * (at.dy - a.dy) - (b.dy - a.dy) * (at.dx - a.dx);

  /// One side of the outline of some points, without the last of them.
  static List<Corner> _chain(Iterable<Corner> points) {
    final line = <Corner>[];
    for (final next in points) {
      while (line.length > 1 &&
          _side(line[line.length - 2].$1, line.last.$1, next.$1) <= 1e-7) {
        line.removeLast();
      }
      line.add(next);
    }
    if (line.isNotEmpty) line.removeLast();
    return line;
  }

  /// The way out from the side of a shape that goes from [a] to [b].
  static Offset _outward(Offset a, Offset b) {
    final Offset(:dx, :dy, :distance) = b - a;
    return Offset(dy, -dx) / distance;
  }

  Rect reach(double above) {
    if (_outline.isEmpty) return Rect.zero;
    var (left, top) = (double.infinity, double.infinity);
    var (right, bottom) = (double.negativeInfinity, double.negativeInfinity);
    var highest = 0.0;
    for (final (at, high) in _outline) {
      left = min(left, at.dx);
      top = min(top, at.dy);
      right = max(right, at.dx);
      bottom = max(bottom, at.dy);
      highest = max(highest, high);
    }
    return Rect.fromLTRB(
      left,
      top,
      right,
      bottom,
    ).shift(lightSlant * above).inflate((above + highest) * Shade._soft / 2);
  }

  /// The edge of a shadow is half as dark where the outline is. So what is all dark is less
  /// than that, and from there on out it gets lighter, round the corners as well.
  void draw(
    Canvas canvas,
    Offset at,
    double unit,
    double above,
    double dark,
    double nearer,
  ) {
    if (_outline.isEmpty) return;
    final edges = [
      for (final (at, high) in _outline)
        (
          at: at,
          // It is never sharper than a point of the screen.
          soft: max(0.7 / unit, (high + above - nearer) * Shade._soft),
        ),
    ];
    // Of something thin, or far up, nothing is all dark: then it begins further out.
    var (inside, share) = (_within(edges, 1), 1.0);
    if (inside.isEmpty) {
      (inside, share) = (edges, 0);
      for (var step = 0.5; step > 0.02; step /= 2) {
        final less = _within(edges, share + step);
        if (less.isNotEmpty) (inside, share) = (less, share + step);
      }
    }
    final first = (1 - share) / 2;
    final moved = at + lightSlant * (above * unit);
    _mesh(
      canvas,
      inside,
      (edge, outward, far) =>
          moved + (edge.at + outward * (edge.soft * (1 - first) * far)) * unit,
      (far) {
        final out = first + (1 - first) * far;
        return dark * (1 - out * out * (3 - 2 * out));
      },
    );
  }

  /// What is left of a shape if so much of half of its soft edge is taken off all round.
  static List<_Edge> _within(List<_Edge> edges, double share) {
    var left = edges;
    for (final (i, from) in edges.indexed) {
      final to = edges[(i + 1) % edges.length];
      final inward = _outward(from.at, to.at) * (-share / 2);
      final (a, b) = (from.at + inward * from.soft, to.at + inward * to.soft);
      final next = <_Edge>[];
      for (final (j, one) in left.indexed) {
        final other = left[(j + 1) % left.length];
        final (here, there) = (_side(a, b, one.at), _side(a, b, other.at));
        if (here >= 0) next.add(one);
        if (here * there < 0) {
          final way = here / (here - there);
          next.add((
            at: Offset.lerp(one.at, other.at, way)!,
            soft: one.soft + (other.soft - one.soft) * way,
          ));
        }
      }
      if (next.length < 3) return const [];
      left = next;
    }
    return _distinct(left, (edge) => edge.at);
  }

  /// It fades out from its edge on, as far as that.
  void glow(Canvas canvas, Offset at, double unit, double reach, double dark) =>
      _mesh(
        canvas,
        [for (final (at, _) in _outline) (at: at, soft: 0)],
        (edge, outward, far) => at + (edge.at + outward * (far * reach)) * unit,
        (far) => dark * (1 - far) * (1 - far),
      );

  /// A shape, and rings of points round it with the colour going evenly from one to the
  /// next: how far out each is goes from 0 to 1. No two of the triangles lie on each other,
  /// or it would be darker there.
  static void _mesh(
    Canvas canvas,
    List<_Edge> shape,
    Offset Function(_Edge edge, Offset outward, double far) place,
    double Function(double far) dark,
  ) {
    const rings = 6;
    if (shape.length < 3) return;
    final rim = <(_Edge, Offset)>[];
    for (final (i, edge) in shape.indexed) {
      final before = shape[(i + shape.length - 1) % shape.length];
      final after = shape[(i + 1) % shape.length];
      final from = _outward(before.at, edge.at).direction;
      var turn = _outward(edge.at, after.at).direction - from;
      turn -= (turn / (2 * pi)).round() * 2 * pi;
      // It goes round a corner in several steps.
      final steps = turn.abs() < 0.2 ? 0 : (turn.abs() / 0.35).ceil();
      for (var step = 0; step <= steps; step++) {
        final part = steps == 0 ? 0.5 : step / steps;
        rim.add((edge, Offset.fromDirection(from + turn * part)));
      }
    }
    final around = rim.length;
    final places = <Offset>[];
    final colours = <Color>[];
    final triangles = <int>[
      for (var i = 1; i < around - 1; i++) ...[0, i, i + 1],
    ];
    for (var ring = 0; ring <= rings; ring++) {
      final colour = Color.fromRGBO(0, 0, 0, dark(ring / rings));
      for (final (i, (edge, outward)) in rim.indexed) {
        places.add(place(edge, outward, ring / rings));
        colours.add(colour);
        if (ring == rings) continue;
        final a = ring * around + i;
        final b = ring * around + (i + 1) % around;
        triangles.addAll([a, b, a + around, b, a + around, b + around]);
      }
    }
    canvas.drawVertices(
      ui.Vertices(
        VertexMode.triangles,
        places,
        colors: colours,
        indices: triangles,
      ),
      BlendMode.dst,
      Paint(),
    );
  }
}

/// One thing that throws a shadow: where the middle of its foot belongs on the ground,
/// and how far it is above that, in the unit that its [shade] is in.
typedef Caster = ({Shade shade, Offset at, double above});

/// The shadows of some things on what is under them, as one: where those of two of them
/// fall, it is no darker.
class Shades extends StatelessWidget {
  const Shades(
    this.casters, {
    super.key,
    required this.unit,
    this.on,
    this.strength = 1,
    this.feet = true,
  });

  final List<Caster> casters;
  final double unit;

  /// All that they fall on, if that is not everything.
  final Path? on;

  /// How much there is of them, from 0 to 1.
  final double strength;

  /// Whether it is dark round their feet as well.
  final bool feet;

  /// Everything that they darken.
  Rect get reach => casters
      .map((caster) => caster.shade.reach(caster.at, unit, caster.above))
      .reduce((a, b) => a.expandToInclude(b));

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ShadesPainter(this));

  void paint(Canvas canvas) {
    canvas.save();
    if (on case final on?) canvas.clipPath(on);
    if (feet) {
      for (final (:shade, :at, :above) in casters) {
        shade.drawFoot(canvas, at, unit, above);
      }
    }
    final dark = Shade.darkness * strength;
    if (casters.length == 1) {
      final (:shade, :at, :above) = casters.single;
      shade.draw(canvas, at, unit, above, dark: dark);
    } else {
      canvas.saveLayer(reach, Paint()..color = Color.fromRGBO(0, 0, 0, dark));
      for (final (:shade, :at, :above) in casters) {
        shade.draw(canvas, at, unit, above, dark: 1);
      }
      canvas.restore();
    }
    canvas.restore();
  }
}

class _ShadesPainter extends CustomPainter {
  _ShadesPainter(this.shades);

  final Shades shades;

  @override
  void paint(Canvas canvas, Size size) => shades.paint(canvas);

  /// It is only built again when something in it has moved.
  @override
  bool shouldRepaint(_ShadesPainter old) => true;
}
