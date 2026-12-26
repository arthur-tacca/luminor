import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'camera.dart';
import 'looks/look.dart';
import 'motion.dart';
import 'pictured.dart';
import 'pulse.dart';
import 'solids.dart';

/// A solid thing on the table, as the two widgets that draw it in a
/// [Stack]: its shadow, then the thing itself.
///
/// The [child] is the thing seen from straight above, [size] across. The
/// [pose] says where on the table it is and how it is turned; the camera
/// does the rest. Its shadow falls on whatever is under it, off to the side
/// the light does not come from, and further off the higher the thing is.
///
/// A thing that has left the table is held up to face the viewer, and is
/// seen straight on, with no side showing. On its way there it is seen part
/// one way and part the other. One that turns over while it is held up is
/// seen from close by, so that the edge coming up is plainly the nearer.
///
/// What is taller than it is [thickness] thick says so by its [outline], as seen
/// from straight above, and by how [high] it stands on what is under it.
List<Widget> standing({
  required Object key,
  required Camera camera,
  required Pose pose,
  required Size size,
  required double thickness,
  required bool round,
  double roundness = 0,
  Path? outline,
  double high = 0,
  required Widget child,
}) {
  final scale = pose.scale;
  final faceUp = pose.turned < 0.5;
  final turning = pose.turned > 0.001 && pose.turned < 0.999;
  // Turning over: edge-on at the halfway point, where the other side takes
  // over.
  final turn = turning ? pi * (faceUp ? pose.turned : pose.turned - 1) : 0.0;
  void turnOver(Matrix4 matrix) => matrix
    ..rotateY(turn * pose.over.dx)
    ..rotateX(-turn * pose.over.dy);
  final toMiddle = Matrix4.translationValues(
    -size.width / 2,
    -size.height / 2,
    0,
  );
  final above = max(0.0, pose.lift - pose.ground);
  // The shadow of something tall begins at its foot.
  final reach = above + (outline == null ? thickness * scale : 0);
  // Its shadow is narrower meanwhile.
  final narrowed = turning ? max(0.05, cos(pi * pose.turned).abs()) : 1.0;
  final sideways = pose.over.dy == 0;
  final shadeWidth = sideways ? narrowed : 1.0;
  final shadeHeight = sideways ? 1.0 : narrowed;

  // Lying on the table, the thing is drawn by its top, which is its
  // thickness above its underside.
  final top = Matrix4.translationValues(
    pose.centre.dx,
    pose.centre.dy,
    pose.lift + thickness * scale,
  )..rotateZ(pose.tilt);
  if (turning) turnOver(top);
  top
    ..multiply(Matrix4.diagonal3Values(scale, scale, scale))
    ..multiply(toMiddle);
  final shade =
      Matrix4.translationValues(
          pose.centre.dx + reach * lightSlant.dx,
          pose.centre.dy + reach * lightSlant.dy,
          pose.ground,
        )
        ..rotateZ(pose.tilt)
        ..multiply(
          Matrix4.diagonal3Values(scale * shadeWidth, scale * shadeHeight, 1),
        )
        ..multiply(toMiddle);
  var seenTop = camera.matrix.multiplied(top);
  var seenShade = camera.matrix.multiplied(shade);

  if (pose.facing > 0) {
    // Held up, it is drawn flat on the screen, as large as it is seen to be
    // where it is, with its shadow just behind it.
    final at = camera.project(pose.centre, pose.lift);
    final across = scale * camera.scaleAt(pose.centre, pose.lift);
    final heldTop = Matrix4.translationValues(at.dx, at.dy, 0);
    if (turning) {
      final away = _eyeAway * size.longestSide * across;
      heldTop.multiply(Matrix4.identity()..setEntry(3, 2, -1 / away));
    }
    heldTop.rotateZ(pose.tilt);
    if (turning) turnOver(heldTop);
    heldTop
      ..multiply(Matrix4.diagonal3Values(across, across, across))
      ..multiply(toMiddle);
    final behind = lightSlant * (reach * across / scale);
    final heldShade =
        Matrix4.translationValues(at.dx + behind.dx, at.dy + behind.dy, 0)
          ..rotateZ(pose.tilt)
          ..multiply(
            Matrix4.diagonal3Values(
              across * shadeWidth,
              across * shadeHeight,
              1,
            ),
          )
          ..multiply(toMiddle);
    seenTop = _between(seenTop, heldTop, pose.facing, size);
    seenShade = _between(seenShade, heldShade, pose.facing, size);
  }

  Widget placed(Object key, Matrix4 where, Widget child) => Positioned(
    key: ValueKey(key),
    left: 0,
    top: 0,
    width: size.width,
    height: size.height,
    child: Transform(transform: where, child: child),
  );

  final opacity = pose.opacity.clamp(0.0, 1.0);
  return [
    placed(
      (key, 'shadow'),
      seenShade,
      CastShadow(
        round: round,
        roundness: roundness,
        outline: outline,
        falls: lightSlant * high,
        // That of its top is softer, but all of it is drawn as one.
        blur: (0.5 + (reach + high * scale / 3) * 0.28) / scale,
        darkness: (0.5 - above * 0.005).clamp(0.2, 0.5) * opacity,
      ),
    ),
    placed(
      key,
      seenTop,
      opacity < 1 ? Opacity(opacity: opacity, child: child) : child,
    ),
  ];
}

