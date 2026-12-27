import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../game/game.dart';
import '../board_layout.dart';
import 'bramble_tokens.dart';
import 'illustrated.dart';

/// A woodland print shop. Each tier of woodcuts uses the same six blocks
/// for all five editions, printed on different papers with different inks.
class Bramble extends IllustratedLook with BrambleTokens {
  @override
  String get id => 'bramble';
  @override
  String get name => 'Bramble';
  @override
  String get font => 'Bree Serif';
  @override
  double get figureHeight => 0.83;
  @override
  String get scene => 'forest';
  @override
  String get illustrations => 'prints';
  @override
  List<String> get extraPictures => const ['linen', 'moth'];

  @override
  Color get ground => const Color(0xFF10302D);
  @override
  Color get ink => const Color(0xFF211813);
  @override
  Color get paper => const Color(0xFFFFF3D9);
  @override
  Color get trim => const Color(0xFFD8B475);
  @override
  Color get accent => const Color(0xFFFFC45C);
  @override
  Color get score => const Color(0xFFFFE29A);
  @override
  Color get lesserWords => const Color(0xFFCECAA9);
  @override
  Color get cardSide => const Color(0xFFDDC6A1);
  @override
  Color get deckLine => const Color(0xFFA78459);
  @override
  Color get tileSide => const Color(0xFFA06537);
  @override
  List<Color> get backs => const [
    Color(0xFF5B4422),
    Color(0xFF5F3149),
    Color(0xFF343354),
  ];

  @override
  Color pigment(Resource? resource) => BrambleTokens.colour(resource);

  static const _walnut = Color(0xFF62331F);
  static const _pine = Color(0xFF214E41);
  static const _bark = Color(0xFF855930);

  @override
  void table(Canvas canvas, BoardLayout layout, Rect screen) {
    canvas.save();
    canvas.transform(layout.camera.matrix.storage);
    final rect = layout.table;
    final w = layout.card.width;
    final board = IllustratedLook.rounded(rect, w * 0.24);
    canvas.drawRRect(
      board,
      IllustratedLook.vertical(rect, [_bark, _walnut, ink]),
    );
    canvas.drawRRect(
      board.deflate(w * 0.025),
      IllustratedLook.line(trim, w * 0.024),
    );
    final felt = board.deflate(w * 0.063);
    canvas.drawRRect(
      felt,
      pictures.repeated('linen', Offset.zero, w * 4.8) ??
          (Paint()..color = _pine),
    );
    canvas.drawRRect(
      felt,
      Paint()
        ..shader = RadialGradient(
          radius: 0.93,
          colors: [const Color(0x113C8C64), ground.withValues(alpha: 0.78)],
        ).createShader(rect),
    );
    final seam = Path();
    for (final edge
        in (Path()..addRRect(board.deflate(w * 0.086))).computeMetrics()) {
      final pitch = edge.length / max(1, (edge.length / (w * 0.11)).round());
      for (var at = 0.0; at < edge.length; at += pitch) {
        seam.addPath(edge.extractPath(at, at + pitch * 0.6), Offset.zero);
      }
    }
    canvas.drawPath(seam, IllustratedLook.line(trim, w * 0.012));
    places(canvas, layout, const Color(0x5ADCC694));
    canvas.restore();
  }

  @override
  void cardFace(Canvas canvas, Size size, GameCard card, double strip) {
    final w = size.width;
    final face = IllustratedLook.cardOutline(size);
    final (colour, stock) = switch (card.bonus) {
      Resource.white => (const Color(0xFF746450), const Color(0xFFFFF9DF)),
      Resource.blue => (const Color(0xFF24517C), const Color(0xFFB9D7DB)),
      Resource.green => (const Color(0xFF245737), const Color(0xFFC6D8A1)),
      Resource.red => (const Color(0xFF982E21), const Color(0xFFFFC49D)),
      Resource.black => (const Color(0xFF201F22), const Color(0xFF9C9389)),
    };
    canvas.drawRRect(face, Paint()..color = stock);
    final edge = Radius.circular(face.tlRadiusX);
    final header = Rect.fromLTWH(0, 0, w, strip + w * 0.025);
    canvas.drawRRect(
      RRect.fromRectAndCorners(header, topLeft: edge, topRight: edge),
      IllustratedLook.vertical(header, [
        colour,
        Color.lerp(colour, ink, 0.23)!,
      ]),
    );
    canvas.drawLine(
      header.bottomLeft,
      header.bottomRight,
      IllustratedLook.line(trim, w * 0.021),
    );
    // The woodcut is set to the right, clear of the column of prices.
    final art = Rect.fromCenter(
      center: Offset(w * 0.647, (header.bottom + size.height) / 2),
      width: w * 0.63,
      height: w * 0.78,
    );
    canvas.drawRect(art, printOf(card, art, colour, stock));
    canvas.drawRRect(
      face.deflate(w * 0.012),
      IllustratedLook.line(paper, w * 0.024),
    );
    canvas.drawRRect(
      face.deflate(w * 0.037),
      IllustratedLook.line(colour, w * 0.014),
    );
  }

