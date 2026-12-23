import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../game/game.dart';
import '../shapes.dart';
import 'look.dart';

/// Glass LED packages mounted in chrome sockets. The same lens is printed
/// a little larger, without its socket, on the strip of a card.
mixin AfterglowLights on Look {
  static Color colour(Resource? resource) => switch (resource) {
    Resource.white => const Color(0xFFF7FCFF),
    Resource.blue => const Color(0xFF2385FF),
    Resource.green => const Color(0xFF17E881),
    Resource.red => const Color(0xFFFF3947),
    Resource.black => const Color(0xFF080A11),
    null => const Color(0xFFFFB617),
  };

  static const _chrome = Color(0xFFDEFAFF);
  static const _steel = Color(0xFF7792A8);
  static const _socket = Color(0xFF07101E);
  static const _white = Color(0xFFFFFFFF);
  static const _face = Rect.fromLTRB(-50, -50, 50, 50);
  static const _glass = Rect.fromLTRB(-32, -32, 32, 32);
  static final _lenses = {
    for (final r in Resource.values) r: shapeOf(r, _glass),
  };

  // The six enamel sectors on the rim continue down the side of the chip.
  static Paint _rim(Resource? resource, Rect box, {required bool side}) {
    final tint = colour(resource);
    final enamel = side ? Color.lerp(tint, _socket, 0.46)! : tint;
    final shine = Color.lerp(enamel, _white, side ? 0.22 : 0.68)!;
    return Paint()
      ..shader = SweepGradient(
        endAngle: pi / 3,
        tileMode: TileMode.repeated,
        colors: [_socket, _socket, _steel, shine, enamel, enamel, _socket],
        stops: const [0, 0.18, 0.19, 0.24, 0.38, 0.94, 1],
      ).createShader(box);
  }

  @override
  Paint tokenSide(Resource? resource, Rect face) =>
      _rim(resource, face, side: true);

  @override
  void token(Canvas canvas, Size size, Resource? resource) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / _face.width);

    final metal = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_steel, _chrome, _steel, _socket, _steel, _chrome, _steel],
      ).createShader(_face);
    final halo = resource == Resource.black ? _steel : colour(resource);
    canvas.drawCircle(Offset.zero, 50, metal);
    canvas.drawCircle(Offset.zero, 48, _rim(resource, _face, side: false));
    canvas.drawCircle(Offset.zero, 41, metal);
    canvas.drawCircle(
      Offset.zero,
      39,
      Paint()
        ..shader = RadialGradient(
          colors: [halo, Color.lerp(halo, _socket, 0.15)!, _socket],
          stops: const [0.25, 0.48, 0.79],
        ).createShader(_face),
    );
    if (resource == null) {
      _bulb(canvas);
    } else {
      _lens(canvas, resource);
    }
    canvas.restore();
  }

  @override
  void emblem(Canvas canvas, Size size, Resource resource) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 72);
    final halo = resource == Resource.black ? _steel : colour(resource);
    canvas.drawCircle(
      Offset.zero,
      43,
      Paint()
        ..shader = RadialGradient(
          colors: [halo, halo.withValues(alpha: 0)],
          stops: const [0.35, 0.86],
        ).createShader(_face),
    );
    _lens(canvas, resource);
    canvas.restore();
  }

  static Paint _line(double width, Color colour) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = colour;

  static void _lens(Canvas canvas, Resource resource) {
    final shape = _lenses[resource]!;
    final tint = colour(resource);
    final black = resource == Resource.black;
    final edge = black ? _chrome : Color.lerp(tint, _white, 0.65)!;
    final reflection = black ? const Color(0xFF394355) : edge;
    final depth = Color.lerp(tint, _socket, 0.32)!;
    // A hard change in the reflection across the middle of the curved glass.
    canvas.drawPath(shape, _line(8, _socket.withValues(alpha: 0.72)));
    canvas.drawPath(shape, _line(4, edge));
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.2, -0.9),
          end: const Alignment(0.2, 0.8),
          colors: [reflection, tint, depth, tint, reflection],
          stops: const [0.08, 0.42, 0.43, 0.79, 1],
        ).createShader(_glass),
    );

    // Each emitter has a different construction under the glass.
    switch (resource) {
      case Resource.white:
        canvas.scale(0.62);
        canvas.drawPath(shape, _line(5, const Color(0xFF9FBACF)));
        canvas.drawPath(shape, Paint()..color = _white);
      case Resource.blue:
        canvas.rotate(tiltOf(resource) * pi / 180);
        canvas.drawOval(const Rect.fromLTRB(-20, -11, 20, 11), _line(3, edge));
        canvas.drawOval(
          const Rect.fromLTRB(-14, -10, -2, -4),
          Paint()..color = _white,
        );
      case Resource.green:
        canvas.rotate(tiltOf(resource) * pi / 180);
        final bar = _line(6, edge);
        for (final x in const [-14.0, 0.0, 14.0]) {
          canvas.drawLine(Offset(x, -10), Offset(x, 10), bar);
        }
      case Resource.red:
        canvas.drawCircle(Offset.zero, 15, _line(3, edge));
        canvas.drawCircle(Offset.zero, 6, Paint()..color = edge);
      case Resource.black:
        canvas.rotate(tiltOf(resource) * pi / 180);
        const glint = Color(0xFF56637B);
        canvas.drawLine(
          const Offset(-18, 6),
          const Offset(-8, -9),
          _line(4, glint),
        );
        canvas.drawLine(
          const Offset(-9, 6),
          const Offset(1, -9),
          _line(2, glint),
        );
    }
  }

  /// An old filament bulb with a screw cap, set into the same socket.
  static void _bulb(Canvas canvas) {
    canvas.rotate(tiltOf(null) * pi / 180);
    const light = Color(0xFFFFF9C3);
    final globe = Path()
      ..moveTo(-10, 17)
      ..cubicTo(-10, 7, -23, 6, -23, -11)
      ..cubicTo(-23, -41, 23, -41, 23, -11)
      ..cubicTo(23, 6, 10, 7, 10, 17)
      ..close();
    canvas.drawPath(
      globe,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFE96D), Color(0xFFFFAE00), Color(0xFFE96705)],
          radius: 0.42,
        ).createShader(_glass.shift(const Offset(0, -8))),
    );
    canvas.drawPath(globe, _line(2.5, light));
    canvas.drawArc(
      const Rect.fromLTRB(-16, -26, 16, 6),
      pi * 1.05,
      pi * 0.32,
      false,
      _line(4, light),
    );
    final filament = Path()
      ..moveTo(-4, 16)
      ..lineTo(-10, -7)
      ..lineTo(0, 0)
      ..lineTo(10, -7)
      ..lineTo(4, 16);
    canvas.drawPath(filament, _line(5, const Color(0xFFEE8305)));
    canvas.drawPath(filament, _line(2.5, _white));
    canvas.drawCircle(const Offset(0, 29), 6, Paint()..color = _steel);
    final screw = _line(4, _chrome);
    for (final y in const [22.0, 29.0]) {
      canvas.drawLine(Offset(-9, y), Offset(9, y - 2), screw);
    }
  }
}