/// How far the eye is from a thing that turns over while it is held up, as
/// a multiple of the longer side of the thing.
const double _eyeAway = 2.5;

/// How a thing [size] across is drawn when it is [facing] of the way from
/// lying on the table, drawn by [lying], to held up, drawn by [held].
///
/// A matrix and any multiple of it draw the same picture, so before the two
/// are mixed they are made to agree: each leaves the middle of the thing at
/// a depth of one. [held] does already.
Matrix4 _between(Matrix4 lying, Matrix4 held, double facing, Size size) {
  if (facing >= 1) return held;
  final from = lying.storage;
  final to = held.storage;
  final depth = from[3] * size.width / 2 + from[7] * size.height / 2 + from[15];
  final mixed = Matrix4.zero();
  for (var i = 0; i < 16; i++) {
    mixed.storage[i] = from[i] / depth * (1 - facing) + to[i] * facing;
  }
  return mixed;
}

/// Things that stay as they are for a while, as one widget in the same [Stack]:
/// a single picture of all that [things] has from [standing]. It is only made
/// again when [of], which is all that it goes by, is no longer the same.
Widget lying({
  required Object key,
  required Object of,
  required List<Widget> Function() things,
}) => Positioned.fill(
  key: ValueKey((key, 'lying')),
  child: Lasting(
    of: of,
    builder: () {
      final drawn = things();
      return Pictured(
        region: drawn.map(_seen).reduce((a, b) => a.expandToInclude(b)),
        child: Stack(clipBehavior: Clip.none, children: drawn),
      );
    },
  ),
);

/// The part of the screen in which one of the widgets from [standing] is seen.
Rect _seen(Widget drawn) {
  final Positioned(:width!, :height!, :child) = drawn as Positioned;
  final Transform(:transform, child: thing) = child as Transform;
  final size = Size(width, height);
  return switch (thing) {
    // A shadow goes on for some way beyond its outline. That is also enough for
    // the sides of the thing itself, down to the edge that it stands on.
    CastShadow() => MatrixUtils.transformRect(transform, thing.reach(size)),
    // As far as [Look.standingToken] may go.
    TokenPiece(:final rise) when rise > 0 => MatrixUtils.transformRect(
      transform * Matrix4.translationValues(0, 0, rise) as Matrix4,
      (Offset.zero & size).inflate(width * 0.4),
    ),
    _ => MatrixUtils.transformRect(transform, Offset.zero & size),
  };
}

/// Which of the loose pieces a layer draws.
enum PieceGroup {
  /// Those lying still on the table.
  onTable,

  /// Those lying still off it, in the staging area.
  staged,

  /// The cards that are being looked at, or whatever scores, over the dimmed
  /// table.
  onShow,

  /// Those on their way.
  moving,
}

