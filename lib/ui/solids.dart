import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'controls.dart';
import 'looks/look.dart';
import 'pictured.dart';
import 'pieces.dart';
import 'pulse.dart';

// The pieces as solid things on the table. Each is drawn as its top, the
// way it looks from straight above, with its thickness going down from
// there. The camera turns that into what is seen: the sides that show, and
// how much of them. What is printed on the tops comes from pieces.dart.

/// Draws the sides of a solid that is [thickness] thick, under a top that
/// [drawOutline] draws the outline of. The outline is drawn again and again
/// lower down, close enough together to look like one surface. Every other
/// layer is painted with [line], if there is one: the edges of cards in a
/// pile.
void _paintSides(
  Canvas canvas, {
  required double thickness,
  required Paint side,
  Paint? line,
  required void Function(Paint paint) drawOutline,
}) {
  final layers = max(1, (thickness / 1.6).ceil());
  for (var layer = layers; layer >= 1; layer--) {
    canvas.save();
    canvas.transform(
      Matrix4.translationValues(0, 0, -thickness * layer / layers).storage,
    );
    drawOutline(line != null && layer.isOdd ? line : side);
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
    this.lineColour,
    this.inAir = false,
    required this.child,
  });

  final double thickness;

  /// The radius of the corners, as a share of the shorter side.
  final double roundness;

  final Color sideColour;

  /// For a pile of cards, whose sides show their edges: the colour of every
  /// other card.
  final Color? lineColour;

  /// Whether it is moving. The top is then a picture, as that only goes along,
  /// while what is seen of the sides changes all the time.
  final bool inAir;

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SlabPainter(this),
    child: inAir ? Pictured(child: child) : child,
  );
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
      side: Paint()..color = slab.sideColour,
      line: switch (slab.lineColour) {
        final line? => Paint()..color = line,
        null => null,
      },
      drawOutline: (paint) => canvas.drawRRect(outline, paint),
    );
  }

  @override
  bool shouldRepaint(_SlabPainter old) =>
      old.slab.thickness != slab.thickness ||
      old.slab.roundness != slab.roundness ||
      old.slab.sideColour != slab.sideColour ||
      old.slab.lineColour != slab.lineColour;
}

/// A card. With no [card] it lies face down.
class CardPiece extends StatelessWidget {
  const CardPiece({
    super.key,
    this.card,
    required this.tier,
    required this.thickness,
    this.light,
    this.inAir = false,
  });

  /// How round the corners of a card are.
  static const double roundness = 0.08;

  final GameCard? card;
  final int tier;
  final double thickness;

  /// The number of the light on it, as in [CardFace.light].
  final int? light;

  /// As in [Slab.inAir].
  final bool inAir;

  @override
  Widget build(BuildContext context) {
    final card = this.card;
    return Slab(
      thickness: thickness,
      roundness: roundness,
      sideColour: lookOf(context).cardSide,
      inAir: inAir,
      child: card == null ? CardBack(tier: tier) : CardFace(card, light: light),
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
    final look = lookOf(context);
    return Slab(
      thickness: thickness,
      roundness: CardPiece.roundness,
      sideColour: look.cardSide,
      lineColour: look.deckLine,
      child: CardBack(tier: tier),
    );
  }
}

/// A patron tile: thicker than a card.
class TilePiece extends StatelessWidget {
  const TilePiece({
    super.key,
    required this.patron,
    required this.thickness,
    this.inAir = false,
  });

  /// How round the corners of a tile are.
  static const double roundness = 0.12;

  final Patron patron;
  final double thickness;

  /// As in [Slab.inAir].
  final bool inAir;

  @override
  Widget build(BuildContext context) {
    return Slab(
      thickness: thickness,
      roundness: roundness,
      sideColour: lookOf(context).tileSide,
      inAir: inAir,
      child: PatronTile(patron),
    );
  }
}

/// A token: a round chip, [thickness] thick, or whatever stands in the place of
/// one in a look that has something taller.
class TokenPiece extends StatelessWidget {
  const TokenPiece({
    super.key,
    required this.kind,
    required this.thickness,
    this.rise = 0,
    this.nested = false,
    this.covered = false,
    this.loose = false,
  });

  final int kind;
  final double thickness;

