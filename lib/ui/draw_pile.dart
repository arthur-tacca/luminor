import 'dart:math';

import 'package:flutter/widgets.dart';

import 'board_layout.dart';
import 'camera.dart';
import 'looks/look.dart';
import 'pictured.dart';
import 'shade.dart';

/// Which side of something on the table is seen: the one that looks up, towards the market
/// or towards the viewer.
enum Side { up, market, near }

/// Has [draw] draw on one side of a box that stands on what is [under] it, as if that were
/// seen from straight before it. The far end of what looks up is at the top, and of what
/// looks towards the market it is the upper edge that is on the left.
void onSide(
  Canvas canvas,
  Camera camera,
  Side side,
  Rect under, {
  double from = 0,
  required double to,
  required void Function(Size size) draw,
}) {
  final Rect(:left, :top, :right, :bottom, :width, :height) = under;
  final (place, size) = switch (side) {
    Side.up => (Matrix4.translationValues(left, top, to), Size(width, height)),
    Side.market => (
      Matrix4(0, 0, -1, 0, 0, 1, 0, 0, 1, 0, 0, 0, right, top, to, 1),
      Size(to - from, height),
    ),
    Side.near => (
      Matrix4(1, 0, 0, 0, 0, 0, -1, 0, 0, 1, 0, 0, left, bottom, to, 1),
      Size(width, to - from),
    ),
  };
  canvas.save();
  canvas.transform(camera.matrix.multiplied(place).storage);
  draw(size);
  canvas.restore();
}

/// Where on the screen a side of such a box is seen.
Path outlineOf(
  Camera camera,
  Side side,
  Rect under, {
  double from = 0,
  required double to,
}) {
  final Rect(:topLeft, :topRight, :bottomRight, :bottomLeft) = under;
  return Path()..addPolygon([
    for (final (at, high) in switch (side) {
      Side.up => [
        (topLeft, to),
        (topRight, to),
        (bottomRight, to),
        (bottomLeft, to),
      ],
      Side.market => [
        (topRight, to),
        (bottomRight, to),
        (bottomRight, from),
        (topRight, from),
      ],
      Side.near => [
        (bottomLeft, to),
        (bottomRight, to),
        (bottomRight, from),
        (bottomLeft, from),
      ],
    })
      camera.project(at, high),
  ], true);
}

/// The draw pile of a tier, with so many [cards] in it, and whatever it stands in, if that
/// is not a part of the table. The cards stand on a long edge, with their backs towards the
/// market, and how thick the pile is shows how many there are.
///
/// It draws in the room that the whole table has.
class DrawPile extends StatelessWidget {
  const DrawPile({
    super.key,
    required this.layout,
    required this.tier,
    required this.cards,
  });

  final BoardLayout layout;
  final int tier;
  final int cards;

  @override
  Widget build(BuildContext context) => Lasting(
    of: (layout, tier, cards),
    builder: () => Pictured(
      region: _seen,
      child: Drawn(_draw, of: (layout, tier, cards), size: Size.infinite),
    ),
  );

  Camera get _camera => layout.camera;

  /// The pile, if there is anything left of it.
  Block? get _pile => cards == 0 ? null : layout.blocksOf(tier, cards).first;

  Shades get _shades {
    final unit = layout.token;
    Shade box(Rect under, double high) => Shade.box(
      Rect.fromLTRB(
        under.left / unit,
        under.top / unit,
        under.right / unit,
        under.bottom / unit,
      ),
      high / unit,
    );
    final rim = layout.holding.rim * layout.card.width;
    return Shades([
      if (rim > 0)
        (shade: box(layout.holderOf(tier), rim), at: Offset.zero, above: 0),
      if (_pile case (:final under, from: _, :final to))
        (shade: box(under, to), at: Offset.zero, above: 0),
    ], unit: unit);
  }

  /// The part of the screen in which all of that is seen.
  Rect get _seen {
    final shades = _shades;
    final blocks = [
      if (layout.holding.rim > 0)
        (
          under: layout.holderOf(tier),
          to: layout.holding.rim * layout.card.width,
        ),
      if (_pile case (:final under, from: _, :final to)) (under: under, to: to),
    ];
    return [
      if (shades.casters.isNotEmpty)
        MatrixUtils.transformRect(_camera.matrix, shades.reach),
      for (final (:under, :to) in blocks)
        for (final side in Side.values)
          outlineOf(_camera, side, under, to: to).getBounds().inflate(2),
    ].fold(
      Rect.zero,
      (all, one) => all.isEmpty ? one : all.expandToInclude(one),
    );
  }

  void _draw(Look look, Canvas canvas, Size _) {
    final shades = _shades;
    if (shades.casters.isNotEmpty) {
      canvas.save();
      canvas.transform(_camera.matrix.storage);
      shades.paint(canvas);
      canvas.restore();
    }
    look.holder(canvas, layout, tier, before: false);
    if (_pile case final pile?) _drawPile(look, canvas, pile);
    look.holder(canvas, layout, tier, before: true);
  }

  void _drawPile(Look look, Canvas canvas, Block pile) {
    final (:under, :from, :to) = pile;
    final wide = layout.card.width;
    void face(Side side, void Function(Size size) draw) => onSide(
      canvas,
      _camera,
      side,
      under,
      from: from,
      to: to,
      draw: (size) {
        canvas.clipRect(Offset.zero & size);
        draw(size);
      },
    );

    // A fine dark line round it, as it may stand before something as pale.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = max(0.7, wide * 0.0165)
      ..color = look.deckOutline;
    for (final side in Side.values) {
      canvas.drawPath(
        outlineOf(_camera, side, under, from: from, to: to),
        line,
      );
    }

    // The edges of the cards, two of them to a line.
    void edges(Size size, Color light, double strength) {
      canvas.drawRect(Offset.zero & size, Paint()..color = look.cardSide);
      canvas.drawRect(Offset.zero & size, Paint()..color = light);
      final every = max(wide * 0.0094, 0.9);
      final pen = Paint()
        ..strokeWidth = every * 0.36
        ..color = look.deckLine.withValues(alpha: strength);
      for (var x = every; x < size.width - every * 0.3; x += every) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), pen);
      }
    }

    face(Side.near, (size) => edges(size, const Color(0x4D000000), 0.7));
    face(
      Side.market,
      (size) => look.deckFace(canvas, layout.card, tier, size.width / wide),
    );
    face(Side.up, (size) => edges(size, const Color(0x1FFFFFFF), 0.6));
  }
}
