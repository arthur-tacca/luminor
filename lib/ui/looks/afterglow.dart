import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../game/game.dart';
import '../board_layout.dart';
import 'afterglow_lights.dart';
import 'illustrated.dart';

/// A tabletop arcade cabinet overlooking the last monorail of the night.
class Afterglow extends IllustratedLook with AfterglowLights {
  @override
  String get id => 'afterglow';
  @override
  String get name => 'Afterglow';
  @override
  String get font => 'Chakra Petch';
  @override
  String get scene => 'city';
  @override
  String get illustrations => 'workshop';

  @override
  Color get ground => const Color(0xFF111932);
  @override
  Color get ink => const Color(0xFF060D20);
  @override
  Color get paper => const Color(0xFFF1FDFF);
  @override
  Color get score => const Color(0xFFFFE99C);
  @override
  Color get trim => const Color(0xFF88ACCB);
  @override
  Color get lesserWords => const Color(0xFFB1C9E9);
  @override
  Color get accent => const Color(0xFFFF6DCA);
  @override
  Color get cardSide => const Color(0xFFA5B4CF);
  @override
  Color get deckLine => const Color(0xFF586A89);
  @override
  Color get tileSide => const Color(0xFF566785);
  @override
  List<Color> get backs => const [
    Color(0xFF287887),
    Color(0xFFA35E3E),
    Color(0xFF7659AB),
  ];

  @override
  Color pigment(Resource? resource) => switch (resource) {
    Resource.blue => const Color(0xFF1360D8),
    Resource.red => const Color(0xFFD91D38),
    _ => AfterglowLights.colour(resource),
  };

  static const _cyan = Color(0xFF65E4F3);
  static const _peach = Color(0xFFFFBA9A);