  @override
  void cardBack(Canvas canvas, Size size, int tier) {
    final face = IllustratedLook.cardOutline(size);
    final w = size.width;
    final colour = backs[tier - 1];
    final art = pictures.on('moth', face.outerRect);
    if (art != null) {
      art.colorFilter = IllustratedLook.duotone(
        colour,
        Color.lerp(colour, trim, 0.73)!,
      );
    }
    canvas.drawRRect(face, Paint()..color = colour);
    if (art != null) canvas.drawRRect(face.deflate(w * 0.045), art);
    canvas.drawRRect(
      face.deflate(w * 0.014),
      IllustratedLook.line(trim, w * 0.028),
    );
    pips(canvas, size, tier);
  }

  @override
  void counter(Canvas canvas, RRect face, Resource? resource, bool lit) {
    final w = face.outerRect.shortestSide;
    final dark = resource == Resource.black;
    canvas.drawRRect(face, Paint()..color = ink);
    canvas.drawRRect(
      face.deflate(w * 0.045),
      Paint()..color = dark ? paper : trim,
    );
    canvas.drawRRect(
      face.deflate(w * (dark ? 0.1 : 0.075)),
      Paint()..color = pigment(resource),
    );
  }

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) {
    final box = Offset.zero & size;
    final panel = IllustratedLook.rounded(box, 11);
    canvas.drawRRect(
      panel,
      IllustratedLook.vertical(
        box,
        marked ? [_bark, _walnut] : [_pine, ground],
      ),
    );
    final rim = marked ? 2.6 : 1.0;
    canvas.drawRRect(
      panel.deflate(rim / 2),
      IllustratedLook.line(marked ? accent : const Color(0xFF8D9268), rim),
    );
  }

  @override
  void points(
    Canvas canvas,
    Size size, {
    required double corner,
    required bool marked,
  }) {
    final badge = IllustratedLook.rounded(Offset.zero & size, corner);
    canvas.drawRRect(badge, Paint()..color = ink);
    canvas.drawRRect(
      badge.deflate(0.7),
      IllustratedLook.line(marked ? accent : trim, 1.4),
    );
  }

  @override
  void button(Canvas canvas, Size size, {required bool strong}) {
    final rect = Offset.zero & size;
    final h = size.height;
    final edge = IllustratedLook.rounded(rect, h * 0.43);
    canvas.drawRRect(edge, Paint()..color = strong ? _walnut : ink);
    final face = edge.deflate(h * 0.042).shift(Offset(0, -h * 0.034));
    canvas.drawRRect(
      face,
      IllustratedLook.vertical(
        rect,
        strong ? [score, accent, const Color(0xFFDB8537)] : [_pine, ground],
      ),
    );
    canvas.drawRRect(
      face.deflate(0.8),
      IllustratedLook.line(strong ? paper : trim, 1.6),
    );
    if (size.width >= 2.5 * h) {
      for (final x in [h * 0.32, size.width - h * 0.32]) {
        canvas.drawCircle(
          Offset(x, h * 0.46),
          h * 0.048,
          Paint()..color = strong ? _bark : trim,
        );
      }
    }
  }

  @override
  void sheet(Canvas canvas, Size size, {required double corner}) {
    final rect = Offset.zero & size;
    final box = IllustratedLook.rounded(rect, corner);
    canvas.drawRRect(box, Paint()..color = _walnut);
    canvas.drawRRect(box.deflate(2), IllustratedLook.line(trim, 2));
    canvas.drawRRect(
      box.deflate(5),
      pictures.repeated('linen', Offset.zero, 300) ?? (Paint()..color = _pine),
    );
    canvas.drawRRect(
      box.deflate(5),
      Paint()..color = ground.withValues(alpha: 0.69),
    );
    canvas.drawRRect(box.deflate(7), IllustratedLook.line(trim, 0.8));
  }
}