  /// How much higher than a chip it stands ([Look.tokenRise]), in the measure of
  /// the table.
  final double rise;

  /// Whether it stands in another one, if it is something taller than a chip.
  final bool nested;

  /// Whether it has another on top of it, so that only its side can be seen.
  final bool covered;

  /// Whether it is away from its pile.
  final bool loose;

  @override
  Widget build(BuildContext context) {
    // Null for a wild one.
    final resource = kind == wildKind ? null : Resource.values[kind];
    final lights = covered ? null : Pulsing.lightsOf(context);
    return Drawn(
      (look, canvas, size) {
        final rise = look.tokenRise(resource) * size.width;
        if (rise > 0) {
          canvas.save();
          canvas.transform(Matrix4.translationValues(0, 0, rise).storage);
          look.standingToken(
            canvas,
            size,
            resource,
            nested: nested,
            covered: covered,
          );
          canvas.restore();
          return;
        }
        final face = Offset.zero & size;
        _paintSides(
          canvas,
          thickness: thickness,
          side: look.tokenSide(resource, face),
          drawOutline: (paint) => canvas.drawOval(face, paint),
        );
        look.token(canvas, size, resource);
      },
      of: (kind, thickness, nested, covered),
      size: Size.infinite,
      // The token stays as it is, and its light is made less.
      child: lights == null
          ? null
          : Drawn(
              (look, canvas, size) => look.dimToken(
                canvas,
                size,
                resource,
                lights.strengthOf(kind, loose: loose),
              ),
              of: (kind, loose),
              again: lights,
            ),
    );
  }
}

/// What the light in a token throws on the table round it, in a look that has
/// lights. It goes where the token is, under that and any other piece.
class TokenLight extends StatelessWidget {
  const TokenLight({super.key, required this.kind, this.loose = false});

  final int kind;

  /// Whether the token is away from its pile.
  final bool loose;

  @override
  Widget build(BuildContext context) {
    // Null for a wild one.
    final resource = kind == wildKind ? null : Resource.values[kind];
    final lights = Pulsing.lightsOf(context);
    return Drawn(
      (look, canvas, size) => look.tokenLight(
        canvas,
        size,
        resource,
        lights?.strengthOf(kind, loose: loose) ?? 1,
      ),
      of: (kind, loose),
      again: lights,
      size: Size.infinite,
    );
  }
}

/// The shadow a piece throws on what is under it: its outline, darkened and
/// blurred.
class CastShadow extends StatelessWidget {
  const CastShadow({
    super.key,
    required this.round,
    this.roundness = 0,
    this.outline,
    this.falls = Offset.zero,
    required this.blur,
    required this.darkness,
  });

  /// Whether the piece is round, like a token, rather than a rounded
  /// rectangle.
  final bool round;
  final double roundness;

  /// The outline of a piece that is neither, and how far the shadow of its top
  /// [falls] from that of its foot.
  final Path? outline;
  final Offset falls;

  /// How soft the edge is: the further the piece is from what its shadow
  /// falls on, the softer.
  final double blur;

  /// From 0, no shadow at all, to 1, black.
  final double darkness;

  /// Everything that it darkens, on a piece that is [size] large.
  Rect reach(Size size) {
    final foot = outline?.getBounds() ?? Offset.zero & size;
    return foot.expandToInclude(foot.shift(falls)).inflate(3 * blur);
  }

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
    if (shadow.outline case final outline?) {
      // The shadow of a wall is that of its foot, moved bit by bit to where that
      // of its top is.
      const steps = 8;
      final all = Path();
      for (var step = 0; step <= steps; step++) {
        all.addPath(outline, shadow.falls * (step / steps));
      }
      canvas.drawPath(all, paint);
    } else if (shadow.round) {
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
      old.shadow.outline != shadow.outline ||
      old.shadow.falls != shadow.falls ||
      old.shadow.blur != shadow.blur ||
      old.shadow.darkness != shadow.darkness;
}

/// A small round label with a number: how many tokens a pile holds.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final ink = lookOf(context).labelInk;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide;
        return Drawn(
          (look, canvas, size) => look.label(canvas, size),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.14),
              child: FitText(
                '$count',
                size: size * 0.66,
                colour: ink.colour,
                outline: ink.line,
                bold: true,
              ),
            ),
          ),
        );
      },
    );
  }
}
