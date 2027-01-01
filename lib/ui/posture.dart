import 'dart:math';
import 'dart:ui';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'camera.dart';
import 'looks/look.dart';
import 'motion.dart';

// How a piece is held and where it stands at some moment. That is for whatever draws
// the piece and for what draws its shadow, so that the two agree.

/// Whether what is seen of a card is its face, and not its back. One that is turning
/// over is not half way for the eye when it is half way for the table: that looks at the
/// draw piles, which are far to the left, from the right of them.
bool showsFace(Camera camera, Pose pose) {
  if (!pose.isOnEdge) return pose.turned <= 0;
  final angle = pi * pose.turned;
  final lean = camera.leanAt(pose.centre) * (1 - pose.facing);
  final towards = pose.over.dx * lean.dx + pose.over.dy * lean.dy;
  return cos(angle) > sin(angle) * towards;
}

/// How much of a card is out of the draw pile that it comes from or goes into, from 0 to
/// 1. Whatever is not in one is all out.
double outOfPile(BoardLayout layout, Pose pose) =>
    (1 - pose.sunk / (layout.card.width - layout.deckHigh)).clamp(0, 1);

/// How far a piece on its way has left the table for what is flat on the screen, or how
/// far it still belongs to that: the hands, and whatever is held up over the dimmed table.
/// Its shadow no longer falls on the table then, but on what is right behind it.
///
/// What is staged is no higher than the table. A vessel [stands] there as it did on the
/// table. Anything else has its shadow right behind it there, and that takes the place of
/// the other one just before it is down, or just after it has gone up.
double flatness(Sprite sprite, Duration now, {required bool stands}) {
  final t = sprite.progress(now);
  final flat = lerpDouble(_flat(sprite.from), _flat(sprite.to), _ease(t))!;
  if (stands) return flat;
  const last = 0.15;
  return [
    flat,
    if (_isStaged(sprite.to)) (t - 1 + last) / last,
    if (_isStaged(sprite.from)) 1 - t / last,
  ].reduce(max);
}

double _flat(Place place) => switch (place) {
  InHand() || OnShow() || OnScores() || OffDeck() => 1,
  Midway(:final from, :final to, :final progress) => lerpDouble(
    _flat(from),
    _flat(to),
    progress,
  )!,
  _ => 0,
};

bool _isStaged(Place place) =>
    place is OnStage || place is AmongStaged || place is WithStaged;

/// Whether a card that is on its way [from] one place [to] another, or already there, is
/// over the dimmed table or will be. Into a hand or a deck it goes as it was before.
bool isHeldUp(Place from, Place to) =>
    _isShown(to) || to is! OnStage && to is! InMarket && _isShown(from);

bool _isShown(Place place) => switch (place) {
  OnShow() || OnScores() || OffDeck() => true,
  Midway(:final from, :final to) => isHeldUp(from, to),
  _ => false,
};

double _ease(double t) => t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2;

/// How far open a token is, if it is one of those that can be shut. That is in fifths, as
/// not every moment of it is to be another picture.
double opennessOf(Look look, Motion motion, Sprite sprite) =>
    sprite.id == wildKind && hasLids(look)
    ? (motion.openness(sprite) * 5).round() / 5
    : 1;

/// Whether the wild tokens of a look can be shut.
bool hasLids(Look look) => switch (look.statureOf(null)) {
  null => false,
  (:final rim, step: _, :final top) => top > rim,
};

/// Null for the wild tokens.
Resource? resourceOf(int kind) =>
    kind == wildKind ? null : Resource.values[kind];

/// The point of the table that a token of some kind stands on, or is over, in a [pose]:
/// where its foot is drawn.
///
/// A vessel is drawn by the middle of its rim. That is right over its foot as long as it
/// is on the table, but for what its picture is made from a little beside where it is seen
/// from ([Look.vesselLean]). One that is flat on the screen is drawn as it is there, and
/// so its foot is seen some way under its rim.
Offset footOf(Look look, BoardLayout layout, int kind, Pose pose) {
  final (:high, :drawn) = _footing(look, layout, kind);
  final camera = layout.camera;
  final lean = (pose.centre - camera.under) / (camera.high - pose.lift);
  final onTable =
      pose.centre +
      (lean - drawn) *
          (high * pose.scale * footSize(look, layout, kind, pose.lift));
  if (pose.facing == 0) return onTable;
  final held = -drawn * high;
  final across = pose.scale * camera.scaleAt(pose.centre);
  final seen = camera.project(pose.centre) + held * across;
  return Offset.lerp(onTable, camera.unproject(seen), pose.facing)!;
}

/// Where the foot of a token is seen from the middle of its rim, if that is held up flat
/// on the screen, as large as on the table.
Offset footUnder(Look look, BoardLayout layout, int kind) {
  final (:high, :drawn) = _footing(look, layout, kind);
  return -drawn * high;
}

/// How much larger the foot of a vessel is seen than it is, if that is so far above the
/// table: its picture is painted at the level of its rim, which is nearer to the eye.
double footSize(Look look, BoardLayout layout, int kind, [double lift = 0]) {
  final eye = layout.camera.high - lift;
  return eye / (eye - _footing(look, layout, kind).high);
}

/// How high the rim of a vessel is, and from where its picture was made.
({double high, Offset drawn}) _footing(
  Look look,
  BoardLayout layout,
  int kind,
) {
  final resource = resourceOf(kind);
  final stature = look.statureOf(resource);
  if (stature == null) return (high: 0, drawn: Offset.zero);
  return (
    high: stature.rim * layout.token,
    drawn: look.vesselLean(resource, layout.leanOf(kind)),
  );
}
