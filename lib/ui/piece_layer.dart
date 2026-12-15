import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'camera.dart';
import 'motion.dart';
import 'solids.dart';

/// A solid thing on the table, as the two widgets that draw it in a
/// [Stack]: its shadow, then the thing itself.
///
/// The [child] is the thing seen from straight above, [size] across. The
/// [pose] says where on the table it is and how it is turned; the camera
/// does the rest. Its shadow falls on whatever is under it, off to the side
/// the light does not come from, and further off the higher the thing is.
List<Widget> standing({
  required Object key,
  required Camera camera,
  required Pose pose,
  required Size size,
  required double thickness,
  required bool round,
  double roundness = 0,
  required Widget child,
}) {
  final scale = pose.scale;
  final faceUp = pose.turned < 0.5;
  final turning = pose.turned > 0.001 && pose.turned < 0.999;
  final toMiddle = Matrix4.translationValues(
    -size.width / 2,
    -size.height / 2,
    0,
  );

  // The thing is drawn by its top, which is its thickness above its
  // underside.
  final top = Matrix4.translationValues(
    pose.centre.dx,
    pose.centre.dy,
    pose.lift + thickness * scale,
  )..rotateZ(pose.tilt);
  if (turning) {
    // Turning over: edge-on at the halfway point, where the other side
    // takes over.
    top.rotateY(pi * (faceUp ? pose.turned : pose.turned - 1));
  }
  top
    ..multiply(Matrix4.diagonal3Values(scale, scale, scale))
    ..multiply(toMiddle);

  final above = max(0.0, pose.lift - pose.ground);
  final reach = above + thickness * scale;
  final narrowed = turning ? max(0.05, cos(pi * pose.turned).abs()) : 1.0;
  final shade =
      Matrix4.translationValues(
          pose.centre.dx + reach * lightSlant.dx,
          pose.centre.dy + reach * lightSlant.dy,
          pose.ground,
        )
        ..rotateZ(pose.tilt)
        ..multiply(Matrix4.diagonal3Values(scale * narrowed, scale, 1))
        ..multiply(toMiddle);

  Widget placed(Object key, Matrix4 where, Widget child) => Positioned(
    key: ValueKey(key),
    left: 0,
    top: 0,
    width: size.width,
    height: size.height,
    child: Transform(transform: camera.matrix.multiplied(where), child: child),
  );

  final opacity = pose.opacity.clamp(0.0, 1.0);
  return [
    placed(
      (key, 'shadow'),
      shade,
      CastShadow(
        round: round,
        roundness: roundness,
        blur: (0.5 + reach * 0.28) / scale,
        darkness: (0.5 - above * 0.005).clamp(0.2, 0.5) * opacity,
      ),
    ),
    placed(
      key,
      top,
      opacity < 1 ? Opacity(opacity: opacity, child: child) : child,
    ),
  ];
}

/// Draws the loose pieces: either those lying still or those on their way.
///
/// The two are separate layers because they are redrawn at different times.
/// The pieces lying still change only when one sets off or arrives. Those on
/// their way are redrawn at every tick of the clock, and always on top:
/// whatever is in the air passes over what lies on the table.
class PieceLayer extends StatelessWidget {
  const PieceLayer({
    super.key,
    required this.motion,
    required this.layout,
    required this.data,
    required this.moving,
  });

  final Motion motion;
  final BoardLayout layout;
  final GameData data;

  /// Whether this is the layer of pieces on their way.
  final bool moving;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: moving
              ? ListenableBuilder(
                  listenable: motion.ticks,
                  builder: (context, _) => _pieces(),
                )
              : _pieces(),
        ),
      ),
    );
  }

  Widget _pieces() {
    final now = motion.now;
    final sprites = [
      for (final sprite in motion.sprites)
        if (sprite.isTravelling(now) == moving) sprite,
    ];
    if (moving) {
      // Whatever set off later passes over what set off before.
      sprites.sort((a, b) {
        final order = a.begin.compareTo(b.begin);
        return order != 0 ? order : a.serial.compareTo(b.serial);
      });
    } else {
      sprites.sort((a, b) {
        final order = layout.depthOf(a.to).compareTo(layout.depthOf(b.to));
        return order != 0 ? order : a.serial.compareTo(b.serial);
      });
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [for (final sprite in sprites) ..._piece(sprite, now)],
    );
  }

  List<Widget> _piece(Sprite sprite, Duration now) {
    final type = sprite.type;
    final to = layout.poseOf(sprite.to, type);
    final pose = moving
        ? Pose.between(
            layout.poseOf(sprite.from, type),
            to,
            sprite.progress(now),
            hop: layout.hopOf(type),
          )
        : to;

    switch (type) {
      case PieceType.card:
        final card = data.card(sprite.id);
        return standing(
          key: sprite.serial,
          camera: layout.camera,
          pose: pose,
          size: layout.card,
          thickness: layout.cardThickness,
          round: false,
          roundness: CardPiece.roundness,
          // The face of a card lying face down is not drawn at all.
          child: CardPiece(
            card: pose.turned < 0.5 ? card : null,
            tier: card.tier,
            thickness: layout.cardThickness,
          ),
        );
      case PieceType.token:
        return standing(
          key: sprite.serial,
          camera: layout.camera,
          pose: pose,
          size: layout.tokenSize,
          thickness: layout.tokenThickness,
          round: true,
          child: TokenPiece(kind: sprite.id, thickness: layout.tokenThickness),
        );
      case PieceType.patron:
        return standing(
          key: sprite.serial,
          camera: layout.camera,
          pose: pose,
          size: layout.patronSize,
          thickness: layout.patronThickness,
          round: false,
          roundness: TilePiece.roundness,
          child: TilePiece(
            patron: data.patron(sprite.id),
            thickness: layout.patronThickness,
          ),
        );
    }
  }
}
