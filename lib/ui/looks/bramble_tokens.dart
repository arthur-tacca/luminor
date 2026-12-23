import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../game/game.dart';
import '../shapes.dart';
import 'look.dart';

/// Turned beech counters with a ring of coloured ink and a woodblock stamp.
/// Both the counter and the carving are drawn about (0, 0), with radius 50.
mixin BrambleTokens on Look {
  static const _paper = Color(0xFFFFF2CC);
  static const _walnut = Color(0xFF482515);
  static const _face = Rect.fromLTRB(-50, -50, 50, 50);

  static Color colour(Resource? resource) => switch (resource) {
    Resource.white => const Color(0xFFFFFCED),
    Resource.blue => const Color(0xFF226CB1),
    Resource.green => const Color(0xFF28804A),
    Resource.red => const Color(0xFFC33729),
    Resource.black => const Color(0xFF211D20),
    null => const Color(0xFFF5B128),
  };

  static Paint _line(Color colour, double width) => Paint()
    ..color = colour
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width;

  @override
  Paint tokenSide(Resource? resource, Rect face) =>
      Paint()
        ..shader = const LinearGradient(
          colors: [
            _walnut,
            Color(0xFFBE7C3D),
            Color(0xFFE3A861),
            Color(0xFF915027),
            _walnut,
          ],
          stops: [0, 0.16, 0.32, 0.78, 1],
        ).createShader(face);

  @override
  void token(Canvas canvas, Size size, Resource? resource) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 100);

    // A rounded shoulder catches the light above the painted ring.
    canvas.drawCircle(
      Offset.zero,
      50,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_paper, Color(0xFFDF9950), _walnut],
        ).createShader(_face),
    );
    canvas.drawCircle(Offset.zero, 45.5, Paint()..color = _walnut);
    canvas.drawCircle(Offset.zero, 44, Paint()..color = colour(resource));
    canvas.drawCircle(Offset.zero, 37, Paint()..color = _walnut);
    canvas.drawCircle(
      Offset.zero,
      35.5,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC68547), Color(0xFFFFE3AA), Color(0xFFE8B772)],
        ).createShader(_face),
    );
    final grain = Path()
      ..moveTo(-31, -14)
      ..cubicTo(-10, -13, -5, -32, 18, -28)
      ..moveTo(-28, -17)
      ..quadraticBezierTo(-13, -19, -5, -28)
      ..moveTo(-28, 18)
      ..cubicTo(5, 17, 8, -1, 34, 2)
      ..moveTo(-14, 30)
      ..cubicTo(3, 27, 21, 9, 32, 12)
      ..moveTo(-8, 33)
      ..quadraticBezierTo(10, 26, 15, 21);
    canvas.drawPath(grain, _line(const Color(0x3F995420), 1.6));

    // The shape on a counter is printed from the same block as on a card.
    canvas.scale(0.64);
    if (resource == null) {
      canvas.rotate(tiltOf(null) * pi / 180);
      _acorn(canvas);
    } else {
      _stamp(canvas, resource);
    }
    canvas.restore();
  }

  @override
  void emblem(Canvas canvas, Size size, Resource resource) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 108);
    _stamp(canvas, resource);
    canvas.restore();
  }

  static void _stamp(Canvas canvas, Resource resource) {
    final block = shapeOf(resource, _face);
    final ink = colour(resource);
    final light = resource == Resource.white;
    canvas.drawPath(block, _line(light ? _walnut : _paper, 8));
    canvas.drawPath(block, Paint()..color = ink);
    canvas.rotate(tiltOf(resource) * pi / 180);
    canvas.drawPath(
      _cuts[resource]!,
      Paint()..color = light ? _walnut : _paper,
    );
  }

  // These cuts must still read as silhouettes at the size of a card emblem.
  static final _cuts = <Resource, Path>{
    Resource.white: Path()
      ..addPolygon(const [
        Offset(0, -27),
        Offset(13, -5),
        Offset(7, -5),
        Offset(19, 11),
        Offset(4, 11),
        Offset(4, 19),
        Offset(-4, 19),
        Offset(-4, 11),
        Offset(-19, 11),
        Offset(-7, -5),
        Offset(-13, -5),
      ], true),
    Resource.blue: Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(0, -24)
      ..cubicTo(4, -16, 17, -5, 17, 5)
      ..cubicTo(17, 27, -17, 27, -17, 5)
      ..cubicTo(-17, -5, -4, -16, 0, -24)
      ..moveTo(-10, -1)
      ..quadraticBezierTo(-9, 8, 0, 13)
      ..quadraticBezierTo(-15, 13, -10, -1),
    Resource.green: Path()
      ..moveTo(-3, 16)
      ..quadraticBezierTo(-7, -11, 22, -21)
      ..quadraticBezierTo(26, 13, -3, 16)
      ..moveTo(-8, 17)
      ..quadraticBezierTo(-26, 14, -28, -6)
      ..quadraticBezierTo(-9, -5, -8, 17),
    Resource.red: Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(-25, 1)
      ..cubicTo(-20, -30, 20, -30, 25, 1)
      ..quadraticBezierTo(0, 5, -25, 1)
      ..moveTo(-6, 7)
      ..lineTo(6, 7)
      ..quadraticBezierTo(17, 24, 0, 24)
      ..quadraticBezierTo(-17, 24, -6, 7)
      ..addOval(Rect.fromCircle(center: const Offset(-8, -9), radius: 4.5))
      ..addOval(Rect.fromCircle(center: const Offset(7, -6), radius: 3.5)),
    Resource.black: Path()
      ..moveTo(-2, -19)
      ..cubicTo(-32, -19, -28, 21, -4, 19)
      ..quadraticBezierTo(7, 18, 10, 9)
      ..cubicTo(-9, 15, -16, -8, -2, -19)
      ..addPolygon(const [
        Offset(15, -20),
        Offset(18, -11),
        Offset(27, -8),
        Offset(18, -5),
        Offset(15, 4),
        Offset(12, -5),
        Offset(3, -8),
        Offset(12, -11),
      ], true),
  };

  static void _acorn(Canvas canvas) {
    final nut = Path()
      ..moveTo(-31, -12)
      ..cubicTo(-31, 34, -14, 30, 0, 45)
      ..cubicTo(14, 30, 31, 34, 31, -12)
      ..close();
    canvas.drawPath(nut, _line(_walnut, 8));
    canvas.drawPath(
      nut,
      Paint()
        ..shader = LinearGradient(
          colors: [_paper, colour(null), const Color(0xFFD36711)],
          stops: const [0.13, 0.45, 0.79],
        ).createShader(_face),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-17, 5)
        ..quadraticBezierTo(-16, 15, -10, 18),
      _line(_paper, 5),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-2, -26)
        ..quadraticBezierTo(-3, -39, 8, -44),
      _line(_walnut, 10),
    );
    final cap = Path()
      ..moveTo(-38, -7)
      ..cubicTo(-37, -46, 37, -46, 38, -7)
      ..quadraticBezierTo(0, 0, -38, -7);
    canvas.drawPath(cap, Paint()..color = _walnut);
    final scales = Path();
    for (final x in const [-19.0, 0.0, 19.0]) {
      scales.moveTo(x - 6, -19);
      scales.quadraticBezierTo(x, -10, x + 6, -19);
    }
    canvas.drawPath(scales, _line(colour(null), 4));
  }
}
