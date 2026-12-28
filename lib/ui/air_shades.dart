import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'clusters.dart';
import 'looks/look.dart';
import 'motion.dart';
import 'posture.dart';
import 'shade.dart';

/// The shadows that the pieces on their way throw on the table.
///
/// They are not drawn with the pieces, which are in front of everything: a shadow falls
/// on whatever is under it, and that is not all as high. So there are two layers of them.
/// The one is on the table and what lies flat on it, under all that stands there. The other
/// is [onTops] of the draw piles and the tokens, and goes down the sides of the piles.
///
/// Off the table the shadow of a piece is right behind it, and is drawn together with it.
/// The one here fades meanwhile ([flatness]).
class AirShades extends StatelessWidget {
  const AirShades({
    super.key,
    required this.motion,
    required this.layout,
    required this.decks,
    required this.onTops,
  });

  final Motion motion;
  final BoardLayout layout;

  /// How many cards there are in the draw pile of each tier, or null for one that is not
  /// on the table at the moment, as it is being looked through.
  final List<int?> decks;

  final bool onTops;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _AirPainter(this, lookOf(context)),
        ),
      ),
    ),
  );
}

class _AirPainter extends CustomPainter {
  _AirPainter(this.air, this.look) : super(repaint: air.motion.ticks);

  final AirShades air;
  final Look look;

  Motion get motion => air.motion;
  BoardLayout get layout => air.layout;