/// Draws some of the loose pieces: one [PieceGroup] of them.
///
/// They are separate layers because they are redrawn at different times and
/// lie at different heights. The pieces lying still change only when one
/// sets off or arrives, and are pictures until then: one for each card and
/// tile, and one for each pile of tokens. Those on show lie over the table once
/// it has been dimmed, and cards off a deck can be moved by a finger there.
/// Those on their way are redrawn at every tick of the clock, and always on
/// top: whatever is in the air passes over what lies still.
class PieceLayer extends StatelessWidget {
  const PieceLayer({
    super.key,
    required this.motion,
    required this.layout,
    required this.data,
    required this.group,
  });

  final Motion motion;
  final BoardLayout layout;
  final GameData data;
  final PieceGroup group;

  bool get _moving => group == PieceGroup.moving;

  @override
  Widget build(BuildContext context) {
    final lights = Pulsing.lightsOf(context);
    final look = lookOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: _moving || group == PieceGroup.onShow
              ? ListenableBuilder(
                  listenable: motion.ticks,
                  builder: (context, _) => _pieces(look, lights),
                )
              : _pieces(look, lights),
        ),
      ),
    );
  }

  bool _draws(Sprite sprite, Duration now) {
    if (sprite.isTravelling(now)) return _moving;
    return group ==
        switch (sprite.to) {
          OnStage() || AmongStaged() || WithStaged() => PieceGroup.staged,
          OnShow() || OffDeck() || OnScores() => PieceGroup.onShow,
          _ => PieceGroup.onTable,
        };
  }

  Widget _pieces(Look look, Lights? lights) {
    final now = motion.now;
    final sprites = [
      for (final sprite in motion.sprites)
        if (_draws(sprite, now)) sprite,
    ];
    final poses = {for (final sprite in sprites) sprite: _poseOf(sprite, now)};
    if (_moving) {
      // Whatever is higher passes over what is lower. The cards still on
      // their deck are among these too, waiting for their turn to be dealt.
      sprites.sort((a, b) {
        var order = poses[a]!.lift.compareTo(poses[b]!.lift);
        if (order == 0) order = a.begin.compareTo(b.begin);
        return order != 0 ? order : a.serial.compareTo(b.serial);
      });
    } else {
      sprites.sort((a, b) {
        final order = layout.depthOf(a.to).compareTo(layout.depthOf(b.to));
        return order != 0 ? order : a.serial.compareTo(b.serial);
      });
    }
    // Where the cards off a deck pile up only the last of them is seen, and
    // is drawn as high as the pile.
    final piled = _moving
        ? const <Sprite>[]
        : [
            for (final sprite in sprites)
              if (sprite.to case OffDeck(:final passed)
                  when passed >= layout.deckRow)
                sprite,
          ];
    // In a pile of tokens only the light of the top one is seen.
    final tops = <int, int>{
      if (!_moving)
        for (final sprite in sprites)
          if (sprite.to case InPile(:final kind, :final level)) kind: level,
    };
    bool shines(Sprite sprite) => switch (sprite.to) {
      InPile(:final kind, :final level) when !_moving => level == tops[kind],
      _ => sprite.type == PieceType.token,
    };
    // What stays as it is for a while is in a picture, one for each place. That is
    // all but the lights that go up and down, and what is on its way or moved by
    // a finger.
    bool varies(Sprite sprite) =>
        lights != null &&
        lights.vary &&
        (sprite.type == PieceType.card ? lights.cards : shines(sprite));
    Object? pictureOf(Sprite sprite) => switch (sprite.to) {
      _ when _moving || varies(sprite) => null,
      InPile(:final kind) => kind,
      _ when piled.contains(sprite) => 'piled',
      OffDeck(:final passed) when passed != passed.roundToDouble() => null,
      final place => place,
    };
    final pictures = <Object, List<Sprite>>{};
    for (final sprite in sprites) {
      (pictures[pictureOf(sprite) ?? sprite] ??= []).add(sprite);
    }
    List<Widget> drawn(Sprite sprite) => !piled.contains(sprite)
        ? _piece(
            look,
            sprite,
            poses[sprite]!,
            above: switch (sprite.to) {
              InPile(:final kind, :final level) when !_moving =>
                tops[kind]! - level,
              _ => 0,
            },
            inAir: pictureOf(sprite) == null && !varies(sprite),
          )
        : sprite == piled.last
        ? _piece(look, sprite, poses[piled.first]!, cards: piled.length)
        : const [];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // It falls on the table and is under all the pieces, so that none of
        // them takes on the colour of another.
        for (final sprite in sprites)
          if (shines(sprite))
            _token(
              (sprite.serial, 'light'),
              poses[sprite]!,
              TokenLight(kind: sprite.id, loose: sprite.to is! InPile),
            ).last,
        for (final MapEntry(key: place, value: there) in pictures.entries)
          if (place is Sprite)
            ...drawn(place)
          else
            lying(
              key: place,
              of: (
                look,
                layout,
                [for (final piece in there) piece.serial].join(' '),
              ),
              things: () => [for (final piece in there) ...drawn(piece)],
            ),
      ],
    );
  }

  Pose _poseOf(Sprite sprite, Duration now) {
    final type = sprite.type;
    final to = layout.poseOf(sprite.to, type);
    if (!_moving) return to;
    return Pose.between(
      layout.poseOf(sprite.from, type),
      to,
      sprite.progress(now),
      hop: layout.hopOf(type),
    );
  }

  List<Widget> _token(
    Object key,
    Pose pose,
    Widget child, {
    Path? outline,
    double high = 0,
  }) => standing(
    key: key,
    camera: layout.camera,
    pose: pose,
    size: layout.tokenSize,
    thickness: layout.tokenThickness,
    round: true,
    outline: outline,
    high: high,
    child: child,
  );

  /// A piece, or a pile of [cards] with that one on top. A token may have some
  /// more [above] it. One that is [inAir] has a new place all the time, but is not
  /// built again for that.
  List<Widget> _piece(
    Look look,
    Sprite sprite,
    Pose pose, {
    int cards = 1,
    int above = 0,
    bool inAir = false,
  }) {
    switch (sprite.type) {
      case PieceType.card:
        final card = data.card(sprite.id);
        // The face of a card lying face down is not drawn at all.
        final face = pose.turned < 0.5 ? card : null;
        final thickness = layout.deckThickness(cards);
        return standing(
          key: sprite.serial,
          camera: layout.camera,
          pose: pose,
          size: layout.card,
          thickness: thickness,
          round: false,
          roundness: CardPiece.roundness,
          child: Lasting(
            of: (face, thickness, sprite.light, inAir),
            builder: () => CardPiece(
              card: face,
              tier: card.tier,
              thickness: thickness,
              light: sprite.light,
              inAir: inAir,
            ),
          ),
        );
      case PieceType.token:
        final resource = sprite.id == wildKind
            ? null
            : Resource.values[sprite.id];
        final rise = look.tokenRise(resource) * layout.token;
        final nested = switch (sprite.to) {
          InPile(:final level) => !_moving && level > 0,
          _ => false,
        };
        final drawn = _token(
          sprite.serial,
          pose,
          TokenPiece(
            kind: sprite.id,
            thickness: layout.tokenThickness,
            rise: rise,
            nested: nested,
            covered: above > 0,
            loose: sprite.to is! InPile,
          ),
          outline: rise > 0
              ? look.tokenOutline(layout.tokenSize, resource)
              : null,
          high: rise > 0 ? rise + (above + 1) * layout.tokenThickness : 0,
        );
        // Of a pile of those that stand in one another only the lowest has a
        // shadow, which is that of all of them.
        return rise > 0 && nested ? [drawn.last] : drawn;
      case PieceType.patron:
        return standing(
          key: sprite.serial,
          camera: layout.camera,
          pose: pose,
          size: layout.patronSize,
          thickness: layout.patronThickness,
          round: false,
          roundness: TilePiece.roundness,
          child: Lasting(
            of: (layout, inAir),
            builder: () => TilePiece(
              patron: data.patron(sprite.id),
              thickness: layout.patronThickness,
              inAir: inAir,
            ),
          ),
        );
    }
  }
}
