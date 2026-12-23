import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'controls.dart';
import 'palette.dart';
import 'pieces.dart';
import 'shapes.dart';

// The pieces as solid things on the table. Each is drawn as its top, the
// way it looks from straight above, with its thickness going down from
// there. The camera turns that into what is seen: the sides that show, and
// how much of them. What is printed on the tops comes from pieces.dart.

/// Draws the sides of a solid that is [thickness] thick, under a top that
/// [drawOutline] draws the outline of. The outline is drawn again and again
/// lower down, close enough together to look like one surface. Every other
/// layer takes [lineColour], if there is one: the edges of cards in a pile.
void _paintSides(
  Canvas canvas, {
  required double thickness,
  required Color colour,
  Color? lineColour,
  required void Function(Paint paint) drawOutline,
}) {
  final layers = max(1, (thickness / 1.6).ceil());
  for (var layer = layers; layer >= 1; layer--) {
    canvas.save();
    canvas.transform(
      Matrix4.translationValues(0, 0, -thickness * layer / layers).storage,
    );
    drawOutline(
      Paint()..color = lineColour != null && layer.isOdd ? lineColour : colour,
    );
    canvas.restore();
  }
}

/// A flat-topped block with rounded corners, [thickness] thick, with its
/// [child] on top.
class Slab extends StatelessWidget {
  const Slab({
    super.key,
    required this.thickness,
    required this.roundness,
    required this.sideColour,
    this.layered = false,
    required this.child,
  });

  final double thickness;

  /// The radius of the corners, as a share of the shorter side.
  final double roundness;

  final Color sideColour;

  /// Whether the block is a pile of cards, whose sides show their edges.
  final bool layered;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _SlabPainter(this), child: child);
  }
}

class _SlabPainter extends CustomPainter {
  _SlabPainter(this.slab);

  final Slab slab;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.shortestSide * slab.roundness),
    );
    _paintSides(
      canvas,
      thickness: slab.thickness,
      colour: slab.sideColour,
      lineColour: slab.layered ? deckLineColour : null,
      drawOutline: (paint) => canvas.drawRRect(outline, paint),
    );
  }

  @override
  bool shouldRepaint(_SlabPainter old) =>
      old.slab.thickness != slab.thickness ||
      old.slab.roundness != slab.roundness ||
      old.slab.sideColour != slab.sideColour ||
      old.slab.layered != slab.layered;
}

/// A card. With no [card] it lies face down.
class CardPiece extends StatelessWidget {
  const CardPiece({
    super.key,
    this.card,
    required this.tier,
    required this.thickness,
  });

  /// How round the corners of a card are.
  static const double roundness = 0.08;

  final GameCard? card;
  final int tier;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    final card = this.card;
    return Slab(
      thickness: thickness,
      roundness: roundness,
      sideColour: cardSideColour,
      child: card == null ? CardBack(tier: tier) : CardFace(card),
    );
  }
}

/// A deck: cards lying face down on one another. Its sides show how many
/// there are.
class DeckPile extends StatelessWidget {
  const DeckPile({super.key, required this.tier, required this.thickness});

  final int tier;

  /// How high the pile stands.
  final double thickness;

  @override
  Widget build(BuildContext context) {
    return Slab(
      thickness: thickness,
      roundness: CardPiece.roundness,
      sideColour: cardSideColour,
      layered: true,
      child: CardBack(tier: tier),
    );
  }
}

/// A patron tile: thicker than a card.
class TilePiece extends StatelessWidget {
  const TilePiece({super.key, required this.patron, required this.thickness});

  /// How round the corners of a tile are.
  static const double roundness = 0.12;

  final Patron patron;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    return Slab(
      thickness: thickness,
      roundness: roundness,
      sideColour: tileSideColour,
      child: PatronTile(patron),
    );
  }
}

/// A token: a round chip, [thickness] thick. Its side and the border of its
/// face have its colour, and within that is its shape.
class TokenPiece extends StatelessWidget {
  const TokenPiece({super.key, required this.kind, required this.thickness});

  final int kind;
  final double thickness;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _TokenPainter(
      kind == wildKind ? null : Resource.values[kind],
      thickness,
    ),
  );
}

class _TokenPainter extends CustomPainter {
  _TokenPainter(this.resource, this.thickness);

  /// Null for a wild token.
  final Resource? resource;
  final double thickness;

  /// How wide the border is, and how much room the shape has, as shares of
  /// the width of the token.
  static const double _border = 0.087;
  static const double _shape = 0.64;

  @override
  void paint(Canvas canvas, Size size) {
    final resource = this.resource;
    final colour = resource == null ? wildColour : colourOf(resource);
    final face = Offset.zero & size;
    _paintSides(
      canvas,
      thickness: thickness,
      colour: tokenSideOf(colour),
      drawOutline: (paint) => canvas.drawOval(face, paint),
    );
    canvas.drawOval(face, Paint()..color = colour);
    final middle = face.deflate(size.width * _border);
    canvas.drawOval(middle, Paint()..color = tokenFaceColour);
    canvas.drawOval(
      middle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(0.75, size.width * 0.025)
        ..color = shapeLineColour,
    );
    paintShape(
      canvas,
      resource,
      Rect.fromCenter(
        center: face.center,
        width: size.width * _shape,
        height: size.height * _shape,
      ),
      line: shapeLineColour,
    );
  }

  @override
  bool shouldRepaint(_TokenPainter old) =>
      old.resource != resource || old.thickness != thickness;
}

/// The shadow a piece throws on what is under it: its outline, darkened and
/// blurred.
class CastShadow extends StatelessWidget {
  const CastShadow({
    super.key,
    required this.round,
    this.roundness = 0,
    required this.blur,
    required this.darkness,
  });

  /// Whether the piece is round, like a token, rather than a rounded
  /// rectangle.
  final bool round;
  final double roundness;

  /// How soft the edge is: the further the piece is from what its shadow
  /// falls on, the softer.
  final double blur;

  /// From 0, no shadow at all, to 1, black.
  final double darkness;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _ShadowPainter(this));
  }
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter(this.shadow);

  final CastShadow shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF000000)
          .withValues(alpha: shadow.darkness.clamp(0.0, 1.0))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadow.blur);
    final box = Offset.zero & size;
    if (shadow.round) {
      canvas.drawOval(box, paint);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          box,
          Radius.circular(size.shortestSide * shadow.roundness),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ShadowPainter old) =>
      old.shadow.round != shadow.round ||
      old.shadow.roundness != shadow.roundness ||
      old.shadow.blur != shadow.blur ||
      old.shadow.darkness != shadow.darkness;
}

/// A small round label with a number: how many tokens a pile holds.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide;
        return Container(
          alignment: Alignment.center,
          padding: EdgeInsets.all(size * 0.14),
          decoration: const BoxDecoration(
            color: backgroundColour,
            shape: BoxShape.circle,
          ),
          child: FitText(
            '$count',
            size: size * 0.66,
            colour: figureColour,
            bold: true,
          ),
        );
      },
    );
  }
}
