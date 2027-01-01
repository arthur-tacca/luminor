import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'camera.dart';
import 'clusters.dart';
import 'looks/look.dart';
import 'motion.dart';
import 'pictured.dart';
import 'posture.dart';
import 'pulse.dart';
import 'shade.dart';
import 'solids.dart';

/// A solid thing on the table, as the widget that draws it in a [Stack].
///
/// The [child] is the thing seen from straight above, [size] across. The
/// [pose] says where on the table it is and how it is turned; the camera
/// does the rest.
///
/// A thing that has left the table is held up to face the viewer, and is
/// seen straight on, with no side showing. On its way there it is seen part
/// one way and part the other. One that turns over while it is held up is
/// seen from close by, so that the edge coming up is plainly the nearer.
///
/// The [child] of a card that is turning over is the side of it that is seen
/// ([showsFace]).
Widget solid({
  required Object key,
  required Camera camera,
  required Pose pose,
  required Size size,
  required double thickness,
  required Widget child,
}) {
  final scale = pose.scale;
  final turning = _isTurning(pose);
  final turn = turning
      ? pi * (showsFace(camera, pose) ? pose.turned : pose.turned - 1)
      : 0.0;
  void turnOver(Matrix4 matrix) => matrix
    ..rotateY(turn * pose.over.dx)
    ..rotateX(-turn * pose.over.dy);
  final toMiddle = _toMiddle(size);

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
  var seen = camera.matrix.multiplied(top);

  if (pose.facing > 0) {
    // Held up, it is drawn flat on the screen, as large as it is seen to be
    // where it is.
    final at = camera.project(pose.centre, pose.lift);
    final across = scale * camera.scaleAt(pose.centre, pose.lift);
    final held = Matrix4.translationValues(at.dx, at.dy, 0);
    if (turning) {
      final away = _eyeAway * size.longestSide * across;
      held.multiply(Matrix4.identity()..setEntry(3, 2, -1 / away));
    }
    held.rotateZ(pose.tilt);
    if (turning) turnOver(held);
    held
      ..multiply(Matrix4.diagonal3Values(across, across, across))
      ..multiply(toMiddle);
    seen = _between(seen, held, pose.facing, size);
  }

  if (pose.sunk > 0) {
    // The lower edge of a card in a draw pile is out of sight. That is on the right
    // of its back, and on the left of its face.
    final hidden = pose.sunk / scale;
    final rightIsLower = sin(turn * pose.over.dx) > 0;
    child = ClipRect(
      clipper: _Out(
        left: rightIsLower ? null : hidden,
        right: rightIsLower ? hidden : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
  final opacity = pose.opacity.clamp(0.0, 1.0);
  return _placed(
    key,
    seen,
    size,
    opacity < 1 ? Opacity(opacity: opacity, child: child) : child,
  );
}

/// The shadow of such a thing on what is right under it: off to the side that the light
/// does not come from, and further off the higher the thing is. If it is held up, that
/// is right behind it, and flat on the screen as well.
///
/// There can be only a part of it, if the rest falls on something else ([strength]).
Widget shadowOf({
  required Object key,
  required Camera camera,
  required Pose pose,
  required Size size,
  required double thickness,
  required bool round,
  double roundness = 0,
  double strength = 1,
}) {
  final above = max(0.0, pose.lift - pose.ground);
  final reach = above + thickness * pose.scale;
  // It is narrower while the thing turns over.
  final narrowed = _isTurning(pose)
      ? max(0.05, cos(pi * pose.turned).abs())
      : 1.0;
  final sideways = pose.over.dy == 0;
  final shape = Matrix4.diagonal3Values(
    sideways ? narrowed : 1,
    sideways ? 1 : narrowed,
    1,
  )..multiply(_toMiddle(size));

  final Matrix4 where;
  final double scale;
  if (pose.facing > 0) {
    final near = camera.scaleAt(pose.centre, pose.lift);
    final at =
        camera.project(pose.centre, pose.lift) + lightSlant * (reach * near);
    scale = pose.scale * near;
    where = Matrix4.translationValues(at.dx, at.dy, 0);
  } else {
    final at = pose.centre + lightSlant * reach;
    scale = pose.scale;
    where = camera.matrix.multiplied(
      Matrix4.translationValues(at.dx, at.dy, pose.ground),
    );
  }
  where
    ..rotateZ(pose.tilt)
    ..multiply(Matrix4.diagonal3Values(scale, scale, 1))
    ..multiply(shape);
  return _placed(
    (key, 'shadow'),
    where,
    size,
    CastShadow(
      round: round,
      roundness: roundness,
      blur: (0.5 + reach * 0.28) / pose.scale,
      darkness:
          Shade.darkness *
          (1 - above * 0.01).clamp(0.4, 1.0) *
          pose.opacity.clamp(0.0, 1.0) *
          strength,
    ),
  );
}

bool _isTurning(Pose pose) => pose.turned > 0.001 && pose.turned < 0.999;

Matrix4 _toMiddle(Size size) =>
    Matrix4.translationValues(-size.width / 2, -size.height / 2, 0);

Widget _placed(Object key, Matrix4 where, Size size, Widget child) =>
    Positioned(
      key: ValueKey(key),
      left: 0,
      top: 0,
      width: size.width,
      height: size.height,
      child: Transform(transform: where, child: child),
    );

/// Something that lies flat on the table or so [high] over it, and is measured from its
/// far left corner.
Widget _onTable(Object key, Camera camera, Widget child, {double high = 0}) =>
    _placed(
      key,
      camera.matrix.multiplied(Matrix4.translationValues(0, 0, high)),
      const Size.square(1),
      child,
    );

/// All of something but a strip along one side of it, [left] or [right]. It can go on
/// beyond its room on the others, as the sides of a card do.
class _Out extends CustomClipper<Rect> {
  const _Out({this.left, this.right});

  final double? left;
  final double? right;

  static const double _far = 200;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    left ?? -_far,
    -_far,
    size.width - (right ?? -_far),
    size.height + _far,
  );

  @override
  bool shouldReclip(_Out old) => old.left != left || old.right != right;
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
/// a single picture of all that [things] has from [solid] and [shadowOf]. It is only
/// made again when [of], which is all that it goes by, is no longer the same.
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

/// The part of the screen in which one of those is seen.
Rect _seen(Widget drawn) {
  final Positioned(:width!, :height!, :child) = drawn as Positioned;
  final Transform(:transform, child: thing) = child as Transform;
  final size = Size(width, height);
  return MatrixUtils.transformRect(transform, switch (thing) {
    // A shadow goes on for some way beyond its outline. That is also enough for
    // the sides of the thing itself, down to the edge that it stands on.
    CastShadow() => thing.reach(size),
    Shades() => thing.reach,
    TokenPiece(lean: _?) => Rect.fromLTRB(
      Look.vesselReach.left * width,
      Look.vesselReach.top * width,
      Look.vesselReach.right * width,
      Look.vesselReach.bottom * width,
    ),
    // The top of a chip, or its side, which is not as far below that as it is wide.
    TokenPiece() => (Offset.zero & size).inflate(width * 0.2),
    _ => Offset.zero & size,
  });
}

/// Which of the loose pieces a layer draws.
enum PieceGroup {
  /// The cards and the tiles, which lie flat on the table. What the lights in the tokens
  /// throw on it is under those.
  onTable,

  /// The tokens in the supply, which stand there.
  supply,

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
/// tile, and one for each pile or cluster of tokens. Those on show lie over the
/// table once it has been dimmed, and cards off a deck can be moved by a finger
/// there. Those on their way are redrawn at every tick of the clock, and always
/// on top: whatever is in the air passes over what lies still. Their shadows on the
/// table are not here but in [AirShades].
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

  /// What a layer listens to that does not go by the clock.
  static final Listenable _nothing = Listenable.merge(const []);

  @override
  Widget build(BuildContext context) {
    final lights = Pulsing.lightsOf(context);
    final look = lookOf(context);
    final goesByClock =
        _moving ||
        group == PieceGroup.onShow ||
        group == PieceGroup.supply && hasLids(look) && motion.movesWild;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          // This is here whether the layer goes by the clock or not. If it came and
          // went, all the pieces would be made again each time, pictures and all,
          // which takes so long that whatever is on its way is held up.
          child: ListenableBuilder(
            listenable: goesByClock ? motion.ticks : _nothing,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: group == PieceGroup.supply
                  ? _supply(look, lights)
                  : _pieces(look, lights),
            ),
          ),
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
          InPile() => PieceGroup.supply,
          _ => PieceGroup.onTable,
        };
  }

  int _byDepth(Sprite a, Sprite b) {
    final order = layout.depthOf(a.to).compareTo(layout.depthOf(b.to));
    return order != 0 ? order : a.serial.compareTo(b.serial);
  }

  // ---- the tokens in the supply

  /// Those that are there, by their kind: the kinds that are behind others first, and
  /// of each kind the lower ones first.
  Map<int, List<Sprite>> _inSupply() {
    final now = motion.now;
    final there = [
      for (final sprite in motion.sprites)
        if (sprite.to is InPile && !sprite.isTravelling(now)) sprite,
    ]..sort(_byDepth);
    final kinds = <int, List<Sprite>>{};
    for (final sprite in there) {
      (kinds[sprite.id] ??= []).add(sprite);
    }
    return kinds;
  }

  Pose _poseAtRest(Sprite sprite) => layout.poseOf(sprite.to, sprite.type);

  /// The supply: the shadows on the table first, as that is under all that stands
  /// there, and then all of each kind. There is a picture of either, and that stays as
  /// long as there are as many, and as open.
  List<Widget> _supply(Look look, Lights? lights) {
    final kinds = _inSupply();
    Object asTheyAre(List<Sprite> tokens) => (
      look,
      layout,
      [for (final token in tokens) opennessOf(look, motion, token)].join(' '),
    );
    // The light in the top one of a pile may go up and down. That one is in no picture
    // then.
    final varies = lights != null && lights.vary;
    return [
      for (final MapEntry(key: kind, value: tokens) in kinds.entries)
        lying(
          key: (kind, 'shadow'),
          of: asTheyAre(tokens),
          things: () => [
            _onTable('shadow', layout.camera, _shadesOnTable(look, tokens)),
          ],
        ),
      for (final MapEntry(key: kind, value: tokens) in kinds.entries) ...[
        if (tokens.length > 1 || !varies)
          lying(
            key: kind,
            of: (asTheyAre(tokens), varies),
            things: () => _stood(look, tokens, topToo: !varies),
          ),
        if (varies) _token(look, tokens.last, _poseAtRest(tokens.last)),
      ],
    ];
  }

  /// The shadow of a pile of chips is that of one solid thing. Of vessels each has its
  /// own, and those of all of a kind are as dark as that of one where they meet.
  Shades _shadesOnTable(Look look, List<Sprite> tokens) => Shades(
    layout.clusters.piled
        ? [
            (
              shade: Shade.round(tokens.length * Clusters.chip),
              at: _poseAtRest(tokens.first).centre,
              above: 0,
            ),
          ]
        : [
            for (final token in tokens)
              _casterOf(
                look,
                token,
                above:
                    _poseAtRest(token).ground / _acrossFoot(look, tokens.first),
              ),
          ],
    unit: _acrossFoot(look, tokens.first),
  );

  /// How wide a token is seen to be where it stands, if that is so far above the table.
  double _acrossFoot(Look look, Sprite token, [double lift = 0]) =>
      layout.token * footSize(look, layout, token.id, lift);

  Caster _casterOf(Look look, Sprite token, {double above = 0}) => (
    shade: look.tokenShade(
      resourceOf(token.id),
      open: opennessOf(look, motion, token),
    ),
    at: footOf(look, layout, token.id, _poseAtRest(token)),
    above: above,
  );

  /// All the tokens of a kind that lie in a pile or stand in a cluster, with or without
  /// the last of them. What stands on others throws its shadow on what those hold.
  List<Widget> _stood(Look look, List<Sprite> tokens, {required bool topToo}) {
    if (layout.clusters.piled) {
      return [
        for (final token in tokens)
          if (topToo || token != tokens.last)
            _token(
              look,
              token,
              _poseAtRest(token),
              covered: token != tokens.last,
            ),
      ];
    }
    // One layer on another, each of them with the shadows of all that is higher.
    final layers = <double, List<Sprite>>{};
    for (final token in tokens) {
      (layers[_poseAtRest(token).ground] ??= []).add(token);
    }
    final grounds = layers.keys.toList()..sort();
    return [
      for (final (i, ground) in grounds.indexed) ...[
        if (i > 0)
          _onTable(
            ('shadow on others', i),
            layout.camera,
            high: ground,
            Shades(
              [
                for (final higher in grounds.skip(i))
                  for (final token in layers[higher]!)
                    _casterOf(
                      look,
                      token,
                      above:
                          (higher - ground) / _acrossFoot(look, token, ground),
                    ),
              ],
              unit: _acrossFoot(look, tokens.first, ground),
              on: _insideOf(look, layers[grounds[i - 1]]!),
            ),
          ),
        for (final token in layers[ground]!)
          _token(look, token, _poseAtRest(token)),
      ],
    ];
  }

  /// Within the rims of some vessels, as seen from straight above.
  Path _insideOf(Look look, List<Sprite> tokens) {
    const within = 0.9;
    final outline = look
        .vesselOutline(layout.tokenSize, resourceOf(tokens.first.id))
        .shift(-layout.tokenSize.center(Offset.zero))
        .transform(Matrix4.diagonal3Values(within, within, 1).storage);
    final all = Path();
    for (final token in tokens) {
      all.addPath(outline, _poseAtRest(token).centre);
    }
    return all;
  }

  // ---- everything else

  List<Widget> _pieces(Look look, Lights? lights) {
    final now = motion.now;
    final sprites = [
      for (final sprite in motion.sprites)
        if (_draws(sprite, now)) sprite,
    ];
    final poses = {
      for (final sprite in sprites)
        sprite: _moving
            ? layout.poseBetween(
                sprite.type,
                sprite.from,
                sprite.to,
                sprite.progress(now),
              )
            : _poseAtRest(sprite),
    };
    if (_moving) {
      // Whatever is higher passes over what is lower. The cards that wait for their turn
      // to be dealt are among these too: all of them in the one place at the front of
      // their deck, where the first to leave is before the others.
      sprites.sort((a, b) {
        var order = poses[a]!.lift.compareTo(poses[b]!.lift);
        if (order == 0) order = b.begin.compareTo(a.begin);
        return order != 0 ? order : a.serial.compareTo(b.serial);
      });
    } else {
      sprites.sort(_byDepth);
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
    // What stays as it is for a while is in a picture, one for each place. That is
    // all but the lights that go up and down, and what is on its way or moved by
    // a finger.
    bool varies(Sprite sprite) =>
        lights != null &&
        lights.vary &&
        (sprite.type != PieceType.card || lights.cards);
    Object? pictureOf(Sprite sprite) => switch (sprite.to) {
      _ when _moving || varies(sprite) => null,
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
            inAir: pictureOf(sprite) == null && !varies(sprite),
          )
        : sprite == piled.last
        ? _piece(look, sprite, poses[piled.first]!, cards: piled.length)
        : const [];
    return [
      // What a light throws on the table is under all the pieces, so that none of
      // them takes on the colour of another. In a pile of tokens only that of the top
      // one is seen.
      if (look.hasLights) ...[
        if (group == PieceGroup.onTable)
          for (final tokens in _inSupply().values)
            _light(tokens.last, _poseAtRest(tokens.last)),
        for (final sprite in sprites)
          if (sprite.type == PieceType.token) _light(sprite, poses[sprite]!),
      ],
      for (final MapEntry(key: place, value: there) in pictures.entries)
        if (place is Sprite)
          ...drawn(place)
        else
          lying(
            key: place,
            of: (
              look,
              layout,
              [
                for (final piece in there)
                  (piece.serial, opennessOf(look, motion, piece)),
              ].join(' '),
            ),
            things: () => [for (final piece in there) ...drawn(piece)],
          ),
    ];
  }

  Widget _light(Sprite token, Pose pose) => solid(
    key: (token.serial, 'light'),
    camera: layout.camera,
    pose: pose,
    size: layout.tokenSize,
    thickness: layout.tokenThickness,
    child: TokenLight(kind: token.id, loose: token.to is! InPile),
  );

  Widget _token(Look look, Sprite token, Pose pose, {bool covered = false}) {
    final stature = look.statureOf(resourceOf(token.id));
    return solid(
      key: token.serial,
      camera: layout.camera,
      pose: pose,
      size: layout.tokenSize,
      // A vessel is drawn at the level of its rim.
      thickness: stature == null
          ? layout.tokenThickness
          : stature.rim * layout.token,
      child: TokenPiece(
        kind: token.id,
        thickness: layout.tokenThickness,
        lean: stature == null ? null : layout.leanOf(token.id),
        open: opennessOf(look, motion, token),
        covered: covered,
        loose: token.to is! InPile,
      ),
    );
  }

  /// A piece with its shadow, or a pile of [cards] with that one on top. One that is
  /// [inAir] has a new place all the time, but is not built again for that.
  List<Widget> _piece(
    Look look,
    Sprite sprite,
    Pose pose, {
    int cards = 1,
    bool inAir = false,
  }) {
    final isToken = sprite.type == PieceType.token;
    final stands = isToken && !layout.clusters.piled;
    // For as long as it is over the table, the shadow of what is on its way is there.
    final strength =
        outOfPile(layout, pose) *
        (_moving ? flatness(sprite, motion.now, stands: stands) : 1);
    List<Widget> flat({
      required Size size,
      required double thickness,
      bool round = false,
      double roundness = 0,
      required Widget thing,
    }) => [
      if (strength > 0.01)
        shadowOf(
          key: sprite.serial,
          camera: layout.camera,
          pose: pose,
          size: size,
          thickness: thickness,
          round: round,
          roundness: roundness,
          strength: strength,
        ),
      thing,
    ];
    switch (sprite.type) {
      case PieceType.card:
        final card = data.card(sprite.id);
        // The face of a card lying face down is not drawn at all.
        final face = showsFace(layout.camera, pose) ? card : null;
        final thickness = layout.deckThickness(cards);
        final heldUp = isHeldUp(sprite.from, sprite.to);
        final asInPile = face == null ? _asInPile(sprite, pose) : 0.0;
        final out = ((1 - pose.sunk / layout.card.width) * 16).round() / 16;
        return flat(
          size: layout.card,
          thickness: thickness,
          roundness: CardPiece.roundness,
          thing: solid(
            key: sprite.serial,
            camera: layout.camera,
            pose: pose,
            size: layout.card,
            thickness: thickness,
            child: Lasting(
              of: (face, thickness, sprite.light, heldUp, inAir, asInPile, out),
              builder: () => CardPiece(
                card: face,
                tier: card.tier,
                thickness: thickness,
                light: sprite.light,
                heldUp: heldUp,
                inAir: inAir,
                asInPile: asInPile,
                out: out,
              ),
            ),
          ),
        );
      case PieceType.token:
        final token = _token(look, sprite, pose);
        if (!stands) {
          return flat(
            size: layout.tokenSize,
            thickness: layout.tokenThickness,
            round: true,
            thing: token,
          );
        }
        return [
          if (strength > 0.01) _shadeOf(look, sprite, pose, strength),
          token,
        ];
      case PieceType.patron:
        return flat(
          size: layout.patronSize,
          thickness: layout.patronThickness,
          roundness: TilePiece.roundness,
          thing: solid(
            key: sprite.serial,
            camera: layout.camera,
            pose: pose,
            size: layout.patronSize,
            thickness: layout.patronThickness,
            child: Lasting(
              of: (layout, inAir),
              builder: () => TilePiece(
                patron: data.patron(sprite.id),
                thickness: layout.patronThickness,
                inAir: inAir,
              ),
            ),
          ),
        );
    }
  }

  /// That of a vessel in no cluster. If it is staged it stands on what is there. If it is
  /// on its way to a hand, or from one, the shadow is behind it as far as it is there.
  Widget _shadeOf(Look look, Sprite token, Pose pose, double strength) {
    final (:shade, :at, above: _) = _casterOf(look, token);
    if (!_moving) {
      return _onTable(
        (token.serial, 'shadow'),
        layout.camera,
        Shades([(shade: shade, at: at, above: 0)], unit: _across(pose)),
      );
    }
    final camera = layout.camera;
    final near = camera.scaleAt(pose.centre, pose.lift);
    final foot = footUnder(look, layout, token.id) * (pose.scale * near);
    return _placed(
      (token.serial, 'shadow'),
      Matrix4.identity(),
      const Size.square(1),
      Shades(
        [
          (
            shade: shade,
            at: camera.project(pose.centre, pose.lift) + foot,
            above: max(0, pose.lift - pose.ground) / _across(pose),
          ),
        ],
        unit: _across(pose) * near,
        strength: strength * pose.opacity.clamp(0.0, 1.0),
        feet: false,
      ),
    );
  }

  double _across(Pose pose) => layout.token * pose.scale;

  /// How much a card that is seen from behind looks as it does in its draw pile
  /// ([Look.deckFace]). That is only for one that comes from there or goes back, and it is
  /// not to be another picture at every moment.
  static double _asInPile(Sprite sprite, Pose pose) {
    final isOfPile = [
      sprite.from,
      sprite.to,
    ].any((place) => place is OnDeck || place is OffDeck);
    if (!isOfPile || !pose.isOnEdge) return 0;
    final off = min(1.0, (pose.turned - 0.5).abs() / 0.3);
    return ((1 - off * off * (3 - 2 * off)) * 6).round() / 6;
  }
}
