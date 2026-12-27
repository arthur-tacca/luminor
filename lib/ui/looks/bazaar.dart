import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../game/game.dart';
import '../clusters.dart';
import '../shapes.dart';
import 'brushes.dart';
import 'pictures.dart';
import 'vessels.dart';

/// A game of merchants, on a printed cloth in a covered market.
///
/// The resources are baskets, each in the shape of its resource and full of what
/// is brought here from far away: salt, the blue flowers of the butterfly pea,
/// cardamom, chillies and pepper. The wild token is a bowl of saffron, which pays
/// for any other. The cards show the tools of the trade, then how its goods
/// travel, and then where the road leads. The players are merchants from all
/// along it, and the patrons are the kitchens of palaces.
class Bazaar extends VesselLook {
  Bazaar() : super(Pictures('assets/looks/bazaar'));

  @override
  String get id => 'bazaar';

  @override
  String get name => 'Bazaar';

  @override
  List<List<String>> get scenes => const [
    ['mortar', 'scales', 'sack', 'abacus'],
    ['camel', 'dhow', 'elephant', 'carpet'],
    ['caravan', 'harbour', 'palace', 'market'],
  ];

  @override
  List<(String, Color)> get faces => const [
    ('camel', Color(0xFF3F8784)),
    ('fennec', Color(0xFF4C8A82)),
    ('elephant', Color(0xFF8A5478)),
    ('tiger', Color(0xFF4F7F8C)),
    ('peacock', Color(0xFFC98A63)),
    ('redpanda', Color(0xFF6F8A92)),
    ('goat', Color(0xFFB0664E)),
    ('owl', Color(0xFFC08F6C)),
    ('pangolin', Color(0xFF47808A)),
    ('yak', Color(0xFF8F7A9E)),
    ('hoopoe', Color(0xFF7D5078)),
    ('chameleon', Color(0xFFC27A62)),
  ];

  // ---- colours

  /// The glaze of the tiles, turquoise, marks the player to move, the button to
  /// press and whatever is chosen.
  static const Finish _finish = Finish(
    words: Color(0xFFFBEBD3),
    lesserWords: Color(0xFFDFC1A8),
    points: Color(0xFFFFE2A0),
    mark: Color(0xFF17B5AF),
    markTop: Color(0xFF3AD6CD),
    markPale: Color(0xFFC2FFF8),
    markDeep: Color(0xFF0F9E99),
    markInk: Color(0xFF07262A),
    metal: Color(0xFFCB9238),
    metalPale: Color(0xFFF8D384),
    metalDeep: Color(0xFF80541A),
    board: Color(0xFF3F1530),
    boardDeep: Color(0xFF220819),
    table: Color(0xFF7A1546),
    edge: Color(0xFF5E1038),
    edgeDeep: Color(0xFF2E061C),
    vessel: Color(0xFFC9954E),
    stud: Color(0xFFF4E8CC),
    farTop: Color(0xFF8A5236),
    farFoot: Color(0xFF5E3526),
    shade: Color(0xFF16060E),
  );

  @override
  Finish get finish => _finish;

  @override
  Color get ground => const Color(0xFF3D1130);

  @override
  Color get dimming => const Color(0xB31A0612);

  @override
  Color get tooHigh => const Color(0xFFFFA07A);

  @override
  List<Color> get backs => const [
    Color(0xFF2A6B70),
    Color(0xFF8E4E30),
    Color(0xFF56325F),
  ];

  @override
  Ware wareOf(Resource? resource) => _wares[resource]!;

  static const Color _white = Color(0xFFFFFAF0);
  static const Color _dark = Color(0xFF2E1420);

