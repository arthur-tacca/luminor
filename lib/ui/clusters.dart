import 'dart:math';
import 'dart:ui';

import '../game/game.dart';
import 'arrangement.dart';
import 'camera.dart';

/// How high a token is, in widths of a token: up to its rim, up to where the next one
/// stands if there is one on it, and in all, with whatever is open.
typedef Stature = ({double rim, double step, double top});

/// How much more is seen of a token than there would be of a disc as wide, beyond that
/// and before it, in widths of a token.
typedef Seen = ({double beyond, double before});

/// How much of the table tokens of some shape take when they stand side by side, in
/// widths of a token.
class Footing {
  const Footing({
    required this.reach,
    required this.beside,
    required this.behind,
    required this.before,
    this.lid,
  });

  /// That of anything round.
  static const Footing round = Footing(
    reach: Rect.fromLTRB(-0.5, -0.5, 0.5, 0.5),
    beside: 1.0,
    behind: 1.0,
    before: Offset(0.5, 1.0),
  );

  /// How far one of them reaches from its middle.
  final Rect reach;

  /// How far apart two of them have to be, side by side and one behind the other.
  final double beside;
  final double behind;

  /// Where one stands clear of two that are behind it, and yet on two that are
  /// straight before those.
  final Offset before;

  /// How far behind its middle the lid is of one that is open, if they have any.
  final double? lid;

  /// How far behind its middle there is anything of one as high as it is.
  double get far => lid ?? -reach.top;

  /// The same with so much [more] between any two of them.
  Footing looser(double more) => Footing(
    reach: reach,
    beside: beside + more,
    behind: behind + more,
    before: before + Offset(more / 2, more),
    lid: lid,
  );
}

/// Where on the table the clusters of tokens are.
enum ClusterPlace {
  /// To the right of the market.
  beside,

  /// Under the market, between that and the viewer.
  under,
}

/// How the tokens stand on the table, each kind in a place of its own. Chips lie on one
/// another in a pile. Vessels are in a neat stack, which is never more than two high.
/// Everything here is in widths of a token.
///
/// The clusters are in ranks, one rank behind another, with as many of them in
/// each. What stands up is seen further off than it is, the more the higher, so how
/// far apart the ranks have to be goes by the [Camera].
class Clusters {
  Clusters._(
    this.place,
    this.abreast,
    this.piled,
    this._alone, {
    double more = 0,
  }) : ranks = tokenKinds ~/ abreast,
       high = _alone.map((cluster) => cluster.high).reduce(max) {
    // Every column is as wide as the widest in it, and every rank as deep as the
    // deepest.
    double most(double Function(Rect foot) of, bool Function(int kind) where) =>
        _alone
            .where((cluster) => where(cluster.kind))
            .map((cluster) => of(cluster.foot))
            .reduce(max);
    deep = [
      for (var rank = 0; rank < ranks; rank++)
        most((foot) => foot.height, (kind) => kind ~/ abreast == rank),
    ];
    var right = -between - more;
    final columns = [
      for (var column = 0; column < abreast; column++)
        (
          left: right += between + more,
          right: right += most(
            (foot) => foot.width,
            (kind) => kind % abreast == column,
          ),
        ),
    ];
    wide = right;
    kinds = [
      for (final cluster in _alone)
        cluster._in(
          Rect.fromLTRB(
            columns[cluster.kind % abreast].left,
            0,
            columns[cluster.kind % abreast].right,
            deep[cluster.kind ~/ abreast],
          ),
        ),
    ];
  }

  /// All the ways to set out vessels if there are as many of them as in that [setup],
  /// and they are so high. The wild ones have no shape that is the same everywhere, so
  /// it has to be said how they stand. Between any two of the others there can be so much
  /// more [space] than they need. It goes by the screen which way is the best.
  static List<Clusters> ways(
    Setup setup, {
    required Stature coloured,
    required Stature wild,
    required Footing wildFooting,
    double space = 0,
  }) => _ways(piled: false, [
    for (var kind = 0; kind < tokenKinds; kind++)
      kind == wildKind
          ? Cluster._(kind, setup.wildTokens, wild, wildFooting)
          : Cluster._(
              kind,
              setup.tokensPerResource,
              coloured,
              Cluster._shapes[kind].looser(space),
            ),
  ]);

  /// All the ways to set out piles of chips, as many as there are in that [setup].
  static List<Clusters> piles(Setup setup) => _ways(piled: true, [
    for (var kind = 0; kind < tokenKinds; kind++)
      Cluster._pile(
        kind,
        kind == wildKind ? setup.wildTokens : setup.tokensPerResource,
      ),
  ]);

