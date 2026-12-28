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

/// Where on the screen a side of a box is seen that stands on what is [under] it and is so
/// [high].
Path outlineOf(Camera camera, Side side, Rect under, double high) {
  final Rect(:topLeft, :topRight, :bottomRight, :bottomLeft) = under;
  return Path()..addPolygon([
    for (final (at, up) in switch (side) {
      Side.up => [
        (topLeft, high),
        (topRight, high),
        (bottomRight, high),
        (bottomLeft, high),
      ],
      Side.market => [
        (topRight, high),
        (bottomRight, high),
        (bottomRight, 0.0),
        (topRight, 0.0),
      ],
      Side.near => [
        (bottomLeft, high),
        (bottomRight, high),
        (bottomRight, 0.0),
        (bottomLeft, 0.0),
      ],
    })
      camera.project(at, up),
  ], true);
}

/// The draw pile of a tier, with so many [cards] in it. They stand on a long edge in a slot
/// in the table, with their backs towards the market, and how thick the pile is shows how
/// many there are.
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
  Widget build(BuildContext context) => cards == 0
      ? const SizedBox.expand()
      : Lasting(
          of: (layout, tier, cards),
          builder: () => Pictured(
            region: _seen,
            child: Drawn(_draw, of: (layout, tier, cards), size: Size.infinite),
          ),
        );

  Camera get _camera => layout.camera;

  Rect get _under => layout.pileOf(tier, cards);

  Shades get _shades {
    final unit = layout.token;
    final Rect(:left, :top, :right, :bottom) = _under;
    final box = Shade.box(
      Rect.fromLTRB(left / unit, top / unit, right / unit, bottom / unit),
      layout.deckHigh / unit,
    );
    return Shades([(shade: box, at: Offset.zero, above: 0)], unit: unit);
  }

  /// The part of the screen in which all of that is seen.
  Rect get _seen =>
      [
        for (final side in Side.values)
          outlineOf(
            _camera,
            side,
            _under,
            layout.deckHigh,
          ).getBounds().inflate(2),
      ].fold(
        MatrixUtils.transformRect(_camera.matrix, _shades.reach),
        (all, one) => all.expandToInclude(one),
      );

  void _draw(Look look, Canvas canvas, Size _) {
    canvas.save();
    canvas.transform(_camera.matrix.storage);
    if (!look.grounded) canvas.clipRRect(look.tableShape(layout));
    _shades.paint(canvas);
    canvas.restore();

    // A fine dark line round it, as it may stand before something as pale.
    final wide = layout.card.width;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = max(0.7, wide * 0.0165)
      ..color = look.deckOutline;
    for (final side in Side.values) {
      canvas.drawPath(outlineOf(_camera, side, _under, layout.deckHigh), line);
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

    _onSide(canvas, Side.near, (size) {
      edges(size, const Color(0x4D000000), 0.7);
    });
    _onSide(canvas, Side.market, (_) {
      look.deckFace(canvas, layout.card, tier, BoardLayout.deckOut);
    });
    _onSide(canvas, Side.up, (size) {
      edges(size, const Color(0x1FFFFFFF), 0.6);
    });
  }

  /// Has [draw] draw on one side of the pile, as if that were seen from straight before it.
  /// The far end of what looks up is at the top, and of what looks towards the market it is
  /// the upper edge that is on the left.
  void _onSide(Canvas canvas, Side side, void Function(Size size) draw) {
    final high = layout.deckHigh;
    final Rect(:left, :top, :right, :bottom, :width, :height) = _under;
    final (place, size) = switch (side) {
      Side.up => (
        Matrix4.translationValues(left, top, high),
        Size(width, height),
      ),
      Side.market => (
        Matrix4(0, 0, -1, 0, 0, 1, 0, 0, 1, 0, 0, 0, right, top, high, 1),
        Size(high, height),
      ),
      Side.near => (
        Matrix4(1, 0, 0, 0, 0, 0, -1, 0, 0, 1, 0, 0, left, bottom, high, 1),
        Size(width, high),
      ),
    };
    canvas.save();
    canvas.transform(_camera.matrix.multiplied(place).storage);
    canvas.clipRect(Offset.zero & size);
    draw(size);
    canvas.restore();
  }
}