  static const Map<Resource?, Ware> _wares = {
    Resource.white: Ware(
      main: Color(0xFFF4EEE4),
      pale: Color(0xFFF4EEE4),
      edge: Color(0xFF85706A),
      ink: _dark,
      line: Color(0xFFFFFFFF),
      painted: Color(0xFFFFFBF2),
      card: Color(0xFFD6CAC0),
      strip: Color(0xFF7E6C6A),
      stripFoot: Color(0xFF62514F),
    ),
    Resource.blue: Ware(
      main: Color(0xFF2A4BE0),
      pale: Color(0xFF8AA2FF),
      edge: Color(0xFF0C1C66),
      ink: _white,
      line: Color(0xFF0C1F70),
      painted: Color(0xFF2F52EA),
      card: Color(0xFF2850C6),
      strip: Color(0xFF122A74),
      stripFoot: Color(0xFF0B1B50),
    ),
    Resource.green: Ware(
      main: Color(0xFF2A8F3C),
      pale: Color(0xFF7BD083),
      edge: Color(0xFF08331A),
      ink: _white,
      line: Color(0xFF0A3D1C),
      painted: Color(0xFF2E9A42),
      card: Color(0xFF2B8748),
      strip: Color(0xFF0D4828),
      stripFoot: Color(0xFF062F19),
    ),
    Resource.red: Ware(
      main: Color(0xFFD0181F),
      pale: Color(0xFFFF8476),
      edge: Color(0xFF4E060C),
      ink: _white,
      line: Color(0xFF5E0810),
      painted: Color(0xFFE2262A),
      card: Color(0xFFB4212E),
      strip: Color(0xFF640E1A),
      stripFoot: Color(0xFF44070F),
    ),
    Resource.black: Ware(
      main: Color(0xFF211D22),
      pale: Color(0xFFADA4AE),
      edge: Color(0xFFBDB2BC),
      ink: _white,
      line: Color(0xFF000000),
      painted: Color(0xFF1C181C),
      card: Color(0xFF322F39),
      strip: Color(0xFF4A4552),
      stripFoot: Color(0xFF37323E),
    ),
    null: Ware(
      main: Color(0xFFEBA526),
      pale: Color(0xFFFFCB62),
      edge: Color(0xFF6E3E08),
      ink: _dark,
      line: Color(0xFFFFE9B4),
      painted: Color(0xFFE79A1E),
    ),
  };

  /// What the border of the cloth is printed with, by turns.
  static const Color _thread = Color(0xFFE39A3D);
  static const Color _leaf = Color(0xFFC2476F);
  static const Color _border = Color(0xFF4C0D33);

  // ---- words

  @override
  String get font => 'Lalezar';

  @override
  double get figureHeight => 0.77;

  @override
  Rect get titleLetters => const Rect.fromLTRB(39, 92, 861, 258);

  @override
  double get titleSize => 186;

  // ---- what is behind everything

  @override
  double get nearAcross => 0.42;

  @override
  double get tableAcross => 2.35;

  /// A border is printed on the cloth, with a leaf in turns of two colours
  /// between two lines of gold.
  @override
  void rim(Canvas canvas, RRect shape, double unit) {
    final wide = unit * 0.2;
    final line = max(0.8, unit * 0.018);
    canvas.drawRRect(shape.deflate(wide / 2), stroke(wide, _border));
    canvas.drawRRect(shape.deflate(unit * 0.035), stroke(line, _thread));
    canvas.drawRRect(shape.deflate(wide), stroke(line, _thread));
    final middle = shape.deflate(unit * 0.118);
    final whole = wayAround(middle);
    // An even number of them, so that the turns come out.
    final count = (whole / (unit * 0.19) / 2).round() * 2;
    final long = unit * 0.062, across = unit * 0.031;
    for (final (turn, colour) in const [_thread, _leaf].indexed) {
      final leaves = Path();
      for (var i = turn; i < count; i += 2) {
        final (at, way) = pointOn(middle, whole * i / count);
        final along = Offset.fromDirection(way, long);
        final out = Offset.fromDirection(way + pi / 2, across * 2);
        final (a, b) = (at - along, at + along);
        final (c, d) = (at + out, at - out);
        leaves
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(c.dx, c.dy, b.dx, b.dy)
          ..quadraticBezierTo(d.dx, d.dy, a.dx, a.dy);
      }
      canvas.drawPath(leaves, Paint()..color = colour);
    }
  }