  /// Of those that turn out to be equally good the first is taken.
  static List<Clusters> _ways(List<Cluster> alone, {required bool piled}) => [
    for (final abreast in const [1, 2])
      Clusters._(ClusterPlace.beside, abreast, piled, alone),
    for (final abreast in const [3, 2, 6])
      Clusters._(ClusterPlace.under, abreast, piled, alone),
  ];

  /// The same with that much [more] between any two that are side by side.
  Clusters looser(double more) =>
      Clusters._(place, abreast, piled, _alone, more: more);

  /// How thick a chip is.
  static const double chip = 0.09;

  /// The least space between two that are side by side, with room for the number of
  /// tokens. And the least that there is between what is seen of a rank and the feet of
  /// the one behind it.
  static const double between = 0.32;
  static const double apart = 0.1;

  final ClusterPlace place;

  /// Whether they are chips, which lie on one another in piles.
  final bool piled;

  /// How many there are side by side in a rank, and how wide that is.
  final int abreast;
  late final double wide;

  /// How many ranks there are, and how deep each is where it stands, the far one
  /// first.
  final int ranks;
  late final List<double> deep;

  /// How high the highest of them is.
  final double high;

  /// One for each kind of token. Those of a rank follow one another from left to
  /// right.
  late final List<Cluster> kinds;

  /// Each of them by itself, before it had a place in its rank.
  final List<Cluster> _alone;

  /// How far down its rank whatever is highest there begins, and how high that is.
  late final List<List<(double, double)>> _tops = [
    for (var rank = 0; rank < ranks; rank++)
      _highest([
        for (final cluster in kinds.skip(rank * abreast).take(abreast))
          for (final (:at, :lift, :nearer) in cluster.spots)
            (at.dy - cluster.footing.far, lift - nearer + cluster.stature.top),
      ]),
  ];

  /// Those of so many [tops] that can be seen beyond all the others.
  static List<(double, double)> _highest(List<(double, double)> tops) => [
    for (final (i, (edge, high)) in tops.indexed)
      if (!tops.indexed.any((other) {
        final (j, (far, higher)) = other;
        final same = far == edge && higher == high;
        return same ? j < i : far <= edge && higher >= high;
      }))
        (edge, high),
  ];

  /// Where each rank begins on a table that is seen by [camera], and after those
  /// where the last ends, if the tokens are [token] wide. Nothing of the first is
  /// seen any further off than [from], and there is [apart] between any two.
  List<double> ranksFrom(
    double from,
    Camera camera, {
    required double token,
    required double apart,
  }) {
    final places = <double>[];
    var seen = from;
    for (var rank = 0; rank < ranks; rank++) {
      final place = _rankFrom(seen, rank, camera, token);
      places.add(place);
      seen = place + deep[rank] * token + apart;
    }
    return places..add(seen - apart);
  }

  /// Only where the last of them ends, with the least there is between them.
  double endFrom(double from, Camera camera, double token) {
    var seen = from;
    for (var rank = 0; rank < ranks; rank++) {
      final place = _rankFrom(seen, rank, camera, token);
      seen = place + (deep[rank] + apart) * token;
    }
    return seen - apart * token;
  }

  /// Where a rank begins if nothing of it is to be [seen] any further off.
  double _rankFrom(double seen, int rank, Camera camera, double token) {
    // How much nearer something has to be for that, for each unit that it is high.
    final lean = (camera.under.dy - seen) / camera.high;
    var least = double.negativeInfinity;
    for (final (edge, high) in _tops[rank]) {
      least = max(least, lean * high - edge);
    }
    return seen + least * token;
  }

  /// How far the highest of them is seen to lean out beyond its foot, if that is at
  /// [edge] on either side of the table.
  double overhang(double edge, Camera camera, double token) =>
      (camera.topOf(Offset(edge, 0), high * token).dx - edge).abs();
}

/// Where a token of a cluster stands, and how high what it stands on is. It is so much
/// [nearer] to the eye than that for each unit that it is seen to lean
/// ([Cluster.standing]).
typedef Spot = ({Offset at, double lift, double nearer});

/// How the tokens of one kind stand: by themselves, or from the far left corner of
/// their rank.
class Cluster {
  /// So many of a [kind]: two behind, up to two before them, and what there is more
  /// of them on those. Nothing is ever inside anything else.
  factory Cluster._(int kind, int count, Stature stature, Footing footing) {
    final Footing(:reach, :beside, :behind, :before) = footing;
    final right = Offset(beside, 0);
    final near = Offset(0, behind);
    final back = [Offset.zero, right];
    final four = [...back, near, near + right];
    final foot = count < 5 ? [...back, before] : four;
    // One by itself is in the middle of all the others, but for the fifth of anything that
    // is not wild. That stands on the two at the back.
    final central =
        count - foot.length == 1 && (foot.length == 3 || kind == wildKind);
    final above = switch (count - foot.length) {
      <= 0 => const <Offset>[],
      1 when central => [foot.reduce((a, b) => a + b) / foot.length.toDouble()],
      1 => [right / 2],
      2 => back,
      3 => [...back, before],
      _ => four,
    };
    final all = foot.map(reach.shift).reduce((a, b) => a.expandToInclude(b));
    return Cluster._at(
      kind,
      stature,
      footing,
      [
        for (final at in foot) (at: at, lift: 0.0, nearer: 0.0),
        for (final at in above)
          (
            at: at,
            lift: stature.step,
            nearer: central ? stature.step * _madeUp : 0.0,
          ),
      ],
      all,
      all,
    );
  }

