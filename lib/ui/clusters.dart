import 'dart:math';
import 'dart:ui';

import '../game/game.dart';
import 'arrangement.dart';

/// Where on the table the clusters of tokens are.
enum ClusterPlace {
  /// To the right of the market, one behind another.
  beside,

  /// To the right of it too, two abreast beside each of its rows.
  besideRows,

  /// Under the market, between that and the viewer.
  under,
}

/// How the tokens stand side by side on the table, in a look where they are
/// vessels and no chips that lie on one another: each kind in a loose cluster of
/// its own. Everything here is in widths of a token.
///
/// The clusters are in ranks, one rank behind another, with as many of them in
/// each.
class Clusters {
  Clusters._(this.place, this.abreast, this.wide, this.ranks, this.kinds);

  /// All the ways to set them out if there are as many of them as in that [setup].
  /// It goes by the screen which of them is the best.
  static List<Clusters> ways(Setup setup) {
    final many = [
      for (var kind = 0; kind < tokenKinds; kind++)
        kind == wildKind ? setup.wildTokens : setup.tokensPerResource,
    ];
    return [
      Clusters._staggered(many, ClusterPlace.beside, abreast: 1, rows: 2),
      ?_inPairs(many),
      for (final abreast in const [2, 3, 6])
        for (final rows in const [2, 3])
          Clusters._staggered(
            many,
            ClusterPlace.under,
            abreast: abreast,
            rows: rows,
          ),
    ];
  }

  /// Each kind in two or three rows, so that those of one row stand before the
  /// gaps of the next.
  factory Clusters._staggered(
    List<int> many,
    ClusterPlace place, {
    required int abreast,
    required int rows,
  }) {
    final plans = [for (final count in many) _plan(count, rows)];
    double steps(int kind) => plans[kind].expand((row) => row).reduce(max);
    double deepOf(int kind) {
      final (:far, :near, step: _, :deep) = _shapes[kind];
      return far + (rows - 1) * deep + near;
    }

    // All of them have as much room as the widest needs.
    final cell = [
      for (var kind = 0; kind < tokenKinds; kind++)
        steps(kind) * _shapes[kind].step + _ends,
    ].reduce(max);
    final ranks = [
      for (var first = 0; first < tokenKinds; first += abreast)
        [for (var i = 0; i < abreast; i++) deepOf(first + i)].reduce(max),
    ];
    Cluster cluster(int kind) {
      final (:far, near: _, :step, :deep) = _shapes[kind];
      final left = (kind % abreast) * (cell + _between);
      final rank = ranks[kind ~/ abreast];
      // They are a little further apart where there is room for that.
      final along = min((cell - _ends) / max(0.5, steps(kind)), step * 1.16);
      final first = left + cell / 2 - steps(kind) * along / 2;
      double rowAt(int row) => (rank - deepOf(kind)) / 2 + far + row * deep;
      // The number is at the left end of a row that begins further in.
      final gap = max(0, plans[kind].indexWhere((row) => row.first > 0));
      return Cluster._(
        kind,
        [
          for (final (row, places) in plans[kind].indexed)
            for (final at in places) Offset(first + at * along, rowAt(row)),
        ],
        label: Offset(first - 0.2, rowAt(gap) - (gap == 0 ? 0.12 : 0)),
        reach: [Rect.fromLTWH(left, 0, cell, rank).inflate(_between / 2)],
      );
    }

    return Clusters._(
      place,
      abreast,
      abreast * cell + (abreast - 1) * _between,
      ranks,
      [for (var kind = 0; kind < tokenKinds; kind++) cluster(kind)],
    );
  }

  /// How far along each row those of a cluster are, in steps, the far row first.
  static List<List<double>> _plan(int count, int rows) =>
      switch ((count, rows)) {
        (4, 3) => const [
          [0.5],
          [0, 1],
          [0.5],
        ],
        (5, 3) => const [
          [0, 1.2],
          [0.6],
          [0, 1.2],
        ],
        (7, 3) => const [
          [0.5, 1.5],
          [0, 1, 2],
          [0.5, 1.5],
        ],
        _ => [
          [for (var i = 0; i < count ~/ 2; i++) i + 0.5],
          [for (var i = 0; i < (count + 1) ~/ 2; i++) i.toDouble()],
        ],
      };