  @override
  bool shouldRepaint(_AirPainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    final now = motion.now;
    final flying = [
      for (final sprite in motion.sprites)
        if (sprite.isTravelling(now)) ?_flying(sprite, now),
    ];
    if (flying.isEmpty) return;
    canvas.save();
    if (!look.grounded) {
      // There is nothing for them to fall on beyond the edge of the table.
      final Rect(:topLeft, :topRight, :bottomRight, :bottomLeft) = layout.table;
      canvas.clipPath(
        Path()..addPolygon([
          for (final corner in [topLeft, topRight, bottomRight, bottomLeft])
            layout.camera.project(corner),
        ], true),
      );
    }
    for (final piece in flying) {
      if (air.onTops) {
        _overDecks(canvas, piece);
        _overTokens(canvas, piece);
      } else {
        canvas.save();
        canvas.transform(layout.camera.matrix.storage);
        piece.draw(canvas, 0);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  /// A piece on its way, if there is anything to be seen of its shadow here.
  _Flying? _flying(Sprite sprite, Duration now) {
    final pose = layout.poseBetween(
      sprite.type,
      sprite.from,
      sprite.to,
      sprite.progress(now),
    );
    final isToken = sprite.type == PieceType.token;
    final stands = isToken && !layout.clusters.piled;
    final strength =
        pose.opacity.clamp(0.0, 1.0) *
        outOfPile(layout, pose) *
        (1 - flatness(sprite, now, stands: stands));
    if (strength < 0.01) return null;
    if (isToken) {
      return _Flying(
        sprite,
        look.tokenShade(
          resourceOf(sprite.id),
          open: opennessOf(look, motion, sprite),
        ),
        at: footOf(look, layout, sprite.id, pose),
        unit:
            layout.token *
            pose.scale *
            footSize(look, layout, sprite.id, pose.lift),
        lift: pose.lift,
        strength: strength,
      );
    }
    final unit = layout.token;
    final corners = _corners(
      sprite.type == PieceType.card ? layout.card : layout.patronSize,
      pose,
    );
    final lowest = corners.map((corner) => corner.$2).reduce(min);
    return _Flying(
      sprite,
      Shade([
        [for (final (at, high) in corners) (at / unit, (high - lowest) / unit)],
      ]),
      at: pose.centre,
      unit: unit,
      lift: max(0, pose.lift + lowest),
      strength: strength,
    );
  }

  /// Those of a card or a tile, however it is turned, from its middle.
  static List<Corner> _corners(Size size, Pose pose) {
    final turn = pi * pose.turned;
    final (cosY, sinY) = (cos(turn * pose.over.dx), sin(turn * pose.over.dx));
    final (cosX, sinX) = (cos(turn * pose.over.dy), -sin(turn * pose.over.dy));
    final (cosT, sinT) = (cos(pose.tilt), sin(pose.tilt));
    final Size(:width, :height) = size * pose.scale;
    return [
      for (final (right, down) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)])
        // They are round.
        for (final (inX, inY) in const [(0.0, 0.07), (0.02, 0.02), (0.07, 0.0)])
          () {
            final x = right * (width / 2 - inX * width);
            final y = down * (height / 2 - inY * width);
            final (y1, z1) = (cosX * y, sinX * y);
            final (x2, z2) = (cosY * x + sinY * z1, cosY * z1 - sinY * x);
            return (Offset(cosT * x2 - sinT * y1, sinT * x2 + cosT * y1), z2);
          }(),
    ];
  }

  /// On the draw piles. One that has just come off a pile, or goes back on it, is not
  /// over that.
  void _overDecks(Canvas canvas, _Flying piece) {
    for (var tier = tierCount; tier >= 1; tier--) {
      final cards = air.decks[tier - 1];
      if (cards == null || piece.belongsTo(tier)) continue;
      final blocks = layout.blocksOf(tier, cards);
      for (final block in blocks) {
        _onSide(canvas, piece, block);
      }
      for (final (:under, from: _, :to) in blocks) {
        _onTop(canvas, piece, Path()..addRect(under), to);
      }
    }
  }

  /// On the tokens that stand or lie in the supply with none on top of them.
  void _overTokens(Canvas canvas, _Flying piece) {
    final unit = layout.token;
    for (var kind = 0; kind < tokenKinds; kind++) {
      final there = [
        for (final sprite in motion.sprites)
          if (sprite.type == PieceType.token &&
              sprite.id == kind &&
              sprite.to is InPile &&
              !sprite.isTravelling(motion.now))
            layout.poseOf(sprite.to, PieceType.token),
      ];
      if (there.isEmpty) continue;
      final resource = resourceOf(kind);
      final high = (look.statureOf(resource)?.step ?? Clusters.chip) * unit;
      final outline = look
          .vesselOutline(layout.tokenSize, resource)
          .shift(-layout.tokenSize.center(Offset.zero));
      for (final pose in there) {
        final isUnder = there.any(
          (other) =>
              other.lift > pose.lift &&
              (other.centre - pose.centre).distance < unit * 0.75,
        );
        if (isUnder) continue;
        _onTop(canvas, piece, outline.shift(pose.centre), pose.lift + high);
      }
    }
  }

  /// On something flat that is so [high] over the table.
  void _onTop(Canvas canvas, _Flying piece, Path face, double high) {
    if (piece.lift < high - layout.card.width * 0.03) return;
    if (!piece.reach(high).overlaps(face.getBounds())) return;
    canvas.save();
    canvas.transform(
      layout.camera.matrix
          .multiplied(Matrix4.translationValues(0, 0, high))
          .storage,
    );
    canvas.clipPath(face);
    piece.draw(canvas, high);
    canvas.restore();
  }

  /// On the side of a box that is towards the market, which is where the light comes from.
  ///
  /// What falls there would fall on the table further on if the box were not there. So it is
  /// drawn as it would be on the table, and then moved to the side along the way that the
  /// light goes.
  void _onSide(Canvas canvas, _Flying piece, Block block) {
    final (:under, :from, :to) = block;
    final Offset(:dx, :dy) = lightSlant;
    final x = under.right;
    if (dx >= 0 || piece.at.dx < x && piece.lift < to) return;
    Offset onTable(double y, double high) =>
        Offset(x + dx * high, y + dy * high);
    final face = Path()
      ..addPolygon([
        onTable(under.top, from),
        onTable(under.top, to),
        onTable(under.bottom, to),
        onTable(under.bottom, from),
      ], true);
    if (!piece.reach(0).overlaps(face.getBounds())) return;
    canvas.save();
    canvas.transform(
      layout.camera.matrix
          .multiplied(
            Matrix4(
              0,
              -dy / dx,
              1 / dx,
              0, //
              0,
              1,
              0,
              0, //
              1,
              0,
              0,
              0, //
              x,
              dy / dx * x,
              -x / dx,
              1,
            ),
          )
          .storage,
    );
    canvas.clipPath(face);
    piece.draw(canvas, 0, nearer: (from + to) / 2);
    canvas.restore();
  }
}

/// A piece in the air: the shadow of it, where on the table it is, and how high above
/// that.
class _Flying {
  _Flying(
    this.sprite,
    this.shade, {
    required this.at,
    required this.unit,
    required this.lift,
    required this.strength,
  });

  final Sprite sprite;
  final Shade shade;
  final Offset at;
  final double unit;
  final double lift;
  final double strength;

  /// Whether it comes off the draw pile of that tier, or goes back on it.
  bool belongsTo(int tier) => [
    sprite.from,
    sprite.to,
  ].any((place) => place is OnDeck && place.tier == tier);

  double _above(double ground) => max(0, (lift - ground) / unit);

  /// How far its shadow goes on something that is so high.
  Rect reach(double ground) => shade.reach(at, unit, _above(ground));

  /// Draws it there. A side is so much [nearer] to the piece than that is.
  void draw(Canvas canvas, double ground, {double nearer = 0}) {
    final above = _above(ground);
    if (ground == 0 && nearer == 0 && sprite.type == PieceType.token) {
      shade.drawFoot(canvas, at, unit, above);
    }
    shade.draw(
      canvas,
      at,
      unit,
      above,
      dark: Shade.darkness * strength,
      nearer: nearer / unit,
    );
  }
}
