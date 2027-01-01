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
/// lower down, close enough together to look like one surface.
void _paintSides(
  Canvas canvas, {
  required double thickness,
  required Paint side,
  required void Function(Paint paint) drawOutline,
}) {
  final layers = max(1, (thickness / 1.6).ceil());
  for (var layer = layers; layer >= 1; layer--) {
    canvas.save();
    canvas.transform(
      Matrix4.translationValues(0, 0, -thickness * layer / layers).storage,
    );
    drawOutline(side);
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
    this.inAir = false,
    required this.child,
  });

  final double thickness;

  /// The radius of the corners, as a share of the shorter side.
  final double roundness;

  final Color sideColour;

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
      drawOutline: (paint) => canvas.drawRRect(outline, paint),
    );
  }

  @override
  bool shouldRepaint(_SlabPainter old) =>
      old.slab.thickness != slab.thickness ||
      old.slab.roundness != slab.roundness ||
      old.slab.sideColour != slab.sideColour;
}

/// A card. With no [card] it lies face down.
class CardPiece extends StatelessWidget {
  const CardPiece({
    super.key,
    this.card,
    required this.tier,
    required this.thickness,
    this.light,
    this.heldUp = false,
    this.inAir = false,
    this.asInPile = 0,
    this.out = 1,
  });

  /// How round the corners of a card are.
  static const double roundness = 0.08;

  final GameCard? card;
  final int tier;
  final double thickness;

  /// The number of the light on it, as in [CardFace.light].
  final int? light;

  /// As in [Look.cardLine].
  final bool heldUp;

  /// As in [Slab.inAir].
  final bool inAir;

  /// How much its back looks as it does in a draw pile, from 0 to 1, and how much of its
  /// width is out of the table there.
  final double asInPile;
  final double out;

  @override
  Widget build(BuildContext context) {
    final card = this.card;
    return Slab(
      thickness: thickness,
      roundness: roundness,
      sideColour: lookOf(context).cardSide,
      inAir: inAir,
      child: card != null
          ? CardFace(card, light: light, heldUp: heldUp)
          : asInPile == 0
          ? CardBack(tier: tier)
          : _backInPile(),
    );
  }

  Widget _backInPile() => LayoutBuilder(
    builder: (context, constraints) => Stack(
      fit: StackFit.expand,
      children: [
        CardBack(tier: tier),
        Opacity(
          opacity: asInPile,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              constraints.biggest.shortestSide * roundness,
            ),
            child: DeckFace(tier: tier, out: out),
          ),
        ),
      ],
    ),
  );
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
    this.lean,
    this.open = 1,
    this.covered = false,
    this.loose = false,
  });

  final int kind;
  final double thickness;

  /// From where it is seen if it is a vessel, and how far open it is
  /// ([Look.vessel]). There is no need to say so where it is shown by itself.
  final Offset? lean;
  final double open;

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
        if (look.statureOf(resource) != null) {
          look.vessel(
            canvas,
            size,
            resource,
            lean: lean ?? const Offset(0, -0.4),
            open: open,
          );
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
      of: (kind, thickness, lean, open),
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

/// The shadow that a flat piece throws on what is right under it: its outline,
/// darkened and blurred.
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

  /// Everything that it darkens, on a piece that is [size] large.
  Rect reach(Size size) => (Offset.zero & size).inflate(3 * blur);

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

/// A small label with a number: how many tokens there are of a resource in the supply, or
/// of the wild ones, or how many cards there are in the draw pile of a tier. The first are
/// round, and the last is like a small card.
class CountBadge extends StatelessWidget {
  const CountBadge(
    this.count, {
    super.key,
    required this.resource,
    this.filled = false,
  }) : tier = null;

  const CountBadge.ofDeck(this.count, {super.key, required int this.tier})
    : resource = null,
      filled = true;

  final int count;
  final Resource? resource;
  final int? tier;

  /// With a number as large as there is room for.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final tier = this.tier;
    final look = lookOf(context);
    final ink = tier == null
        ? look.labelInk(resource)
        : look.deckLabelInk(tier);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide;
        return Drawn(
          (look, canvas, size) {
            final shape = RRect.fromRectAndRadius(
              Offset.zero & size,
              Radius.circular(size.width * (tier == null ? 0.5 : 0.2)),
            );
            tier == null
                ? look.label(canvas, shape, resource)
                : look.deckLabel(canvas, shape, tier);
          },
          of: (resource, tier),
          child: Center(
            child: Padding(
              // Most of those of the decks have two figures, side by side.
              padding: tier == null
                  ? EdgeInsets.all(size * (filled ? 0.12 : 0.14))
                  : EdgeInsets.symmetric(horizontal: size * 0.1),
              child: FitText(
                '$count',
                size: size * (filled ? 0.78 : 0.66),
                colour: ink.colour,
                outline: ink.line,
                bold: true,
                figures: filled,
              ),
            ),
          ),
        );
      },
    );
  }
}