  /// A place that is marked with a line of golden thread.
  @override
  void bay(
    Canvas canvas,
    Rect place,
    double corner,
    double unit,
    Color? colour,
  ) {
    final room = unit * 0.045;
    final patch = rounded(place.inflate(room), corner + room);
    canvas.drawRRect(
      patch,
      Paint()
        ..color = Color.lerp(_border, colour, 0.45)!.withValues(alpha: 0.72),
    );
    canvas.drawRRect(
      patch,
      stroke(max(0.8, unit * 0.018), _thread.withValues(alpha: 0.75)),
    );
  }

  /// The shape of what belongs there, printed on the cloth.
  @override
  void mark(Canvas canvas, Offset at, double token, Resource? kind) {
    final face = Rect.fromCircle(center: at, radius: token * 0.42);
    final shape = kind == null ? wildOutline(face) : shapeOf(kind, face);
    canvas.drawPath(
      shape,
      Paint()..color = wareOf(kind).painted.withValues(alpha: 0.7),
    );
    canvas.drawPath(
      shape,
      stroke(max(0.8, token * 0.026), _thread.withValues(alpha: 0.8)),
    );
  }

  // ---- the tokens

  /// A basket is 0.74 high for a radius of 1, and a bowl 0.64. One that stands on
  /// others goes down a little way between their rims (tool/art/baskets.py).
  @override
  Stature get stature => (rim: 0.37, step: 0.37, top: 0.37);
  @override
  Stature get wildStature => (rim: 0.32, step: 0.28, top: 0.32);

  @override
  List<Offset> seenFrom(Resource? resource) => switch (resource) {
    Resource.white => const [Offset(0.19, -0.53), Offset(-0.125, -0.295)],
    Resource.blue => const [Offset(0.25, -0.5), Offset(-0.05, -0.295)],
    Resource.green => const [Offset(0.19, -0.4), Offset(0.015, -0.27)],
    Resource.red => const [Offset(0.25, -0.37), Offset(-0.01, -0.245)],
    Resource.black => const [Offset(0.16, -0.265), Offset(0.03, -0.23)],
    null => const [Offset(0.23, -0.25), Offset(0.09, -0.23)],
  };

  /// The rim of a bowl that is beaten into eight bows, as it is in the picture.
  @override
  Path wildOutline(Rect face) {
    const steps = 96;
    double far(double way) => 0.86 + 0.14 * pow(sin(4 * way).abs(), 0.7);
    return Path()..addPolygon([
      for (var i = 0; i < steps; i++)
        face.center +
            Offset.fromDirection(
              i * 2 * pi / steps,
              face.width / 2 * far(i * 2 * pi / steps),
            ),
    ], true);
  }

  // ---- what the players use

  /// A border with a line of golden thread and beads of ivory along it.
  @override
  void trimming(Canvas canvas, RRect shape, double wide) {
    canvas.drawRRect(shape.deflate(wide / 2), stroke(wide, finish.boardDeep));
    canvas.drawRRect(shape.deflate(wide * 0.1), stroke(wide * 0.2, _thread));
    canvas.drawRRect(shape.deflate(wide), stroke(wide * 0.2, _thread));
    final middle = shape.deflate(wide * 0.55);
    final whole = wayAround(middle);
    final count = (whole / (wide * 1.7)).round();
    final beads = Path();
    for (var i = 0; i < count; i++) {
      final (at, _) = pointOn(middle, whole * i / count);
      beads.addOval(Rect.fromCircle(center: at, radius: wide * 0.2));
    }
    canvas.drawPath(beads, Paint()..color = finish.stud);
  }
}
