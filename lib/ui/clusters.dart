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

/// How tokens of some shape stand side by side, as close together as they can, in widths of
/// a token.
class Footing {
  const Footing({
    required this.reach,
    required this.three,
    required this.four,
    this.lid,
  });

  /// That of anything round.
  static const Footing round = Footing(
    reach: Rect.fromLTRB(-0.5, -0.5, 0.5, 0.5),
    three: [Offset.zero, Offset(1, 0), Offset(0.5, 0.87)],
    four: [Offset.zero, Offset(1, 0), Offset(0, 1), Offset(1, 1)],
  );

  /// How far one of them reaches from its middle.
  final Rect reach;

  /// Where three of them stand, and where four do: the two at the back first, and then
  /// what is before those. Of two that are side by side the left one is first.
  final List<Offset> three;
  final List<Offset> four;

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

/// How the tokens stand on the table, each kind in a place of its own. Chips lie on one
/// another in a pile. Vessels are in a neat stack ([Cluster]). Everything here is in
/// widths of a token.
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
    final space = (piled ? between : _betweenStacks) + more;
    var right = -space;
    final columns = [
      for (var column = 0; column < abreast; column++)
        (
          left: right += space,
          right: right += most(
            (foot) => foot.width,
            (kind) => kind % abreast == column,
          ),
        ),
    ];
    wide = right;
    kinds = [
      for (final cluster in _alone)
        (countedRight(cluster.kind) ? cluster._rightFirst : cluster)._in(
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
  /// it has to be said how they stand. It goes by the screen which way is the best.
  static List<Clusters> ways(
    Setup setup, {
    required Stature coloured,
    required Stature wild,
    required Footing wildFooting,
  }) => _ways(piled: false, [
    for (var kind = 0; kind < tokenKinds; kind++)
      kind == wildKind
          ? Cluster._(kind, setup.wildTokens, wild, wildFooting)
          : Cluster._(
              kind,
              setup.tokensPerResource,
              coloured,
              Cluster._shapes[kind],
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

  /// Between two stacks there is less than that, as the number of one can be over the
  /// other.
  static const double _betweenStacks = 0.2;

  /// How much further apart the ranks are where there is room to spare.
  static const double _loosened = 0.6;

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
        for (final cluster in _inRank(rank))
          for (final (:at, :lift, :nearer) in cluster.spots)
            (at.dy - cluster.footing.far, lift - nearer + cluster.stature.top),
      ]),
  ];

  /// How far anything of a rank is beyond where that begins, as the lid of one that is
  /// open may be.
  late final List<double> _beyond = [
    for (var rank = 0; rank < ranks; rank++)
      [
        for (final cluster in _inRank(rank))
          for (final spot in cluster.spots) cluster.footing.far - spot.at.dy,
      ].fold(0, max),
  ];

  Iterable<Cluster> _inRank(int rank) =>
      kinds.skip(rank * abreast).take(abreast);

  /// Whether the number of a [kind] is at the right of its stack and not at the left. That
  /// is so beside the market, where two are side by side: at the left it would be between
  /// the two, and could be the number of either.
  bool countedRight(int kind) =>
      !piled && place == ClusterPlace.beside && kind % abreast > 0;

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
  /// where the last ends, if the tokens are [token] wide. What is behind the first ends at
  /// [from], and there is [apart] between any two.
  ///
  /// Nothing of a rank is seen over what is behind it, unless they are to be [closer]
  /// than that. At 1 they are as close together as they can stand. What is behind the
  /// first is never hidden any further than [over].
  List<double> ranksFrom(
    double from,
    Camera camera, {
    required double token,
    required double apart,
    double closer = 0,
    double over = 0,
  }) {
    final places = <double>[];
    var end = from;
    for (var rank = 0; rank < ranks; rank++) {
      final standing = end + _beyond[rank] * token;
      final place = rank == 0
          ? max(standing, _rankFrom(end - over * closer, rank, camera, token))
          : lerpDouble(
              max(standing, _rankFrom(end, rank, camera, token)),
              standing,
              closer,
            )!;
      places.add(place);
      end = place + deep[rank] * token + apart;
    }
    return places..add(end - apart);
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

  /// Only where the last of them ends, with the least there is between them.
  double endFrom(
    double from,
    Camera camera,
    double token, {
    double closer = 0,
    double over = 0,
  }) => ranksFrom(
    from,
    camera,
    token: token,
    apart: apart * token,
    closer: closer,
    over: over,
  ).last;

  /// Where the ranks begin if they share out what there is on the table from [far] to
  /// [near], and how much there is between two of them. If all of them cannot be seen
  /// there, they are only as much closer as it takes, and no more than so much
  /// ([closest]).
  ({List<double> places, double apart}) spread(
    double far,
    double near,
    Camera camera, {
    required double token,
    double closest = 0,
    double over = 0,
  }) {
    final least = apart * token;
    List<double> from(double first, double more, double closer) => ranksFrom(
      first,
      camera,
      token: token,
      apart: least + more,
      closer: closer,
      over: over,
    );
    // They are as far from each other as there is room for, but not too far. Half as
    // much more is left before the first and after the last.
    double spare(double more, [double closer = 0]) =>
        near - more / 2 - from(far + more / 2, more, closer).last;
    // The most for which there is something to spare, if there is for nothing at all.
    double search(double most, double Function(double) spare) {
      if (spare(most) >= 0) return most;
      var (fits, tooMuch) = (0.0, most);
      while (tooMuch - fits > most / 200) {
        final tried = (fits + tooMuch) / 2;
        spare(tried) < 0 ? tooMuch = tried : fits = tried;
      }
      return fits;
    }

    final more = search(token * _loosened, spare);
    final closer =
        closest - search(closest, (less) => spare(more, closest - less));
    final first = far + more / 2 + max(0.0, spare(more, closer) / 2);
    return (
      places: from(first, more, closer).take(ranks).toList(),
      apart: least + more,
    );
  }

  /// How far any of them is seen to lean out beyond the feet of all, if those go on to
  /// one side as far as [edge].
  double overhang(double edge, Camera camera, double token) => [
    for (final (inside, high) in _outer)
      camera.topOf(Offset(edge - inside * token, 0), high * token).dx - edge,
  ].reduce(max);

  /// How far inside those feet each of them ends, on the side where it is nearer to that,
  /// and how high it is.
  late final List<(double, double)> _outer = piled
      ? [(0, high)]
      : _highest([
          for (final Cluster(:foot, :reach, :stature, :spots) in _alone)
            for (final (:at, :lift, nearer: _) in spots)
              (
                min(
                  at.dx + reach.left - foot.left,
                  foot.right - at.dx - reach.right,
                ),
                lift + stature.top,
              ),
        ]);

  /// How much further to the right they could stand before any is seen beyond [edge], a
  /// place on the screen, if they begin at [left] and their ranks at those [places].
  double roomBeside(
    double edge,
    Camera camera, {
    required double token,
    required double left,
    required List<double> places,
  }) {
    var room = double.infinity;
    for (final Cluster(:kind, :spots, :reach, :stature) in kinds) {
      if (kind % abreast != abreast - 1) continue;
      for (final (:at, :lift, nearer: _) in spots) {
        final foot = Offset(left, places[kind ~/ abreast]) + at * token;
        final most =
            camera.lookAt.dx +
            (edge - camera.centre.dx) /
                camera.scaleAt(foot, (lift + stature.top) * token);
        room = min(room, most - foot.dx - reach.right * token);
      }
    }
    return room;
  }
}

/// Where a token of a cluster stands, and how high what it stands on is. It is so much
/// [nearer] to the eye than that for each unit that it is seen to lean
/// ([Cluster.standing]).
typedef Spot = ({Offset at, double lift, double nearer});

/// How the tokens of one kind stand: by themselves, or from the far left corner of
/// their rank.
class Cluster {
  /// So many of a [kind]. Three stand on the table, with three more straight on those for
  /// as long as there are as many, and one by itself in the middle on top. Of five it is
  /// four that stand on the table, for there to be one like that as well. Nothing is ever
  /// inside anything else.
  ///
  /// The last that is left of them is the first there is. That is the left one of the two
  /// at the back, or the right one if they are [rightFirst].
  factory Cluster._(
    int kind,
    int count,
    Stature stature,
    Footing footing, {
    bool rightFirst = false,
  }) {
    final places = count == 5 ? footing.four : footing.three;
    final foot = [
      for (var i = 0; i < places.length; i++)
        places[rightFirst ? min(i ^ 1, places.length - 1) : i],
    ];
    final all = foot
        .map(footing.reach.shift)
        .reduce((a, b) => a.expandToInclude(b));
    Spot spot(int i) {
      final layer = i ~/ foot.length;
      final alone = layer > 0 && i % foot.length == 0 && i == count - 1;
      return (
        at: alone
            ? foot.reduce((a, b) => a + b) / foot.length.toDouble()
            : foot[i % foot.length],
        lift: layer * stature.step,
        nearer: alone ? stature.step * _madeUp : 0,
      );
    }

    return Cluster._at(
      kind,
      stature,
      footing,
      [for (var i = 0; i < count; i++) spot(i)],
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

  /// The same with the right one of every two that are side by side before the left one.
  Cluster get _rightFirst =>
      Cluster._(kind, spots.length, stature, footing, rightFirst: true);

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
  /// one before it, and stand on hardly any other.
  static const double _madeUp = 0.62;

  /// How each of the shapes stands that the resources have. They are in line with the
  /// slant that each has, with hardly any space between them.
  static const List<Footing> _shapes = [
    Footing(
      reach: Rect.fromLTRB(-0.56, -0.56, 0.46, 0.45),
      three: [Offset.zero, Offset(1.06, 0.26), Offset(0.3, 1.05)],
      four: [
        Offset.zero,
        Offset(0.96, -0.26),
        Offset(-0.26, 0.96),
        Offset(0.71, 0.71),
      ],
    ),
    Footing(
      reach: Rect.fromLTRB(-0.53, -0.41, 0.53, 0.41),
      three: [Offset.zero, Offset(1.06, -0.43), Offset(0.8, 0.44)],
      four: [
        Offset.zero,
        Offset(1.11, -0.2),
        Offset(0.11, 0.82),
        Offset(1.22, 0.62),
      ],
    ),
    Footing(
      reach: Rect.fromLTRB(-0.54, -0.44, 0.54, 0.44),
      three: [Offset.zero, Offset(1.01, 0.29), Offset(0.3, 0.87)],
      four: [
        Offset.zero,
        Offset(1.01, 0.29),
        Offset(-0.21, 0.73),
        Offset(0.8, 1.02),
      ],
    ),
    // Before one of those there is room for the silk that hangs over the side in Plunder.
    Footing(
      reach: Rect.fromLTRB(-0.5, -0.5, 0.5, 0.6),
      three: [Offset.zero, Offset(0.93, -0.21), Offset(0.8, 0.9)],
      four: [
        Offset.zero,
        Offset(0.93, -0.21),
        Offset(0.24, 1.03),
        Offset(1.17, 0.82),
      ],
    ),
    Footing(
      reach: Rect.fromLTRB(-0.55, -0.44, 0.55, 0.44),
      three: [Offset.zero, Offset(0.95, -0.31), Offset(0.68, 0.48)],
      four: [
        Offset.zero,
        Offset(0.95, -0.31),
        Offset(0.2, 0.63),
        Offset(1.15, 0.32),
      ],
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

  /// Where the number of them is, if that is at the left: before the first of them.
  Offset get label => foot.topLeft + Offset(-0.04, foot.height * 0.52);
}
