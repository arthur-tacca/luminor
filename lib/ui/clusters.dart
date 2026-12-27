import 'dart:math';
import 'dart:ui';

import '../game/game.dart';
import 'arrangement.dart';
import 'camera.dart';

/// How high a token is that is no chip but a vessel, in widths of a token: up to its
/// rim, up to where the next one stands if there is one on it, and in all, with
/// whatever is open.
typedef Stature = ({double rim, double step, double top});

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
}

/// Where on the table the clusters of tokens are.
enum ClusterPlace {
  /// To the right of the market.
  beside,

  /// Under the market, between that and the viewer.
  under,
}

/// How the tokens stand on the table in a look where they are vessels, and no chips
/// that lie on one another: each kind in a neat stack of its own, which is never more
/// than two high. Everything here is in widths of a token.
///
/// The clusters are in ranks, one rank behind another, with as many of them in
/// each. What stands up is seen further off than it is, the more the higher, so how
/// far apart the ranks have to be goes by the [Camera].
class Clusters {
  Clusters._(this.place, this.abreast, List<Cluster> alone)
    : ranks = tokenKinds ~/ abreast,
      high = alone.map((cluster) => cluster.high).reduce(max) {
    // Every column is as wide as the widest in it, and every rank as deep as the
    // deepest.
    double most(double Function(Rect foot) of, bool Function(int kind) where) =>
        alone
            .where((cluster) => where(cluster.kind))
            .map((cluster) => of(cluster.foot))
            .reduce(max);
    deep = [
      for (var rank = 0; rank < ranks; rank++)
        most((foot) => foot.height, (kind) => kind ~/ abreast == rank),
    ];
    var right = -between;
    final columns = [
      for (var column = 0; column < abreast; column++)
        (
          left: right += between,
          right: right += most(
            (foot) => foot.width,
            (kind) => kind % abreast == column,
          ),
        ),
    ];
    wide = right;
    kinds = [
      for (final cluster in alone)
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

  /// All the ways to set them out if there are as many of them as in that [setup],
  /// and they are so high. The wild ones have no shape that is the same everywhere, so
  /// it has to be said how they stand. It goes by the screen which way is the best.
  static List<Clusters> ways(
    Setup setup, {
    required Stature coloured,
    required Stature wild,
    required Footing wildFooting,
  }) {
    final alone = [
      for (var kind = 0; kind < tokenKinds; kind++)
        kind == wildKind
            ? Cluster._(kind, setup.wildTokens, wild, wildFooting)
            : Cluster._(
                kind,
                setup.tokensPerResource,
                coloured,
                Cluster._shapes[kind],
              ),
    ];
    return [
      for (final abreast in const [1, 2])
        Clusters._(ClusterPlace.beside, abreast, alone),
      for (final abreast in const [2, 3, 6])
        Clusters._(ClusterPlace.under, abreast, alone),
    ];
  }

  /// The space between two that are side by side, with room for the number of tokens.
  /// And the least that there is between what is seen of a rank and the feet of the
  /// one behind it.
  static const double between = 0.32;
  static const double apart = 0.1;

  final ClusterPlace place;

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

  /// How far down its rank whatever is highest there begins, and how high that is.
  late final List<List<(double, double)>> _tops = [
    for (var rank = 0; rank < ranks; rank++)
      _highest([
        for (final cluster in kinds.skip(rank * abreast).take(abreast))
          for (final (:at, :lift) in cluster.spots)
            (at.dy - cluster.footing.far, lift + cluster.stature.top),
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

/// Where a token of a cluster stands, and how high what it stands on is.
typedef Spot = ({Offset at, double lift});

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
    final above = switch (count - foot.length) {
      <= 0 => const <Offset>[],
      // One goes on all of them if it is as low as a wild one. Any other would hide
      // what is behind it there.
      1 when kind == wildKind => [(near + right) / 2],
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
        for (final at in foot) (at: at, lift: 0.0),
        for (final at in above) (at: at, lift: stature.step),
      ],
      all,
      all,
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
      [for (final (:at, :lift) in spots) (at: at + by, lift: lift)],
      foot.shift(by),
      room,
    );
  }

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

  /// The part of the table that they stand on, and the room that they have there in
  /// their rank.
  final Rect foot;
  final Rect room;

  /// How far each of them reaches from its middle.
  Rect get reach => footing.reach;

  /// How high all of them are.
  double get high => spots.map((spot) => spot.lift + stature.top).reduce(max);

  /// Where the number of them is: at the left, before the first of them.
  Offset get label => foot.topLeft + Offset(-0.13, foot.height * 0.42);
}