  /// Two kinds side by side beside each row of the market, both in three rows.
  /// Where there are many, one goes into the gaps of the other. This is set by
  /// hand for as many as there are in the game.
  static Clusters? _inPairs(List<int> many) {
    if (many[wildKind] != 5) return null;
    final _Pair? pair = switch (many.first) {
      4 => const (
        row: 0.84,
        wide: 4.4,
        left: [(1.04, 0), (0.52, 1), (1.56, 1), (1.04, 2)],
        right: [(3.34, 0), (2.82, 1), (3.86, 1), (3.34, 2)],
        wild: [(2.82, 0), (3.86, 0), (3.34, 1), (2.82, 2), (3.86, 2)],
        labels: [(0.32, 0), (4.08, 0), (4.12, 1)],
      ),
      5 => const (
        row: 0.8,
        wide: 4.7,
        left: [(0.52, 0), (1.72, 0), (1.12, 1), (0.52, 2), (1.72, 2)],
        right: [(2.96, 0), (4.16, 0), (3.56, 1), (2.96, 2), (4.16, 2)],
        wild: [(2.96, 0), (4.16, 0), (3.56, 1), (2.96, 2), (4.16, 2)],
        labels: [(0.28, 1), (4.42, 1), (4.42, 1)],
      ),
      7 => const (
        row: 0.83,
        wide: 5.42,
        left: [
          (0.52, 0),
          (1.55, 0),
          (1.04, 1),
          (2.07, 1),
          (0.52, 2),
          (1.55, 2),
          (2.58, 2),
        ],
        right: [
          (2.82, 0),
          (3.85, 0),
          (4.88, 0),
          (3.34, 1),
          (4.37, 1),
          (3.85, 2),
          (4.88, 2),
        ],
        // The lid of a chest is open, so they are further apart one behind
        // another.
        wild: [
          (2.86, 0.3),
          (3.9, 0.22),
          (4.94, 0.3),
          (3.78, 1.8),
          (4.86, 1.74),
        ],
        labels: [(0.26, 1), (5.16, 1), (5.26, 1.02)],
      ),
      _ => null,
    };
    if (pair == null) return null;
    final (:row, :wide, :left, :right, :wild, :labels) = pair;
    final deep = 1.02 + 2 * row;
    Offset at((num, num) place) =>
        Offset(place.$1.toDouble(), 0.52 + place.$2 * row);

    Cluster cluster(int kind) {
      final isLeft = kind.isEven;
      final others = kind ~/ 2 == wildKind ~/ 2 ? wild : right;
      // Every row has a border of its own between the two.
      double border(int row) {
        final here = left.where((place) => place.$2.round() == row);
        final there = others.where((place) => place.$2.round() == row);
        if (there.isEmpty) return wide / 2;
        return (here.map((place) => place.$1).reduce(max) +
                there.map((place) => place.$1).reduce(min)) /
            2;
      }

      double edge(int index) => switch (index) {
        0 => 0,
        3 => deep,
        _ => 0.52 + (index - 0.5) * row,
      };
      return Cluster._(
        kind,
        [for (final place in isLeft ? left : others) at(place)],
        label: at(labels[kind == wildKind ? 2 : kind % 2]),
        reach: [
          for (var row = 0; row < 3; row++)
            Rect.fromLTRB(
              isLeft ? 0 : border(row),
              edge(row),
              isLeft ? border(row) : wide,
              edge(row + 1),
            ),
        ],
      );
    }

    return Clusters._(
      ClusterPlace.besideRows,
      2,
      wide,
      [deep, deep, deep],
      [for (var kind = 0; kind < tokenKinds; kind++) cluster(kind)],
    );
  }

  /// How far each shape reaches from its middle, away from the viewer and towards
  /// them, and how close two of them can stand, side by side and one behind the
  /// other.
  static const List<({double far, double near, double step, double deep})>
  _shapes = [
    (far: 0.58, near: 0.47, step: 1.0, deep: 0.86),
    (far: 0.44, near: 0.42, step: 1.05, deep: 0.78),
    (far: 0.46, near: 0.45, step: 1.07, deep: 0.76),
    (far: 0.52, near: 0.52, step: 0.98, deep: 0.90),
    (far: 0.46, near: 0.45, step: 1.04, deep: 0.72),
    (far: 0.48, near: 0.52, step: 1.0, deep: 0.88),
  ];

  /// The halves of the first and of the last in a row, with a little space.
  static const double _ends = 1.1;

  /// The space between two clusters, side by side and one behind the other.
  static const double _between = 0.3;
  static const double apart = 0.2;

  final ClusterPlace place;

  /// How many there are side by side in a rank, and how wide that is.
  final int abreast;
  final double wide;

  /// How deep each rank is, the far one first.
  final List<double> ranks;

  /// One for each kind of token. Those of a rank follow one another from left to
  /// right.
  final List<Cluster> kinds;

  /// Which of them are to be drawn together, as they go into the gaps of each other:
  /// those with the same number.
  int groupOf(int kind) =>
      place == ClusterPlace.besideRows ? kind ~/ abreast : kind;

  /// How deep all of the ranks are with the least space between them.
  double get deep => ranks.reduce((a, b) => a + b) + (ranks.length - 1) * apart;
}

/// How two kinds share the room beside a row of the market. A place is how far
/// from the left it is, and in which row. The wild tokens are always on the right.
typedef _Pair = ({
  double row,
  double wide,
  List<(double, num)> left,
  List<(double, num)> right,
  List<(double, num)> wild,
  List<(double, num)> labels,
});

/// Where those of one kind stand, from the far left corner of their rank.
class Cluster {
  Cluster._(
    this.kind,
    List<Offset> places, {
    required this.label,
    required this.reach,
  }) {
    final middle = places.reduce((a, b) => a + b) / places.length.toDouble();
    spots = [
      for (final (i, place) in places.indexed)
        // Nobody has put them down in line.
        place + Offset(_off(kind * 3 + i * 5), _off(kind * 5 + i * 3 + 2)),
    ]..sort((a, b) => (a - middle).distance.compareTo((b - middle).distance));
  }

  static double _off(int seed) => (seed % 7 - 3) * 0.015;

  final int kind;

  /// The middle of each. The last to be taken comes first, and is about the
  /// middle of them all.
  late final List<Offset> spots;

  /// Where the number of them is.
  final Offset label;

  /// All that is nearer to one of these than to one of another kind.
  final List<Rect> reach;
}