  @override
  void table(Canvas canvas, BoardLayout layout, Rect screen) {
    canvas.save();
    canvas.transform(layout.camera.matrix.storage);
    final rect = layout.table;
    final w = layout.card.width;
    final body = tableShape(layout);
    canvas.drawRRect(
      body,
      IllustratedLook.vertical(rect, [trim, ink, deckLine]),
    );
    canvas.drawRRect(body.deflate(w * 0.026), Paint()..color = ink);
    final mat = body.deflate(w * 0.084);
    canvas.drawRRect(
      mat,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF253A54), Color(0xFF17243E), Color(0xFF302544)],
        ).createShader(rect),
    );
    // A silk-screened grid of registration crosses on the faceplate.
    final grid = Path();
    final pitch = w * 0.26;
    for (var x = pitch; x < rect.width - pitch / 2; x += pitch) {
      for (var y = pitch; y < rect.height - pitch / 2; y += pitch) {
        grid
          ..moveTo(x - w * 0.024, y)
          ..relativeLineTo(w * 0.048, 0)
          ..moveTo(x, y - w * 0.024)
          ..relativeLineTo(0, w * 0.048);
      }
    }
    canvas.drawPath(
      grid,
      IllustratedLook.line(const Color(0x3097C9F7), w * 0.008),
    );
    places(canvas, layout, const Color(0x446B9AC8));
    final stripe = IllustratedLook.line(paper, w * 0.024)
      ..shader = const LinearGradient(
        colors: [_cyan, Color(0xFFA586FF), _peach],
      ).createShader(rect);
    canvas.drawRRect(body.deflate(w * 0.055), stripe);
    canvas.restore();
  }

  @override
  void cardFace(Canvas canvas, Size size, GameCard card, double strip) {
    final w = size.width;
    final rect = Offset.zero & size;
    final face = IllustratedLook.cardOutline(size);
    final tint = AfterglowLights.colour(card.bonus);
    final black = card.bonus == Resource.black;
    final shine = black ? const Color(0xFF8999AE) : tint;
    final dark = black ? const Color(0xFF06080F) : Color.lerp(ink, tint, 0.24)!;
    final light = Color.lerp(shine, paper, black ? 0.0 : 0.21)!;
    final join = strip + w * 0.032;
    final art = Rect.fromLTRB(w * 0.14, join, w, size.height);
    canvas.drawRRect(face, Paint()..color = dark);
    final corner = Radius.circular(face.blRadiusX);
    canvas.drawRRect(
      RRect.fromRectAndCorners(art, bottomRight: corner),
      printOf(card, art, dark, light),
    );
    // Vignette under the costs, with no change to the lamp in the top strip.
    canvas.drawRRect(
      face,
      Paint()
        ..shader = LinearGradient(
          colors: [ink, dark.withValues(alpha: 0.12)],
          stops: const [0.14, 0.55],
        ).createShader(rect),
    );
    final header = Rect.fromLTWH(0, 0, w, join);
    canvas.drawRRect(
      RRect.fromRectAndCorners(header, topLeft: corner, topRight: corner),
      Paint()
        ..shader = LinearGradient(
          colors: [ink, dark, Color.lerp(dark, shine, 0.43)!],
          stops: const [0, 0.48, 1],
        ).createShader(header),
    );
    final rail = Path()
      ..moveTo(0, join)
      ..lineTo(w * 0.52, join)
      ..relativeLineTo(w * 0.063, -w * 0.058)
      ..lineTo(w, join - w * 0.058);
    canvas.drawPath(rail, IllustratedLook.line(shine, w * 0.016));
    final rim = w * 0.018;
    canvas.drawRRect(
      face.deflate(rim / 2),
      IllustratedLook.line(Color.lerp(shine, paper, 0.2)!, rim),
    );
  }

  @override
  void cardBack(Canvas canvas, Size size, int tier) {
    final w = size.width;
    final face = IllustratedLook.cardOutline(size);
    final colour = backs[tier - 1];
    final pale = Color.lerp(colour, paper, 0.38)!;
    canvas.drawRRect(
      face,
      IllustratedLook.vertical(face.outerRect, [
        ink,
        Color.lerp(colour, ink, 0.26)!,
        ink,
      ]),
    );
    // A striped sunset behind a chip, which has the dots, and the tracks of its circuit.
    canvas.save();
    canvas.translate(w / 2, size.height / 2);
    canvas.scale(w);
    final chip = Rect.fromCenter(
      center: const Offset(-IllustratedLook.pipsAside, 0),
      width: 0.25,
      height: 0.72,
    );
    final traces = Path();
    for (final end in [-1, 1]) {
      // Those on the left lead to the chip, and the others end before the sun.
      for (var i = -1; i <= 1; i++) {
        traces
          ..moveTo(chip.center.dx + i * 0.075, 0.59 * end)
          ..relativeLineTo(0, -0.3 * end);
      }
      for (var i = 0; i < 5; i++) {
        final x = 0.08 + i * 0.075;
        final y = 0.36 - i * 0.032;
        traces
          ..moveTo(x, 0.59 * end)
          ..lineTo(x, (y + 0.09) * end)
          ..relativeLineTo(-0.06, -0.06 * end);
      }
    }
    canvas.drawPath(traces, IllustratedLook.line(colour, 0.013));
    for (var i = -5; i <= 5; i++) {
      final y = i * 0.054;
      final dx = sqrt(0.31 * 0.31 - y * y);
      canvas.drawLine(
        Offset(-dx, y),
        Offset(dx, y),
        IllustratedLook.line(
          Color.lerp(colour, pale, (5 - i) / 10)!,
          0.038 - i * 0.003,
        ),
      );
    }
    canvas.drawRRect(IllustratedLook.rounded(chip, 0.1), Paint()..color = ink);
    canvas.restore();
    canvas.drawRRect(
      face.deflate(w * 0.025),
      IllustratedLook.line(pale, w * 0.017),
    );
    pips(canvas, size, tier);
  }

  @override
  void counter(Canvas canvas, RRect face, Resource? resource, bool lit) {
    final rect = face.outerRect;
    final tint = pigment(resource);
    final w = rect.shortestSide;
    final edge = resource == Resource.black
        ? trim
        : Color.lerp(tint, paper, 0.63)!;
    canvas.drawRRect(face, Paint()..color = ink);
    canvas.drawRRect(face.deflate(w * 0.045), Paint()..color = edge);
    canvas.drawRRect(
      face.deflate(w * 0.096),
      lit
          ? IllustratedLook.vertical(rect, [
              Color.lerp(tint, paper, 0.24)!,
              tint,
              tint,
              Color.lerp(tint, ink, 0.33)!,
            ])
          : (Paint()..color = tint),
    );
  }

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) {
    final rect = Offset.zero & size;
    final frame = IllustratedLook.rounded(rect, 9);
    canvas.drawRRect(
      frame,
      IllustratedLook.vertical(rect, [
        marked ? const Color(0xFF682F5D) : const Color(0xFF293A57),
        ground,
      ]),
    );
    final rim = marked ? 2.5 : 1.0;
    canvas.drawRRect(
      frame.deflate(rim / 2),
      IllustratedLook.line(marked ? accent : deckLine, rim),
    );
  }

  @override
  void points(
    Canvas canvas,
    Size size, {
    required double corner,
    required bool marked,
  }) {
    final glass = IllustratedLook.rounded(Offset.zero & size, corner);
    canvas.drawRRect(glass, Paint()..color = ink);
    canvas.drawRRect(
      glass.deflate(0.6),
      IllustratedLook.line(marked ? accent : deckLine, 1.2),
    );
  }

  @override
  void button(Canvas canvas, Size size, {required bool strong}) {
    final rect = Offset.zero & size;
    final h = size.height;
    final face = IllustratedLook.rounded(rect, h * 0.18);
    canvas.drawRRect(
      face,
      Paint()..color = strong ? const Color(0xFFAA2872) : ink,
    );
    final top = face.deflate(h * 0.041).shift(Offset(0, -h * 0.039));
    canvas.drawRRect(
      top,
      IllustratedLook.vertical(
        rect,
        strong
            ? [_peach, accent, const Color(0xFFFF69B4)]
            : [const Color(0xFF334A6B), ground],
      ),
    );
    canvas.drawRRect(
      top.deflate(0.75),
      IllustratedLook.line(strong ? paper : trim, 1.5),
    );
  }

  @override
  void sheet(Canvas canvas, Size size, {required double corner}) {
    final rect = Offset.zero & size;
    final shell = IllustratedLook.rounded(rect, corner);
    canvas.drawRRect(
      shell,
      IllustratedLook.vertical(rect, [const Color(0xFF293657), ground, ink]),
    );
    canvas.drawRRect(
      shell.deflate(1),
      IllustratedLook.line(trim, 2)
        ..shader = LinearGradient(colors: [_cyan, accent]).createShader(rect),
    );
    canvas.drawRRect(shell.deflate(5), IllustratedLook.line(deckLine, 1));
  }
}