  /// So many chips of a [kind], each on the one below. The piles are not quite in line.
  factory Cluster._pile(int kind, int count) {
    const stature = (
      rim: Clusters.chip,
      step: Clusters.chip,
      top: Clusters.chip,
    );
    const footing = Footing.round;
    return Cluster._at(
      kind,
      stature,
      footing,
      [
        for (var level = 0; level < count; level++)
          (
            at: Offset((kind * 3 % 5 - 2) * 0.012, 0),
            lift: level * stature.step,
            nearer: 0,
          ),
      ],
      footing.reach,
      footing.reach,
    );
  }

  Cluster._at(
    this.kind,
    this.stature,
    this.footing,
    this.spots,
    this.foot,
    this.room,
  );

  /// The same in the middle of that [room].
  Cluster _in(Rect room) {
    final by = room.center - foot.center;
    return Cluster._at(
      kind,
      stature,
      footing,
      [
        for (final (:at, :lift, :nearer) in spots)
          (at: at + by, lift: lift, nearer: nearer),
      ],
      foot.shift(by),
      room,
    );
  }

  /// Whatever is higher is seen further off than it is, and further out. So one that stood
  /// right in the middle of the others would look as if it were on those at the back. It
  /// makes up for that much of it by standing nearer. With all of it, it would hide the
  /// one before it.
  static const double _madeUp = 0.75;

  /// How each of the shapes stands that the resources have.
  static const List<Footing> _shapes = [
    Footing(
      reach: Rect.fromLTRB(-0.56, -0.56, 0.46, 0.45),
      beside: 1.04,
      behind: 1.03,
      before: Offset(0.52, 0.93),
    ),
    Footing(
      reach: Rect.fromLTRB(-0.53, -0.41, 0.53, 0.41),
      beside: 1.07,
      behind: 0.84,
      before: Offset(0.5, 0.83),
    ),
    Footing(
      reach: Rect.fromLTRB(-0.54, -0.44, 0.54, 0.44),
      beside: 1.09,
      behind: 0.79,
      before: Offset(0.6, 0.87),
    ),
    Footing(
      reach: Rect.fromLTRB(-0.5, -0.5, 0.5, 0.5),
      beside: 0.98,
      behind: 0.98,
      before: Offset(0.44, 0.94),
    ),
    Footing(
      reach: Rect.fromLTRB(-0.55, -0.44, 0.55, 0.44),
      beside: 1.05,
      behind: 0.69,
      before: Offset(0.57, 0.85),
    ),
  ];

  final int kind;
  final Stature stature;
  final Footing footing;

  /// Where each of them is. The first ones stand on the table, and the last is the
  /// first to be taken, so that none is ever taken from under another.
  final List<Spot> spots;

  /// Where the one in a spot stands if a point there is seen so far from what is one unit
  /// under it ([Camera.leanAt]).
  static Offset standing(Spot spot, Offset lean) =>
      spot.at - lean * spot.nearer;

  /// The part of the table that they stand on, and the room that they have there in
  /// their rank.
  final Rect foot;
  final Rect room;

  /// How far each of them reaches from its middle.
  Rect get reach => footing.reach;

  /// How much more is seen of one of them if a point of it is seen so far from what is
  /// one unit under it: whatever is higher than its rim, and its side. A lid that is open
  /// may go on beyond the room that a disc has as well. A chip is held up with no side to
  /// be seen.
  Seen seenFrom(Offset lean) {
    if (stature.rim <= Clusters.chip) return (beyond: 0, before: 0);
    final aslant = lean.dy.abs();
    final lid = max(0.0, (footing.lid ?? 0) - 0.5);
    return (
      beyond: lid + (stature.top - stature.rim) * aslant,
      before: stature.rim * aslant,
    );
  }

  /// How high all of them are.
  double get high => spots.map((spot) => spot.lift + stature.top).reduce(max);

  /// Where the number of them is: at the left, before the first of them.
  Offset get label => foot.topLeft + Offset(-0.13, foot.height * 0.42);
}
