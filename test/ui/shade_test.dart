import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/shade.dart';

/// How many points of the picture there are to each unit, and how large that is.
const double unit = 100;
const Size room = Size(400, 400);

/// Something square, twice as high as it is wide, and where its foot is.
const Rect square = Rect.fromLTRB(-0.5, -0.5, 0.5, 0.5);
const Offset at = Offset(250, 120);
final Shade tall = Shade.box(square, 2);

/// How dark it is at every point, from 0 to 1, with those shadows and nothing else.
Future<double Function(Offset)> darknessOf(Shades shades) async {
  final recorder = ui.PictureRecorder();
  shades.paint(Canvas(recorder));
  final width = room.width.toInt();
  final picture = await recorder.endRecording().toImage(
    width,
    room.height.toInt(),
  );
  final bytes = (await picture.toByteData())!;
  return (point) =>
      bytes.getUint8((point.dy.floor() * width + point.dx.floor()) * 4 + 3) /
      255;
}

/// Every point of that picture, a few apart.
final Iterable<Offset> points = [
  for (var y = 0.5; y < room.height; y += 3)
    for (var x = 0.5; x < room.width; x += 3) Offset(x, y),
];

void main() {
  test(
    'a shadow falls away from the light, which comes from the top right',
    () async {
      final dark = await darknessOf(
        Shades([(shade: tall, at: at, above: 0)], unit: unit),
      );
      // The middle of the top of the thing is there on the ground.
      final top = at + lightSlant * (2 * unit);
      expect(top.dx, lessThan(at.dx));
      expect(top.dy, greaterThan(at.dy));
      expect(dark(top), greaterThan(Shade.darkness * 0.8));
      // Across from there it is not dark at all.
      expect(dark(at - lightSlant * (2 * unit)), 0);
    },
  );

  test(
    'it is sharp at the foot of the thing and the softer the higher the part '
    'is that throws it',
    () async {
      final dark = await darknessOf(
        Shades([(shade: tall, at: at, above: 0)], unit: unit, feet: false),
      );
      // How wide its edge is beside a corner of the thing that is so high, straight across.
      double edgeAt(double high) {
        final corner = at + (square.bottomRight + lightSlant * high) * unit;
        final across =
            Offset(lightSlant.dy, -lightSlant.dx) / lightSlant.distance;
        final (from, to) = (Shade.darkness * 0.9, Shade.darkness * 0.1);
        var (begins, ends) = (-0.4 * unit, -0.4 * unit);
        for (var out = -0.4 * unit; out < 0.4 * unit; out += 0.5) {
          final now = dark(corner + across * out);
          if (now >= from) begins = out;
          if (now >= to) ends = out;
        }
        return ends - begins;
      }

      final low = edgeAt(0.2);
      final middle = edgeAt(1);
      final high = edgeAt(1.8);
      expect(low, lessThan(0.05 * unit));
      expect(middle, greaterThan(low * 2));
      expect(high, greaterThan(middle * 1.4));
    },
  );

  test('where the shadows of two things fall it is no darker, but for right '
      'round their feet', () async {
    final both = [
      for (final beside in [0.0, 60.0])
        (shade: tall, at: at + Offset(beside, 20), above: 0.0),
    ];
    final without = await darknessOf(Shades(both, unit: unit, feet: false));
    expect(
      points.every((point) => without(point) <= Shade.darkness + 0.01),
      isTrue,
    );
    final with_ = await darknessOf(Shades(both, unit: unit));
    final foot = square.shift(both.last.at / unit);
    for (final point in points) {
      final far =
          !foot.inflate(0.3).contains(point / unit) &&
          !square
              .shift(both.first.at / unit)
              .inflate(0.3)
              .contains(point / unit);
      if (far) expect(with_(point), closeTo(without(point), 0.01));
    }
    final beside = both.last.at + const Offset(0.56 * unit, 0);
    expect(with_(beside), greaterThan(without(beside) + 0.05));
  });

  test(
    'in the air the shadow is away from the thing and soft all over, and there '
    'is nothing round a foot',
    () async {
      final flat = Shade.round(0.1);
      final dark = await darknessOf(
        Shades([(shade: flat, at: at, above: 2)], unit: unit),
      );
      expect(dark(at + const Offset(0.6 * unit, 0)), 0);
      final below = at + lightSlant * (2.05 * unit);
      expect(dark(below), greaterThan(Shade.darkness * 0.8));
      // Half way out it is already lighter.
      final edge = dark(below + const Offset(0.45 * unit, 0));
      expect(edge, inExclusiveRange(0.05, Shade.darkness * 0.8));
    },
  );

  test('nothing is dark beyond what it says that it darkens', () async {
    for (final above in [0.0, 0.4, 2.0]) {
      for (final shade in [tall, Shade.round(0.1), Shade.round(1)]) {
        final shades = Shades([
          (shade: shade, at: at, above: above),
        ], unit: unit);
        final dark = await darknessOf(shades);
        final reach = shades.reach;
        for (final point in points) {
          if (!reach.contains(point)) {
            expect(dark(point), 0, reason: '$point with $above');
          }
        }
      }
    }
  });
}
