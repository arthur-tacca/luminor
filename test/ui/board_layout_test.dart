import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/camera.dart';
import 'package:luminor/ui/clusters.dart';
import 'package:luminor/ui/looks/look.dart';
import 'package:luminor/ui/looks/looks.dart';
import 'package:luminor/ui/looks/plunder.dart';
import 'package:luminor/ui/looks/rack.dart';
import 'package:luminor/ui/posture.dart';
import 'package:luminor/ui/shade.dart';
import 'package:luminor/ui/shapes.dart';

import '../game/data_test.dart' show shippedData;

void main() {
  // Phones on their side, one of them without the strip beside its notch.
  const phones = [
    Size(640, 360),
    Size(752, 360),
    Size(780, 360),
    Size(915, 412),
  ];
  // The last two are pages in a browser, which keeps some of the height to itself.
  const upright = [
    Size(360, 780),
    Size(412, 915),
    Size(360, 660),
    Size(390, 664),
  ];
  // And tablets, a desktop window and an awkward one.
  const sizes = [
    ...phones,
    ...upright,
    Size(768, 1024),
    Size(1024, 768),
    Size(1280, 800),
    Size(1920, 1080),
    Size(500, 400),
  ];

  final data = shippedData();

  /// With chips in piles, or with the [vessels] of a look in clusters and its draw piles
  /// in whatever holds them there.
  final made = <Object, BoardLayout>{};
  BoardLayout layoutFor(
    Size size,
    int players, {
    int cornerCount = 2,
    double? middle,
    Look? vessels,
  }) => made[(size, players, cornerCount, middle, vessels)] ??= BoardLayout(
    size,
    playerCount: players,
    patronCount: players + 1,
    cornerCount: cornerCount,
    middle: middle,
    clusters: vessels == null
        ? Clusters.piles(data.setupFor(players))
        : Clusters.ways(
            data.setupFor(players),
            coloured: vessels.statureOf(Resource.white)!,
            wild: vessels.statureOf(null)!,
            wildFooting: vessels.wildFooting,
          ),
  );

  /// How high the buttons in the corner are on such a screen while it is on its side.
  double highest(Size size) => layoutFor(
    Size(size.longestSide, size.shortestSide),
    2,
  ).corner.last.height;

  // Those that have vessels. They are not equally high.
  final withVessels = [
    for (final look in looks)
      if (look.statureOf(null) != null) look,
  ];

  // Chips, and then the vessels of each of those.
  final tokens = [null, ...withVessels];

  /// How many tokens of a kind there are at the start of a game.
  int countOf(int kind, int players) {
    final setup = data.setupFor(players);
    return kind == wildKind ? setup.wildTokens : setup.tokensPerResource;
  }

  /// The part of the table that a vessel stands on.
  Rect standOf(BoardLayout layout, int kind, int level) {
    final Rect(:topLeft, :size) = layout.clusters.kinds[kind].reach;
    return (topLeft * layout.token & size * layout.token).shift(
      layout.pileToken(kind, level).center,
    );
  }

  /// How high all of a token is, from the table up.
  Resource? resourceOf(int kind) =>
      kind == wildKind ? null : Resource.values[kind];
  double heightOf(BoardLayout layout, Look vessels, int kind, int level) =>
      layout.pileLift(kind, level) +
      vessels.statureOf(resourceOf(kind))!.top * layout.token;

  // Every number of players, with all those tokens.
  final tables = [
    for (var players = 2; players <= 4; players++)
      for (final vessels in tokens) (players, vessels),
  ];

  // How many cards are in each deck when a game begins, tier 1 first.
  const fullDecks = [36, 26, 16];

  /// The part of the screen that something standing on [base], a stretch
  /// of the table, takes up when it is [height] high.
  Rect seen(BoardLayout layout, Rect base, [double height = 0]) {
    final corners = [
      for (final corner in [
        base.topLeft,
        base.topRight,
        base.bottomLeft,
        base.bottomRight,
      ]) ...[
        layout.camera.project(corner),
        layout.camera.project(corner, height),
      ],
    ];
    return Rect.fromLTRB(
      corners.map((c) => c.dx).reduce(min),
      corners.map((c) => c.dy).reduce(min),
      corners.map((c) => c.dx).reduce(max),
      corners.map((c) => c.dy).reduce(max),
    );
  }

  /// The outline on the screen of a full draw pile.
  Path seenPile(BoardLayout layout, int tier) {
    final under = layout.pileOf(tier, fullDecks[tier - 1]);
    final corners =
        [
          for (final at in [
            under.topLeft,
            under.topRight,
            under.bottomRight,
            under.bottomLeft,
          ]) ...[
            layout.camera.project(at),
            layout.camera.project(at, layout.deckHigh),
          ],
        ]..sort(
          (a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy),
        );
    // What goes round all of them.
    List<Offset> side(Iterable<Offset> points) {
      final line = <Offset>[];
      for (final next in points) {
        while (line.length > 1) {
          final (a, b) = (line[line.length - 2], line.last);
          final turn =
              (b.dx - a.dx) * (next.dy - a.dy) -
              (b.dy - a.dy) * (next.dx - a.dx);
          if (turn > 0) break;
          line.removeLast();
        }
        line.add(next);
      }
      return line..removeLast();
    }

    return Path()
      ..addPolygon([...side(corners), ...side(corners.reversed)], true);
  }

  /// The part of a hand that a reserved card takes up, turned as it is in
  /// the fan.
  Rect fanned(PanelLayout hand, int index, int count) {
    final (:spot, :tilt) = hand.reserved(index, count);
    final across = spot.width * cos(tilt) + spot.height * sin(tilt.abs());
    final down = spot.height * cos(tilt) + spot.width * sin(tilt.abs());
    return Rect.fromCenter(center: spot.center, width: across, height: down);
  }

  bool within(Rect inner, Rect outer, [double slack = 0.01]) =>
      inner.left >= outer.left - slack &&
      inner.top >= outer.top - slack &&
      inner.right <= outer.right + slack &&
      inner.bottom <= outer.bottom + slack;

  bool apart(Rect a, Rect b, [double slack = 0.01]) {
    final overlap = a.intersect(b);
    return overlap.width <= slack || overlap.height <= slack;
  }

  Rect around(Iterable<Rect> all) => all.reduce((a, b) => a.expandToInclude(b));

  Rect shared(Path a, Path b) =>
      Path.combine(PathOperation.intersect, a, b).getBounds();

  for (final size in sizes) {
    for (var players = 2; players <= 4; players++) {
      for (final vessels in tokens) {
        final name =
            '${size.width.round()}x${size.height.round()} with $players players'
            '${vessels == null ? '' : ' and the tokens of ${vessels.name}'}';

        /// Everything that stands or lies on the table, with how high it is.
        Map<String, (Rect, double)> onTable(BoardLayout layout) => {
          for (var tier = 1; tier <= tierCount; tier++)
            'deck $tier': (layout.deckSlot(tier), layout.deckHigh),
          for (var t = 0; t < tierCount; t++)
            for (var s = 0; s < marketSize; s++)
              'card ${t + 1}/$s': (layout.cards[t][s], layout.cardThickness),
          for (var i = 0; i <= players; i++)
            'patron $i': (layout.patrons[i], layout.patronThickness),
          // A pile as high as it is at the start of a game, or each vessel of a cluster.
          for (var kind = 0; kind < tokenKinds; kind++)
            if (vessels != null)
              for (var level = 0; level < countOf(kind, players); level++)
                'supply $kind/$level': (
                  standOf(layout, kind, level),
                  heightOf(layout, vessels, kind, level),
                )
            else
              'supply $kind': (
                layout.pileToken(kind, 0),
                countOf(kind, players) * layout.tokenThickness,
              ),
        };

        test('everything lies on the table without overlapping on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          final things = onTable(layout);
          final names = things.keys.toList();
          for (final name in names) {
            final (rect, _) = things[name]!;
            expect(rect.width, greaterThan(0), reason: name);
            expect(rect.height, greaterThan(0), reason: name);
            expect(
              within(rect, layout.table),
              isTrue,
              reason: '$name $rect is off the table ${layout.table}',
            );
          }
          for (var a = 0; a < names.length; a++) {
            for (var b = a + 1; b < names.length; b++) {
              // Some stand on others. That is looked at below.
              if (vessels != null && names[a].startsWith('supply')) continue;
              expect(
                apart(things[names[a]]!.$1, things[names[b]]!.$1, 0),
                isTrue,
                reason: '${names[a]} overlaps ${names[b]}',
              );
            }
          }
        });

        test(
          'all that is on the table is seen, beside the hands, on $name',
          () {
            final layout = layoutFor(size, players, vessels: vessels);
            final screen = Offset.zero & size;
            expect(within(layout.view, screen), isTrue);
            for (final (i, panel) in layout.panels.indexed) {
              expect(within(panel, screen), isTrue, reason: 'hand $i $panel');
              expect(
                apart(panel, layout.view),
                isTrue,
                reason: 'hand $i lies over the table',
              );
            }
            // Whatever stands on the table shows inside the view, to its top:
            // only a tall thing at the very edge may lean a little past it. The draw piles
            // can do so where there is nothing else, and the far one may be cut off at the
            // edge of the screen.
            for (final MapEntry(key: name, value: (rect, height)) in onTable(
              layout,
            ).entries) {
              final shown = seen(layout, rect, height);
              final isDeck = name.startsWith('deck');
              final off = [
                layout.view.left - shown.left - (isDeck ? layout.gap : 0),
                shown.right - layout.view.right,
                shown.bottom - layout.view.bottom,
                layout.view.top -
                    shown.top -
                    (name == 'deck $tierCount' ? shown.height * 0.25 : 0),
              ].reduce(max);
              expect(
                off,
                lessThan(max(4, size.height * 0.012)),
                reason: '$name is seen at $shown, outside ${layout.view}',
              );
            }
          },
        );

        for (final count in [2, 3]) {
          test('$count buttons are side by side in the corner, large enough to '
              'hit and clear of everything on the table, on $name', () {
            final layout = layoutFor(
              size,
              players,
              cornerCount: count,
              vessels: vessels,
            );
            final corner = layout.corner;
            expect(corner, hasLength(count));
            expect(corner.last.right, closeTo(layout.view.right, 0.001));
            for (var i = 0; i < count; i++) {
              final button = corner[i];
              expect(button.top, layout.view.top);
              expect(button.width, closeTo(corner.first.width, 0.001));
              expect(button.height, closeTo(corner.first.height, 0.001));
              expect(button.width, greaterThanOrEqualTo(28));
              expect(button.height, greaterThanOrEqualTo(26));
              // It is a button, not a column.
              expect(button.height, lessThan(button.width * 1.4));
              expect(button.height, lessThan(size.height * 0.15));
              if (i > 0) expect(button.left, greaterThan(corner[i - 1].right));
            }
            final all = corner.first.expandToInclude(corner.last);
            // Piles, even full ones, the patrons and the far cards. Things
            // are seen wider the nearer they are, so of each only what is as
            // far away as the buttons are counts.
            final deepest = layout.camera.unproject(all.bottomRight).dy;
            onTable(layout).forEach((name, thing) {
              final (rect, height) = thing;
              final far = Rect.fromLTRB(
                rect.left,
                rect.top,
                rect.right,
                min(rect.bottom, max(rect.top, deepest)),
              );
              expect(
                apart(seen(layout, far, height), all, 0.5),
                isTrue,
                reason: 'the buttons $all are over $name',
              );
            });
            // They cost the cards nothing, or next to nothing where all the patrons are
            // in one row with them.
            final usual = layoutFor(size, players, vessels: vessels).card.width;
            expect(
              layout.card.width,
              closeTo(usual, layout.handsBelow ? usual * 0.05 : 0),
            );
          });
        }

        test('a tap close to a button in the corner is meant for it, and is '
            'not on a card, on $name', () {
          for (final count in [2, 3]) {
            final layout = layoutFor(
              size,
              players,
              cornerCount: count,
              vessels: vessels,
            );
            for (final (i, button) in layout.corner.indexed) {
              final reach = layout.reachOfCorner(i);
              final reason = '$reach round $button, one of $count';
              expect(within(button, reach), isTrue, reason: reason);
              expect(within(reach, Offset.zero & size), isTrue, reason: reason);
              expect(reach.top, 0);
              if (i == count - 1) {
                expect(reach.right, size.width);
              } else {
                expect(reach.right, layout.reachOfCorner(i + 1).left);
              }
              for (final row in layout.cards) {
                for (final card in row) {
                  final shown = seen(layout, card, layout.cardThickness);
                  expect(apart(reach, shown), isTrue, reason: '$reason, $card');
                }
              }
              // A low one counts as far down as if it was as high as elsewhere.
              expect(reach.height, greaterThanOrEqualTo(40), reason: reason);
              if (layout.handsBelow && button.height < highest(size)) {
                expect(reach.bottom, greaterThan(button.bottom + 2));
              } else {
                expect(reach.bottom, button.bottom);
              }
            }
          }
        });

        test('what scores is out next to the hand it is from, the groups of '
            'all the players in line, on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          final random = Random(players);
          // From nothing at all to more than anyone was ever seen to have.
          for (final counts in [
            [
              for (var i = 0; i < players; i++) [i == 1 ? 1 : 0, 0, 0, 0],
            ],
            [
              for (var i = 0; i < players; i++) [2, 3, 1, i % 3],
            ],
            [
              for (var i = 0; i < players; i++) [0, i, 0, 0],
            ],
            [
              for (var i = 0; i < players; i++)
                [
                  for (final most in [7, 11, 5, 5]) random.nextInt(most),
                ],
            ],
            [
              for (var i = 0; i < players; i++)
                i == 0 ? [6, 10, 4, 4] : [1, 1, 1, 0],
            ],
          ]) {
            final spread = ScoreSpread(counts);
            final starts = <int, Set<double>>{};
            for (var player = 0; player < players; player++) {
              final strip = layout.scoreStrip(player);
              // It is beside the hand, on the side of the table.
              final panel = layout.panels[player];
              expect(
                layout.handsBelow
                    ? strip.bottom < panel.top
                    : strip.left > panel.right,
                isTrue,
              );
              Rect? before;
              for (var group = 0; group < ScoreSpread.groups; group++) {
                Rect? all;
                Rect? last;
                for (var index = 0; index < counts[player][group]; index++) {
                  final place = OnScores(player, group, index, spread);
                  final spot = layout.scored(place).spot;
                  final reason = '$place in $counts at $spot, of $strip';
                  expect(within(spot, strip, 1), isTrue, reason: reason);
                  if (group < ScoreSpread.patrons) {
                    expect(
                      spot.width / spot.height,
                      closeTo(cardShape, 0.001),
                      reason: reason,
                    );
                    // Large enough to read the points, which are at the left
                    // edge, where the next card leaves them to be seen.
                    expect(spot.width, greaterThan(17), reason: reason);
                    if (last != null && spot.left > last.left) {
                      expect(
                        spot.left - last.left,
                        greaterThan(spot.width * 0.26),
                        reason: reason,
                      );
                    }
                  } else {
                    expect(spot.width, closeTo(spot.height, 0.001));
                    expect(spot.width, greaterThan(17), reason: reason);
                    if (last != null) {
                      final overlap = spot.intersect(last);
                      expect(
                        overlap.width <= 0.001 || overlap.height <= 0.001,
                        isTrue,
                        reason: reason,
                      );
                    }
                  }
                  last = spot;
                  all = all?.expandToInclude(spot) ?? spot;
                }
                if (all == null) continue;
                // Each group is further from the hand than the one before.
                if (before != null) {
                  expect(
                    layout.handsBelow
                        ? all.bottom < before.top
                        : all.left > before.right,
                    isTrue,
                    reason: 'group $group of player $player in $counts',
                  );
                }
                before = all;
                (starts[group] ??= {}).add(
                  (layout.handsBelow ? all.bottom : all.left).roundToDouble(),
                );
              }
            }
            for (final MapEntry(key: group, value: at) in starts.entries) {
              final apart = at.reduce(max) - at.reduce(min);
              expect(
                apart,
                lessThan(4),
                reason: 'group $group in $counts: $at',
              );
            }
          }
        });

        test('the parts of a hand lie inside its panel on $name', () {
          final hand = layoutFor(size, players, vessels: vessels).hand;
          final panel = Offset.zero & hand.size;
          final parts = <String, Rect>{
            'avatar': hand.avatar,
            'name': hand.name,
            'points': hand.points,
            for (var i = 0; i < hand.bonuses.length; i++)
              'bonus $i': hand.bonuses[i],
            for (var i = 0; i < hand.tokens.length; i++)
              'tokens $i': hand.tokens[i],
          };
          final names = parts.keys.toList();
          for (final name in names) {
            final rect = parts[name]!;
            expect(rect.width, greaterThan(0), reason: name);
            expect(rect.height, greaterThan(0), reason: name);
            expect(
              within(rect, panel),
              isTrue,
              reason: '$name $rect is outside the panel $panel',
            );
          }
          // The reserved cards are over nothing else, however many there are, not even
          // when one of them sticks up as it can be afforded.
          for (var count = 1; count <= reserveLimit; count++) {
            for (var i = 0; i < count; i++) {
              final reason = 'card $i of $count';
              final spot = fanned(hand, i, count);
              final up = PanelLayout.reservedRise * spot.height;
              final all = spot.expandToInclude(spot.translate(0, -up));
              expect(within(all, panel), isTrue, reason: reason);
              for (final MapEntry(key: name, value: part) in parts.entries) {
                expect(
                  // A corner of the fan may lie on the edge of the last bonus.
                  apart(part, all, hand.bonuses[0].width * 0.2),
                  isTrue,
                  reason: '$reason lies over $name $part',
                );
              }
            }
          }
          // What is said of a player is over the avatar and beside it, where it hides
          // nothing else.
          expect(within(hand.first, hand.avatar), isTrue);
          expect(within(hand.place, hand.avatar), isTrue);
          for (final sign in [hand.finished, hand.place, hand.first]) {
            expect(within(sign, panel), isTrue);
            expect(sign.overlaps(hand.name), isFalse);
            expect(sign.overlaps(hand.points), isFalse);
            expect(sign.bottom, lessThanOrEqualTo(hand.avatar.bottom + 0.01));
            expect(sign.height, lessThan(hand.avatar.height * 0.36));
          }
          expect(hand.first.overlaps(hand.finished), isFalse);
          expect(hand.first.overlaps(hand.place), isFalse);
          for (var a = 0; a < names.length; a++) {
            for (var b = a + 1; b < names.length; b++) {
              expect(
                apart(parts[names[a]]!, parts[names[b]]!),
                isTrue,
                reason: '${names[a]} overlaps ${names[b]}',
              );
            }
          }
        });

        if (vessels != null) {
          test(
            'the hands are as large as they are with chips, and where they are '
            'then, on $name',
            () {
              final these = layoutFor(size, players, vessels: vessels);
              final chips = layoutFor(size, players);
              // It is the same way to share out a phone, but not always any other screen.
              if (phones.contains(size) || upright.contains(size)) {
                expect(these.sharing, chips.sharing);
              }
              if (these.handsBelow && chips.handsBelow) {
                // Along the bottom they have what height is left over.
                final wide = these.hand.size.width / chips.hand.size.width;
                expect(wide, inInclusiveRange(0.8, 1.25));
              } else if (these.sharing == chips.sharing) {
                expect(these.panels, chips.panels);
              } else if (these.handsBelow == chips.handsBelow) {
                expect(these.hand.size, chips.hand.size);
              }
            },
          );
        }

        test('what a player stages has a place of its own by the hands, as '
            'large as on the table and clear of it, with the number of their '
            'tokens, on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          expect(layout.stages, hasLength(players));
          final piles = [
            for (var tier = 1; tier <= tierCount; tier++)
              seenPile(layout, tier),
          ];
          bool isOverPile(Rect place) => piles.any(
            (pile) => !shared(pile, Path()..addRect(place)).isEmpty,
          );
          final MoveButtons(:first, :second, :cancel) = layout.buttons;
          final flat = [...layout.panels, first, second, cancel];
          for (final (player, spots) in layout.stages.indexed) {
            final panel = layout.panels[player];
            final count = spots.count;
            final counted = 'the number of player $player at $count';
            expect(within(count, Offset.zero & size), isTrue, reason: counted);
            for (final other in [...flat, layout.view]) {
              expect(apart(count, other), isTrue, reason: '$counted, $other');
            }
            expect(isOverPile(count), isFalse, reason: counted);
            expect(count.height, greaterThanOrEqualTo(20));
            expect(count.width, greaterThan(count.height * 1.9));

            expect(spots.tokens, hasLength(takeLimit));
            // Everything that can be staged at once, with all that is seen of it.
            Rect whole(Rect spot) => around([
              for (final resource in Resource.values)
                layout.stagedIn(spot, resource.index),
            ]);
            final groups = {
              'a card and a wild token': [
                spots.card,
                layout.stagedIn(spots.wild, wildKind),
              ],
              'three tokens': [for (final spot in spots.tokens) whole(spot)],
            };
            for (final MapEntry(key: what, value: pieces) in groups.entries) {
              final all = around(pieces);
              final reason = '$what of player $player at $pieces';
              expect(within(all, Offset.zero & size), isTrue, reason: reason);
              for (final piece in pieces) {
                for (final other in [...flat, count]) {
                  expect(
                    apart(piece, other),
                    isTrue,
                    reason: '$reason: $piece is over $other',
                  );
                }
                // Not over the table, nor over a draw pile that leans out beyond it.
                expect(isOverPile(piece), isFalse, reason: reason);
              }
              for (var a = 0; a < pieces.length; a++) {
                for (var b = 0; b < a; b++) {
                  expect(pieces[a].overlaps(pieces[b]), isFalse);
                }
              }
              // The number is in line with the buttons, as high as those and at the other
              // end of their row, in the same place whoever is to move. Only with four hands
              // down the left side it is not, as it would be right by the last of them there.
              if (layout.sharing != Sharing.strip || players < 4) {
                expect((count.top, count.bottom), (first.top, first.bottom));
                expect(
                  count.left,
                  layout.handsBelow ? layout.view.left : panel.left,
                );
                expect(count, layout.stages.first.count);
                final room = first.left - count.right;
                expect(room, greaterThanOrEqualTo(layout.gap));
                // It is as wide as a hand is at the left side, if there is room for that.
                if (!layout.handsBelow && room > layout.gap * 1.51) {
                  expect(count.width, closeTo(panel.width, 0.01));
                }
              }
              switch (layout.sharing) {
                case Sharing.strip when players < 4:
                  // In the strip between the hands and the table. It begins level with the
                  // hand of that player, or higher where there is too little room for that.
                  expect(all.left, greaterThan(panel.right));
                  expect(all.right, lessThan(layout.view.left));
                  expect(all.top, lessThan(panel.top + 0.01), reason: reason);
                  expect(all.bottom, greaterThan(panel.top), reason: reason);
                  if (phones.contains(size)) {
                    expect(all.top, closeTo(panel.top, 0.01), reason: reason);
                  }
                case Sharing.strip:
                  // In the strip as well. The number is by the hand of that player, and the
                  // rest is right under it. Where there is too little room for that, as by
                  // the last hand, it is right over it.
                  for (final place in [count, all]) {
                    expect(place.left, greaterThan(panel.right));
                    expect(place.right, lessThan(layout.view.left));
                  }
                  expect(count.width, closeTo(layout.card.width, 0.01));
                  expect(count.top, lessThan(panel.bottom), reason: counted);
                  expect(count.bottom, greaterThan(panel.top), reason: counted);
                  final under = all.top > count.top;
                  final between = under
                      ? all.top - count.bottom
                      : count.top - all.bottom;
                  expect(between, greaterThan(0), reason: reason);
                  expect(between, lessThan(layout.gap * 1.01), reason: reason);
                  if (player == 0) {
                    expect(under, isTrue, reason: reason);
                    expect(count.top, closeTo(panel.top, 0.01));
                  } else if (player == players - 1) {
                    // It ends where the hand does, beside the buttons, unless the first of
                    // them leaves no room there.
                    final foot = count.right < first.left
                        ? panel.bottom
                        : first.top - layout.gap;
                    expect(under, isFalse, reason: reason);
                    expect(count.bottom, closeTo(foot, 0.01), reason: reason);
                  }
                case Sharing.underHands:
                  // Under all the hands, in the same place whoever is to move, with the
                  // number under it.
                  expect(all.top, greaterThan(layout.panels.last.bottom));
                  expect(all.bottom, lessThan(count.top));
                  expect(spots.card, layout.stages.first.card);
                  expect(spots.wild, layout.stages.first.wild);
                  expect(spots.tokens, layout.stages.first.tokens);
                case Sharing.band:
                  // Between the table and the hands, right over the hand of that player.
                  // It is nearer to that than to any other.
                  expect(all.top, greaterThan(layout.view.bottom));
                  expect(all.bottom, lessThan(panel.top));
                  expect(panel.top - all.bottom, lessThan(layout.gap * 2.01));
                  double off(Rect hand) =>
                      (all.center.dx - hand.center.dx).abs();
                  expect(off(panel), lessThan(panel.width / 3), reason: reason);
                  for (final (other, hand) in layout.panels.indexed) {
                    if (other == player) continue;
                    expect(off(panel), lessThan(off(hand)), reason: reason);
                  }
              }
            }
            // As large as on the table.
            expect(spots.card.width, closeTo(layout.card.width, 0.001));
            expect(spots.card.height, closeTo(layout.card.height, 0.001));
            for (final token in [spots.wild, ...spots.tokens]) {
              expect(token.width, closeTo(layout.token, 0.001));
              expect(token.height, closeTo(layout.token, 0.001));
            }
          }
        });

        test('the panel for handing tokens back is over the table, and small, '
            'on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          final panel = layout.handBack;
          expect(within(panel, layout.view), isTrue);
          expect(panel.center.dx, closeTo(layout.view.center.dx, 0.001));
          expect(panel.width, lessThanOrEqualTo(440));
          // There is room to hit each of six kinds of token.
          expect(panel.width / 6.6, greaterThan(36));
          expect(panel.width / panel.height, closeTo(handBackShape, 0.001));
        });

        test('the reserved cards a player looks at are side by side in the '
            'middle of the table, as large as the cards on it, on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          for (var count = 1; count <= reserveLimit; count++) {
            final cards = [
              for (var i = 0; i < count; i++) layout.shown(i, count),
            ];
            for (var i = 0; i < count; i++) {
              expect(cards[i].width, closeTo(layout.card.width, 0.001));
              expect(cards[i].height, closeTo(layout.card.height, 0.001));
              expect(within(cards[i], layout.view), isTrue);
              if (i > 0) expect(cards[i].left, greaterThan(cards[i - 1].right));
            }
            final all = around(cards);
            expect(all.center.dx, closeTo(layout.view.center.dx, 0.001));
            expect(all.center.dy, closeTo(layout.view.center.dy, 0.001));
          }
        });

        test('the cards that come off a deck go along over the market and pile '
            'up beyond it, on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          final last = layout.deckRow;
          expect(last, greaterThanOrEqualTo(marketSize));
          Pose poseOf(OffDeck place) => layout.poseOf(place, PieceType.card);
          for (var tier = 1; tier <= tierCount; tier++) {
            final count = fullDecks[tier - 1];
            final deck = layout.poseOf(OnDeck(tier, count), PieceType.card);
            OffDeck first(num passed) => OffDeck(tier, count, 0, passed + 0.0);

            // At rest each lies face up in a place of its own, the nearest ones
            // exactly over the market.
            for (var place = 1; place <= last; place++) {
              final pose = poseOf(first(place));
              expect((pose.turned, pose.facing, pose.opacity), (0, 0, 1));
              if (place <= marketSize) {
                final under = layout.cards[tier - 1][place - 1].center;
                expect((pose.centre - under).distance, lessThan(0.001));
              } else {
                expect(
                  pose.centre.dx - poseOf(first(place - 1)).centre.dx,
                  greaterThan(layout.card.width),
                );
              }
              final seen = layout.seenOffDeck(first(place));
              final reason = 'place $place of tier $tier at $seen';
              expect(within(seen, Offset.zero & size), isTrue, reason: reason);
              for (final panel in layout.panels) {
                expect(seen.overlaps(panel), isFalse, reason: reason);
              }
            }

            // At the end they lie on one another, and even the highest pile is
            // on the screen.
            var under = poseOf(first(last));
            for (var order = 1; order < count; order++) {
              final place = OffDeck(tier, count - order, order, last + 0.0);
              final pose = poseOf(place);
              expect(pose.centre, under.centre);
              expect(pose.lift, greaterThanOrEqualTo(under.lift));
              expect(
                poseOf(OffDeck(tier, count - order, order, 60)).lift,
                pose.lift,
              );
              expect(
                within(layout.seenOffDeck(place), Offset.zero & size, 4),
                isTrue,
                reason:
                    'card $order on the pile of tier $tier at '
                    '${layout.seenOffDeck(place)}',
              );
              under = pose;
            }

            // On its way from one place to the next a card keeps up with the
            // finger, and never jumps.
            expect(poseOf(first(0)).centre, deck.centre);
            expect(poseOf(first(0)).turned, 0.5);
            var before = poseOf(first(0));
            for (var step = 1; step <= (last + 1) * 50; step++) {
              final pose = poseOf(first(step / 50));
              final moved = pose.centre.dx - before.centre.dx;
              expect(moved, greaterThanOrEqualTo(0));
              expect(moved, lessThan(layout.card.width * 0.05));
              expect(
                pose.centre.dy,
                closeTo(deck.centre.dy, layout.card.width * 0.04),
              );
              expect(
                (pose.lift - before.lift).abs(),
                lessThan(layout.card.height * 0.08),
              );
              expect(pose.turned, lessThanOrEqualTo(before.turned));
              expect(before.turned - pose.turned, lessThan(0.12));
              // It turns over in the air and not in the pile, and lies flat
              // once it is beside that.
              if (pose.sunk > 0) expect(pose.turned, 0.5);
              if (step >= 50) expect(pose.turned, 0);
              before = pose;
            }
            final from = layout.seenOffDeck(first(1)).center.dx;
            expect(
              layout.seenOffDeck(first(1.5)).center.dx - from,
              closeTo(layout.deckStepOf(tier) / 2, 0.5),
            );
          }
        });

        test('the button that makes a move is in the middle of the screen, and '
            'the other two are at the right end of that row, on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          final MoveButtons(:first, :second, :cancel) = layout.buttons;
          final all = [first, second, cancel];
          for (final button in all) {
            final reason = '$button of $all';
            expect(within(button, Offset.zero & size), isTrue, reason: reason);
            expect((button.top, button.bottom), (first.top, first.bottom));
            for (final other in [...layout.panels, layout.view]) {
              expect(apart(button, other), isTrue, reason: '$reason, $other');
            }
            for (var tier = 1; tier <= tierCount; tier++) {
              expect(
                shared(seenPile(layout, tier), Path()..addRect(button)).isEmpty,
                isTrue,
                reason: reason,
              );
            }
          }
          expect(first.center.dx, closeTo(size.width / 2, 0.51));
          expect(first.right, lessThan(second.left));
          expect(second.right, lessThan(cancel.left));
          expect(first.width, greaterThanOrEqualTo(90));
          expect(cancel.width, greaterThanOrEqualTo(30));
          expect(layout.reachOf(cancel).width, greaterThanOrEqualTo(40));
          // What to do instead is a smaller button than what to do.
          expect(second.width / first.width, inInclusiveRange(0.6, 0.76));

          // They are under everything, but for four hands down the left side, which go on
          // beside them. They are low, as they take their height from the cards, but a little
          // higher on a screen on its side.
          final least = size.width > size.height ? 32.0 : 26.0;
          expect(first.height, greaterThanOrEqualTo(least));
          if (size.shortestSide == 360) expect(first.height, least);
          expect(first.height, lessThan(first.width * 0.3));
          expect(first.top, greaterThanOrEqualTo(layout.view.bottom));
          final last = layout.panels.last;
          if (layout.sharing == Sharing.strip && players == 4) {
            expect(last.right, lessThan(first.left));
          } else {
            expect(first.top, greaterThan(last.bottom));
          }

          // The cross ends where the last button in the corner does. It is as wide as the
          // second one, if that leaves room for it, and never narrower than the one in the
          // corner.
          final Rect(:width, :right) = layout.corner.last;
          expect(cancel.right, right);
          expect(cancel.width, greaterThanOrEqualTo(width - 0.01));
          if (size.width >= 640 && size.width > size.height) {
            expect(cancel.width, closeTo(second.width, 0.01));
          } else {
            expect(second.left - first.right, lessThan(layout.gap * 1.51));
          }
        });

        test('a tap close to one of those buttons is meant for it, and is not '
            'on anything else, on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          final MoveButtons(:first, :second, :cancel) = layout.buttons;
          final others = {
            for (final MapEntry(key: name, value: (base, height)) in onTable(
              layout,
            ).entries)
              name: seen(layout, base, height),
            for (final (i, panel) in layout.panels.indexed) 'hand $i': panel,
            for (final (i, spots) in layout.stages.indexed) ...{
              'the number of $i': spots.count,
              'the card of $i': spots.card,
              'the wild token of $i': layout.stagedIn(spots.wild, wildKind),
              for (final (place, spot) in spots.tokens.indexed)
                for (final MapEntry(key: resource)
                    in Resource.values.asMap().entries)
                  'token $place of $i, $resource': layout.stagedIn(
                    spot,
                    resource,
                  ),
            },
          };
          final reaches = <Rect>[];
          for (final button in [first, second, cancel]) {
            final reach = layout.reachOf(button);
            final reason = '$reach round $button';
            expect(within(button, reach), isTrue, reason: reason);
            expect(within(reach, Offset.zero & size), isTrue, reason: reason);
            expect(reach.height, greaterThanOrEqualTo(34), reason: reason);
            for (final before in reaches) {
              expect(reach.overlaps(before), isFalse, reason: reason);
            }
            for (final MapEntry(key: name, value: place) in others.entries) {
              expect(
                apart(reach, place),
                isTrue,
                reason: '$reason is over $name at $place',
              );
            }
            reaches.add(reach);
          }
          // They go down to the edge of the screen, and that of the cross as far as the
          // corner.
          for (final reach in reaches) {
            expect(reach.bottom, size.height);
          }
          expect(reaches.last.right, size.width);
        });
      }
    }
  }

  test('beside a camera the button that makes a move is still in the middle of '
      'all of the screen', () {
    // Of a phone on its side 28 points are kept clear, once at the left and once at the
    // right.
    const usable = Size(752, 360);
    const screen = 780.0, clear = 28.0;
    for (final (players, vessels) in tables) {
      final all = [
        for (final middle in [screen / 2 - clear, screen / 2])
          layoutFor(usable, players, middle: middle, vessels: vessels),
      ];
      final [left, right] = [for (final layout in all) layout.buttons];
      expect(left.first.center.dx + clear, closeTo(screen / 2, 0.51));
      expect(right.first.center.dx, closeTo(screen / 2, 0.51));
      // The others go by the edge.
      expect(right.cancel, left.cancel);
      expect(right.second, left.second);
      expect(right.first.size, left.first.size);
    }
  });

  test('the top tier is the far row, and the draw piles stand on edge left of '
      'their cards', () {
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        final layout = layoutFor(size, players, vessels: vessels);
        final reason = '$size, $players players, ${vessels?.name}';
        expect(layout.decks[2].bottom, lessThan(layout.decks[1].top));
        expect(layout.decks[1].bottom, lessThan(layout.decks[0].top));
        for (var tier = 1; tier <= tierCount; tier++) {
          final row = layout.cards[tier - 1];
          for (final cards in [1, 20, 41]) {
            final pile = layout.pileOf(tier, cards);
            // As long as a card is high, and no thicker than the cards in it.
            expect(pile.height, closeTo(layout.card.height, 0.01));
            expect(pile.width, lessThan(layout.card.width * 0.22));
            expect(within(pile, layout.decks[tier - 1], 0.5), isTrue);
            expect(pile.right, lessThan(row.first.left));
            expect(
              pile.center.dy,
              closeTo(row.first.center.dy, layout.card.width * 0.05),
              reason: reason,
            );
          }
          for (final card in row) {
            expect(card.top, row.first.top);
            expect(card.width, closeTo(layout.card.width, 0.001));
            expect(card.height, closeTo(layout.card.height, 0.001));
          }
        }
        // On the screen the far row is higher up, and smaller.
        final far = seen(layout, layout.cards[2][0]);
        final near = seen(layout, layout.cards[0][0]);
        expect(far.bottom, lessThan(near.top));
        expect(far.width, lessThan(near.width * 0.97));
      }
    }
  });

  test('the cards in the market have about a third of the screen of a phone on '
      'its side, and a quarter of one that is held upright', () {
    for (final size in [...phones, ...upright]) {
      for (final (players, vessels) in tables) {
        final layout = layoutFor(size, players, vessels: vessels);
        final Size(:width, :height) = layout.card;
        final share = tierCount * marketSize * width * height;
        final least = switch (size) {
          Size(:final width, :final height) when width < height => 0.23,
          Size(:final width) when width < 700 => 0.2,
          _ => 0.29,
        };
        expect(
          share / (size.width * size.height),
          greaterThan(least),
          reason: '$size, $players players, ${vessels?.name}',
        );
      }
    }
  });

  test('on an upright phone the cards are hardly any smaller for tokens that '
      'need more room', () {
    for (final size in upright) {
      for (final (players, vessels) in tables) {
        if (vessels == null) continue;
        expect(
          layoutFor(size, players, vessels: vessels).card.width,
          greaterThan(layoutFor(size, players).card.width * 0.93),
          reason: '$size, $players players, ${vessels.name}',
        );
      }
    }
  });

  test(
    'the patrons are beyond the supply, in rows under the buttons in the corner '
    'or with the first beside those, or all in one row beyond the market',
    () {
      for (final size in sizes) {
        for (final (players, vessels) in tables) {
          final layout = layoutFor(size, players, vessels: vessels);
          final patrons = layout.patrons;
          final reason = '$size, $players players, ${vessels?.name}';
          expect(patrons, hasLength(players + 1));
          final market = layout.cards.last.first.expandToInclude(
            layout.cards.first.last,
          );
          if (layout.clusters.place == ClusterPlace.beside) {
            final under = layout.camera
                .unproject(layout.corner.last.bottomLeft)
                .dy;
            final first = patrons.first;
            final besideButtons = first.top < under;
            for (final (i, patron) in patrons.indexed) {
              expect(patron.left, greaterThan(market.right), reason: reason);
              for (final pile in layout.piles) {
                expect(patron.bottom, lessThan(pile.top), reason: reason);
              }
              if (i == 0) continue;
              expect(patron.top, greaterThan(under), reason: reason);
              // One after another from the left, and then on in the next row.
              final last = patrons[i - 1];
              if (patron.top == last.top) {
                expect(patron.left, greaterThan(last.right), reason: reason);
              } else {
                expect(patron.top, greaterThan(last.bottom), reason: reason);
                expect(patron.left, lessThan(last.right), reason: reason);
              }
            }
            final rows = [
              for (final top in {for (final patron in patrons) patron.top})
                patrons.where((patron) => patron.top == top).length,
            ];
            expect(rows.reduce(max), inInclusiveRange(2, 3), reason: reason);
            if (besideButtons) {
              // By itself there, and in line with those that are under it.
              expect(rows.first, 1, reason: reason);
              expect(first.left, closeTo(patrons[1].left, 0.001));
            }
          } else {
            for (final (i, patron) in patrons.indexed) {
              expect(patron.top, patrons.first.top, reason: reason);
              expect(patron.bottom, lessThan(market.top), reason: reason);
              expect(patron.right, lessThanOrEqualTo(market.right + 0.01));
              if (i > 0) {
                expect(patron.left, greaterThan(patrons[i - 1].right));
              }
            }
            // The row begins over the first of the cards. Only over hands along the bottom
            // it may begin further to the left, to have room beside the buttons in the
            // corner.
            final from = layout.handsBelow
                ? layout.table.left + layout.card.width * 0.1
                : market.left;
            expect(patrons.first.left, greaterThanOrEqualTo(from - 0.01));
          }
        }
      }
    },
  );

  test('the draw piles stand up before the patrons and hide nothing of them, '
      'however many buttons are beside those', () {
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        for (final cornerCount in [2, 3]) {
          final layout = layoutFor(
            size,
            players,
            cornerCount: cornerCount,
            vessels: vessels,
          );
          final pile = seenPile(layout, tierCount);
          for (final patron in layout.patrons) {
            final Rect(:topLeft, :topRight, :bottomRight, :bottomLeft) = patron;
            final tile = Path()
              ..addPolygon([
                for (final corner in [
                  topLeft,
                  topRight,
                  bottomRight,
                  bottomLeft,
                ])
                  layout.camera.project(corner, layout.patronThickness),
              ], true);
            expect(
              shared(pile, tile).isEmpty,
              isTrue,
              reason:
                  '$size, $players players, $cornerCount buttons, '
                  '${vessels?.name}: the far pile is over $patron',
            );
          }
        }
      }
    }
  });

  test('the buttons in the corner are as high over hands along the bottom as '
      'beside hands at the left, but where there is no room for that', () {
    var low = 0;
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        for (final cornerCount in [2, 3]) {
          final layout = layoutFor(
            size,
            players,
            cornerCount: cornerCount,
            vessels: vessels,
          );
          if (!layout.handsBelow) continue;
          final reason =
              '$size, $players players, $cornerCount buttons, '
              '${vessels?.name}';
          final button = layout.corner.last;
          expect(button.height, lessThanOrEqualTo(highest(size)));
          if (button.height == highest(size)) continue;
          final patron = seen(
            layout,
            layout.patrons.last,
            layout.patronThickness,
          );
          if (patron.top < button.bottom) {
            // Beside the patrons they are at the least about as high as those.
            expect(button.bottom, closeTo(patron.bottom, 2), reason: reason);
          } else {
            // Over them they are lower, and then the tokens have no more than they need.
            low++;
            expect(
              layout.token,
              lessThan(
                layout.card.width * (vessels == null ? 0.62 : 0.4) + 0.1,
              ),
              reason: reason,
            );
          }
        }
      }
    }
    // There are screens like that among these, or none of it was tried.
    expect(low, greaterThan(0));
  });

  test('the patrons are large next to the cards on a phone, however many play '
      'and whichever way up it is', () {
    for (final size in [...phones, ...upright]) {
      for (final (players, vessels) in tables) {
        for (final cornerCount in [2, 3]) {
          final layout = layoutFor(
            size,
            players,
            cornerCount: cornerCount,
            vessels: vessels,
          );
          expect(
            layout.patron / layout.card.width,
            greaterThan(upright.contains(size) ? 0.7 : 0.68),
            reason:
                '$size, $players players, $cornerCount buttons, '
                '${vessels?.name}',
          );
        }
      }
    }
  });

  test('on a phone on its side the patrons are as wide as the cards with two players, '
      'and no token is narrower than 20 points for that', () {
    for (final size in phones) {
      for (final (players, vessels) in tables) {
        for (final cornerCount in [2, 3]) {
          final layout = layoutFor(
            size,
            players,
            cornerCount: cornerCount,
            vessels: vessels,
          );
          final reason =
              '$size, $players players, $cornerCount buttons, '
              '${vessels?.name}';
          if (players == 2) {
            // One that is no wider than that has not quite the room for it.
            final share = size.width < 700 ? 0.86 : 1;
            expect(
              layout.patron,
              greaterThan(layout.card.width * share - 0.01),
              reason: reason,
            );
          }
          expect(layout.token, greaterThan(20), reason: reason);
        }
      }
    }
  });

  test(
    'next to the cards the patrons are larger on a screen as low as that of a phone on '
    'its side than on a higher one, and only the tokens make room for that',
    () {
      for (final (players, vessels) in tables) {
        final low = layoutFor(const Size(1040, 478), players, vessels: vessels);
        final high = layoutFor(
          const Size(1040, 482),
          players,
          vessels: vessels,
        );
        final reason = '$players players, ${vessels?.name}';
        expect(low.patron, greaterThan(high.patron * 1.08), reason: reason);
        expect(
          high.patron,
          lessThanOrEqualTo(high.card.width * 0.8 + 0.01),
          reason: reason,
        );
        expect(low.token, lessThan(high.token), reason: reason);
        expect(low.card.width, closeTo(high.card.width, 1.01), reason: reason);
        expect(
          low.hand.size.height,
          closeTo(high.hand.size.height, 1.01),
          reason: reason,
        );
      }
    },
  );

  test('there is a good space between things on the table, and around them '
      'all', () {
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        final layout = layoutFor(size, players, vessels: vessels);
        final reason = '$size, $players players, ${vessels?.name}';
        final w = layout.card.width;
        void clear(double space, double share) =>
            expect(space, greaterThan(w * share), reason: reason);
        for (var t = 0; t < tierCount; t++) {
          final row = layout.cards[t];
          clear(row.first.left - layout.pileOf(t + 1, 41).right, 0.1);
          for (var i = 1; i < row.length; i++) {
            clear(row[i].left - row[i - 1].right, 0.1);
          }
          if (t > 0) {
            clear(layout.cards[t - 1][0].top - row[0].bottom, 0.14);
            clear(layout.deckSlot(t).top - layout.deckSlot(t + 1).bottom, 0.05);
          }
        }
        for (var i = 1; i < layout.patrons.length; i++) {
          final (one, next) = (layout.patrons[i - 1], layout.patrons[i]);
          clear(max(next.left - one.right, next.top - one.bottom), 0.07);
        }
        final market = layout
            .deckSlot(tierCount)
            .expandToInclude(layout.cards.first.last);
        final supply = around(layout.piles);
        final patrons = around(layout.patrons);
        clear(
          max(supply.left - market.right, supply.top - market.bottom),
          // Where there are numbers on both sides of the stacks, these can be nearer.
          layout.clusters.countedRight(1) ? 0.06 : 0.12,
        );
        clear(
          max(patrons.left - market.right, market.top - patrons.bottom),
          0.1,
        );
        clear(supply.top - patrons.bottom, 0.1);
        clear(
          market.left - layout.table.left,
          // The draw piles are seen to lean out over what is to the left of them.
          0.12,
        );
        final all = around([market, supply, patrons]);
        clear(all.top - layout.table.top, 0.05);
        clear(layout.table.right - all.right, 0.02);
        clear(layout.table.bottom - all.bottom, 0.08);
      }
    }
  });

  test('a patron tile is square on every screen, wherever it lies, and large '
      'enough to be read', () {
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        for (final cornerCount in [2, 3]) {
          final layout = layoutFor(
            size,
            players,
            cornerCount: cornerCount,
            vessels: vessels,
          );
          final reason =
              '$size, $players players, $cornerCount buttons, '
              '${vessels?.name}';
          for (final patron in layout.patrons) {
            expect(patron.width, closeTo(patron.height, 0.001), reason: reason);
            expect(patron.width, closeTo(layout.patron, 0.001), reason: reason);
          }
          final least = max(36, layout.card.width * 0.4) - 0.01;
          expect(layout.patron, greaterThanOrEqualTo(least), reason: reason);
          final most = layout.card.width * (phones.contains(size) ? 1 : 0.8);
          expect(layout.patron, lessThanOrEqualTo(most + 0.01), reason: reason);
        }
      }
    }
  });

  test(
    'the hands leave most of the screen to the table, and can still be read',
    () {
      for (final size in sizes) {
        for (final (players, vessels) in tables) {
          final layout = layoutFor(size, players, vessels: vessels);
          final hand = layout.hand;
          final reason = '$size, $players players, ${vessels?.name}';
          final hands = players * hand.size.width * hand.size.height;
          expect(
            hands / (size.width * size.height),
            lessThan(size.longestSide < 700 ? 0.22 : 0.17),
            reason: reason,
          );
          if (!layout.handsBelow) {
            expect(
              hand.size.width,
              lessThan(size.width * 0.25),
              reason: reason,
            );
          }
          expect(hand.tokens[0].width, greaterThan(12), reason: reason);
          // The points are the largest number there.
          expect(
            hand.points.height,
            greaterThan(hand.tokens[0].height * 1.35),
            reason: reason,
          );
        }
      }
    },
  );

  test('the supply is beside the market on a phone on its side, two by each of '
      'its rows, and under it on one that is held upright', () {
    for (final (players, vessels) in tables) {
      for (final size in phones) {
        // One that is no wider than that has no room to spare.
        if (size.width < 700) continue;
        final layout = layoutFor(size, players, vessels: vessels);
        final reason = '$size, $players players, ${vessels?.name}';
        expect(layout.clusters.place, ClusterPlace.beside, reason: reason);
        expect(layout.clusters.abreast, 2, reason: reason);
        final piles = layout.piles;
        for (var kind = 0; kind < tokenKinds; kind += 2) {
          expect(piles[kind + 1].left, greaterThan(piles[kind].right));
          expect(
            piles[kind + 1].center.dy,
            closeTo(piles[kind].center.dy, 0.01),
          );
          if (kind > 0) {
            expect(piles[kind].top, greaterThan(piles[kind - 2].bottom));
          }
        }
      }
      for (final size in upright) {
        final layout = layoutFor(size, players, vessels: vessels);
        expect(layout.clusters.place, ClusterPlace.under);
        for (final pile in layout.piles) {
          expect(pile.top, greaterThan(layout.cards.first.first.bottom));
        }
        // There they share out the width of the market, three or more of them.
        final beside = layout.clusters.abreast;
        expect(beside, greaterThan(2), reason: '$size, $players players');
        expect(
          layout.piles[beside - 1].center.dx - layout.piles.first.center.dx,
          greaterThan(
            (layout.cards.first.last.right - layout.cards.first.first.left) *
                0.55,
          ),
          reason: '$size, $players players, ${vessels?.name}',
        );
      }
    }
  });

  test('the corner buttons stay buttons when the view is much higher than '
      'the table needs', () {
    // An upright window on a computer: nothing asks for it to be turned.
    final layout = layoutFor(const Size(412, 915), 2);
    expect(layout.corner.last.height, lessThan(48));
    expect(layout.corner.last.top, layout.view.top);
    expect(layout.corner.last.right, layout.view.right);
  });

  test('on a phone on its side the hands are down the left in turn order, all '
      'alike and as large however many play: two or three close together at the '
      'top, and four down to the edge of the screen', () {
    for (final size in phones) {
      for (final (players, vessels) in tables) {
        final layout = layoutFor(size, players, vessels: vessels);
        final reason = '$size, $players players, ${vessels?.name}';
        final panels = layout.panels;
        expect(
          layout.sharing,
          players == 2 ? Sharing.underHands : Sharing.strip,
          reason: reason,
        );
        expect(layout.handsBelow, isFalse);
        final spaces = [
          for (var i = 1; i < players; i++)
            panels[i].top - panels[i - 1].bottom,
        ];
        for (final space in spaces) {
          expect(space, greaterThan(0), reason: reason);
          expect(space, closeTo(spaces.first, 0.01), reason: reason);
        }
        expect(panels.map((panel) => panel.left).toSet(), hasLength(1));
        expect(panels.map((panel) => panel.size).toSet(), hasLength(1));
        expect(panels.first.size, layoutFor(size, 2).panels.first.size);
        expect(panels.first.right, lessThan(layout.view.left));
        if (players == 4) {
          // As far from the edge as at the top, as nearly as whole points allow.
          expect(
            size.height - panels.last.bottom,
            closeTo(panels.first.top, players),
            reason: reason,
          );
        } else {
          expect(spaces.first, layout.gap, reason: reason);
        }
        if (players == 2) {
          // What is staged is under them, and not beside them.
          expect(
            layout.view.left - panels.first.right,
            lessThan(layout.gap * 2),
          );
        }
      }
    }
  });

  test(
    'on an upright phone the hands go in a row along the bottom, with what is '
    'staged between them and the table and the buttons under them',
    () {
      for (final size in upright) {
        for (final (players, vessels) in tables) {
          final layout = layoutFor(size, players, vessels: vessels);
          final reason = '$size, $players players, ${vessels?.name}';
          expect(layout.sharing, Sharing.band, reason: reason);
          expect(layout.handsBelow, isTrue);
          final panels = layout.panels;
          for (var i = 1; i < players; i++) {
            expect(panels[i - 1].right, lessThan(panels[i].left));
            expect(panels[i].top, panels[0].top);
          }
          expect(panels.map((panel) => panel.size).toSet(), hasLength(1));
          // They are in the middle of the width.
          expect(
            panels.first.left,
            closeTo(size.width - panels.last.right, 0.01),
          );
          expect(layout.stages.first.card.top, greaterThan(layout.view.bottom));
          expect(layout.stages.first.card.bottom, lessThan(panels.first.top));
          expect(
            layout.buttons.first.top - panels.first.bottom,
            closeTo(layout.gap, 1.01),
            reason: reason,
          );
        }
      }
    },
  );

  test('in a hand the avatar is large, with the name and the points beside it, '
      'over a column for each kind', () {
    for (final size in sizes) {
      for (var players = 2; players <= 4; players++) {
        final hand = layoutFor(size, players).hand;
        final reason = '$size, $players players';
        expect(hand.avatar.width, closeTo(hand.avatar.height, 0.01));
        // More than twice as wide as the symbols are.
        expect(
          hand.avatar.width,
          greaterThan(hand.tokens[0].width * 2.3),
          reason: reason,
        );
        expect(hand.name.left, greaterThan(hand.avatar.right));
        expect(hand.name.top, closeTo(hand.avatar.top, 0.01));
        expect(hand.points.top, greaterThanOrEqualTo(hand.name.bottom));
        expect(hand.points.right, closeTo(hand.name.right, 0.01));
        expect(hand.points.bottom, closeTo(hand.avatar.bottom, 0.01));
        for (var i = 0; i < hand.bonuses.length; i++) {
          final (bonus, token) = (hand.bonuses[i], hand.tokens[i]);
          expect(bonus.top, greaterThan(hand.avatar.bottom));
          expect(token.top, greaterThan(bonus.bottom));
          expect(token.center.dx, closeTo(bonus.center.dx, 0.01));
        }
        // The wild ones are in the last column, under the reserved cards.
        final reserved = hand.reserved(0, 1).spot;
        final wild = hand.tokens[wildKind];
        expect(wild.left, greaterThan(hand.tokens[wildKind - 1].right - 0.01));
        expect(wild.center.dx, closeTo(reserved.center.dx, 0.01));
        expect(wild.top, greaterThan(reserved.bottom - 0.01));
      }
    }
  });

  test('reserved cards are held in a small fan, evenly about the middle of '
      'their column', () {
    for (final size in sizes) {
      final hand = layoutFor(size, 4).hand;
      final middle = hand.tokens[wildKind].center.dx;
      final one = hand.reserved(0, 1);
      expect(one.tilt, 0);
      expect(one.spot.center.dx, closeTo(middle, 0.001));

      final two = [for (var i = 0; i < 2; i++) hand.reserved(i, 2)];
      final three = [for (var i = 0; i < 3; i++) hand.reserved(i, 3)];
      for (final fan in [two, three]) {
        expect(
          (fan.first.spot.center.dx + fan.last.spot.center.dx) / 2,
          closeTo(middle, 0.001),
        );
        expect(fan.first.tilt, -fan.last.tilt);
        expect(fan.first.tilt, lessThan(0));
        for (var i = 1; i < fan.length; i++) {
          // Each lies over the one before, and leaves the dots down the left
          // edge of that to be seen.
          final step = fan[i].spot.left - fan[i - 1].spot.left;
          expect(step, lessThan(fan[i].spot.width));
          expect(step, greaterThan(fan[i].spot.width * 0.25));
          expect(fan[i].tilt, greaterThan(fan[i - 1].tilt));
        }
      }
      expect(three[1].tilt, 0);
      expect(three[1].spot, one.spot);
      expect(three[0].spot.center.dy, greaterThan(three[1].spot.center.dy));
    }
  });

  test('tokens are as large as suits the cards, and round', () {
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        final layout = layoutFor(size, players, vessels: vessels);
        expect(
          layout.token / layout.card.width,
          inInclusiveRange(0.27, 0.63),
          reason: '$size, $players players, ${vessels?.name}',
        );
        expect(layout.tokenSize.width, layout.tokenSize.height);
        expect(layout.tokenThickness, lessThan(layout.token * 0.2));
      }
    }
  });

  test('a supply pile stands in one place, each token on the one below', () {
    final layout = layoutFor(const Size(915, 412), 4);
    for (var kind = 0; kind < tokenKinds; kind++) {
      final cell = layout.piles[kind];
      for (var level = 0; level < countOf(kind, 4); level++) {
        final token = layout.pileToken(kind, level);
        expect(within(token, cell, token.width * 0.03), isTrue);
        final pose = layout.poseOf(InPile(kind, level), PieceType.token);
        expect(pose.centre, token.center);
        expect(pose.lift, closeTo(level * layout.tokenThickness, 0.001));
        // It lies on what is under it: nothing in between for a shadow.
        expect(pose.ground, pose.lift);
        // On the screen, the higher it is the further up it shows.
        if (level > 0) {
          expect(
            layout.camera.project(pose.centre, pose.lift).dy,
            lessThan(
              layout.camera
                  .project(pose.centre, pose.lift - layout.tokenThickness)
                  .dy,
            ),
          );
        }
      }
    }
  });

  group('tokens in clusters', () {
    /// Does that for all of those screens, with two to four players and the vessels of
    /// each look that has any.
    void everywhere(
      void Function(
        BoardLayout layout,
        Look look,
        Size size,
        int players,
        String reason,
      )
      check,
    ) {
      for (final size in sizes) {
        for (final look in withVessels) {
          for (var players = 2; players <= 4; players++) {
            check(
              layoutFor(size, players, vessels: look),
              look,
              size,
              players,
              '$size, $players players, ${look.name}',
            );
          }
        }
      }
    }

    /// The outline of what stands in a spot, from straight above.
    Path outlineOf(BoardLayout layout, Look look, int kind, int level) => look
        .vesselOutline(layout.tokenSize, resourceOf(kind))
        .shift(layout.pileToken(kind, level).topLeft);

    /// All that is seen of it from its foot to its top, as far as it covers the table. Any
    /// of them may be the one that is open, if they have lids.
    Path seenOf(BoardLayout layout, Look look, int kind, int level) {
      final foot = layout.pileToken(kind, level).center;
      final lift = layout.pileLift(kind, level);
      return Path()..addPolygon(
        outermost([
          for (final (at, high) in look.tokenShade(resourceOf(kind)).corners)
            layout.camera.topOf(
              foot + at * layout.token,
              lift + high * layout.token,
            ),
        ], (point) => point),
        true,
      );
    }

    test('have a spot each for as many as there are, and nothing is inside anything '
        'else', () {
      // The loose end of the silk hangs down before a barrel, which its outline knows
      // nothing of. It goes so far from the middle of that, in widths of one.
      const silk = [
        Offset(-0.1, 0.4),
        Offset(-0.06, 0.6),
        Offset(0.43, 0.5),
        Offset(0.48, 0.4),
      ];
      everywhere((layout, look, size, players, reason) {
        final spots = [
          for (var kind = 0; kind < tokenKinds; kind++)
            for (var level = 0; level < countOf(kind, players); level++)
              (kind, level),
        ];
        final outlines = [
          for (final (kind, level) in spots)
            if (look is Plunder && kind == Resource.red.index)
              Path.combine(
                PathOperation.union,
                outlineOf(layout, look, kind, level),
                Path()..addPolygon([
                  for (final at in silk)
                    layout.pileToken(kind, level).center + at * layout.token,
                ], true),
              )
            else
              outlineOf(layout, look, kind, level),
        ];
        for (var a = 0; a < spots.length; a++) {
          for (var b = a + 1; b < spots.length; b++) {
            final (one, other) = (spots[a], spots[b]);
            // Of a kind, the one may be on the other.
            if (one.$1 == other.$1 &&
                layout.pileLift(one.$1, one.$2) !=
                    layout.pileLift(other.$1, other.$2)) {
              continue;
            }
            expect(
              shared(outlines[a], outlines[b]).isEmpty,
              isTrue,
              reason: '$reason: $one and $other',
            );
          }
        }
      });
    });

    test('throw their shadow from where their foot is drawn', () {
      everywhere((layout, look, size, players, reason) {
        final camera = layout.camera;
        for (var kind = 0; kind < tokenKinds; kind++) {
          final resource = resourceOf(kind);
          final rim = look.statureOf(resource)!.rim * layout.token;
          final drawn = look.vesselLean(resource, layout.leanOf(kind));
          for (var level = 0; level < countOf(kind, players); level++) {
            final pose = layout.poseOf(InPile(kind, level), PieceType.token);
            final foot = footOf(look, layout, kind, pose);
            final across =
                layout.token * footSize(look, layout, kind, pose.lift);
            for (final corner in const [
              Offset.zero,
              Offset(0.5, 0.3),
              Offset(-0.4, 0.5),
              Offset(-0.5, -0.5),
            ]) {
              // All of the picture is at the level of the rim.
              final seen = camera.project(
                pose.centre - drawn * rim + corner * layout.token,
                pose.lift + rim,
              );
              final thrown = camera.project(foot + corner * across, pose.lift);
              expect(
                (thrown - seen).distance,
                lessThan(0.001),
                reason: '$reason: $kind/$level at $corner',
              );
            }
          }
        }
      });
    });

    test('are in layers of three or four, and stand on others. The last is by itself '
        'on top of all, and the first to be taken', () {
      // How many there are in each layer, for so many of a kind.
      const layers = {
        4: [3, 1],
        5: [4, 1],
        7: [3, 3, 1],
      };
      expect(
        [for (var players = 2; players <= 4; players++) countOf(0, players)],
        [4, 5, 7],
      );
      everywhere((layout, look, size, players, reason) {
        for (var kind = 0; kind < tokenKinds; kind++) {
          final count = countOf(kind, players);
          final step = look.statureOf(resourceOf(kind))!.step * layout.token;
          final heights = [
            for (final (layer, many) in layers[count]!.indexed)
              for (var i = 0; i < many; i++) layer * step,
          ];
          for (final (level, high) in heights.indexed) {
            final pose = layout.poseOf(InPile(kind, level), PieceType.token);
            expect(layout.pileLift(kind, level), closeTo(high, 0.001));
            expect(pose.lift, layout.pileLift(kind, level));
            expect(pose.ground, pose.lift);
            if (high == 0) continue;
            // It is straight on another one, or on several on both sides of its middle.
            final outline = outlineOf(layout, look, kind, level);
            final under = [
              for (var below = 0; below < level; below++)
                if ((heights[below] - high + step).abs() < 0.001)
                  shared(outline, outlineOf(layout, look, kind, below)),
            ].where((rect) => !rect.isEmpty);
            final on = under.reduce((a, b) => a.expandToInclude(b));
            expect(
              on.contains(layout.pileToken(kind, level).center),
              isTrue,
              reason: '$reason: $kind/$level stands on $on',
            );
          }
        }
      });
    });

    test(
      'have the one on top where it is seen in the middle of those under it',
      () {
        everywhere((layout, look, size, players, reason) {
          final Camera(:topOf) = layout.camera;
          for (var kind = 0; kind < tokenKinds; kind++) {
            final last = countOf(kind, players) - 1;
            final Stature(:rim, :step) = look.statureOf(resourceOf(kind))!;
            final lift = layout.pileLift(kind, last);
            final under = [
              for (var level = 0; level < last; level++)
                if (lift - layout.pileLift(kind, level) <
                    step * layout.token * 1.5)
                  layout.pileToken(kind, level).center,
            ];
            expect(under, hasLength(countOf(kind, players) == 5 ? 4 : 3));
            // As it is higher it is seen further off than it is. Less than half of that is
            // left.
            final middle =
                under.reduce((a, b) => a + b) / under.length.toDouble();
            final high = lift + rim * layout.token;
            final from = topOf(middle, high - step * layout.token);
            final top = layout.pileToken(kind, last).center;
            expect(
              (topOf(top, high) - from).distance,
              lessThan((topOf(middle, high) - from).distance / 2),
              reason: '$reason: $kind',
            );
          }
        });
      },
    );

    test(
      'hide nothing of the cards, and no more than its edge of a patron',
      () {
        everywhere((layout, look, size, players, reason) {
          final market = layout.decks.last.expandToInclude(
            layout.cards.first.last,
          );
          for (var kind = 0; kind < tokenKinds; kind++) {
            for (var level = 0; level < countOf(kind, players); level++) {
              final seen = seenOf(layout, look, kind, level);
              final what = '$reason: $kind/$level at ${seen.getBounds()}';
              expect(
                seen.getBounds().overlaps(market),
                isFalse,
                reason: '$what over the market $market',
              );
              for (final patron in layout.patrons) {
                final inside = patron.deflate(patron.width * 0.13);
                expect(
                  shared(seen, Path()..addRect(inside)).isEmpty,
                  isTrue,
                  reason: '$what over $patron',
                );
              }
            }
          }
        });
      },
    );

    test('hide some of each other only where they would be too small without that, and '
        'where there are several side by side', () {
      everywhere((layout, look, size, players, reason) {
        final abreast = layout.clusters.abreast;
        if (abreast > 1 && layout.token <= layout.card.width * 0.4) return;
        final all = [
          for (var kind = 0; kind < tokenKinds; kind++)
            around([
              for (var level = 0; level < countOf(kind, players); level++)
                seenOf(layout, look, kind, level).getBounds(),
            ]),
        ];
        for (var far = 0; far < tokenKinds; far++) {
          for (var near = 0; near < tokenKinds; near++) {
            if (near ~/ abreast <= far ~/ abreast) continue;
            expect(
              all[near].top,
              greaterThan(all[far].bottom),
              reason: '$reason: $near at ${all[near]}, $far at ${all[far]}',
            );
          }
        }
      });
    });

    /// Whether what is seen at a point of the table is the label with a number, to the very
    /// edge of that or [but] for so much of it.
    bool isLabel(
      BoardLayout layout,
      int kind,
      int count,
      Offset at, {
      double but = 0,
    }) {
      final label = layout.countAt(kind, count);
      final seen = layout.camera.project(at, 0);
      return (seen - label.center).distance < label.width / 2 * (1 - but);
    }

    test('are tapped where they are seen, and nowhere else, however many there are', () {
      final random = Random(7);
      everywhere((layout, look, size, players, reason) {
        final full = [
          for (var kind = 0; kind < tokenKinds; kind++) countOf(kind, players),
        ];
        for (final many in [
          full,
          for (var i = 0; i < 3; i++)
            [for (final count in full) random.nextInt(count + 1)],
        ]) {
          final reaches = layout.reaches(
            many,
            (kind) => look.tokenShade(resourceOf(kind)).corners,
          );
          // As they are drawn, one over another.
          final there = [
            for (final (kind, count) in many.indexed)
              for (var level = 0; level < count; level++)
                (
                  kind,
                  level,
                  depth: layout.depthOf(InPile(kind, level)),
                  seen: seenOf(layout, look, kind, level),
                ),
          ]..sort((a, b) => a.depth.compareTo(b.depth));
          for (final (kind, level, depth: _, seen: _) in there) {
            final foot = layout.pileToken(kind, level).center;
            final lift = layout.pileLift(kind, level);
            final rim = look.statureOf(resourceOf(kind))!.rim * layout.token;
            // Where what is in it would be seen, and the middle of its side.
            for (final height in [lift + rim, lift + rim / 2]) {
              final at = layout.camera.topOf(foot, height);
              // The labels are over all of them.
              bool under(int kind, {double but = 0}) =>
                  isLabel(layout, kind, many[kind], at, but: but);
              final kinds = [for (var i = 0; i < tokenKinds; i++) i];
              // Nobody can tell what is right at the edge of one.
              if (kinds.any((i) => under(i) != under(i, but: 0.04))) continue;
              final seen =
                  kinds.where(under).firstOrNull ??
                  there.lastWhere((token) => token.seen.contains(at)).$1;
              for (var other = 0; other < tokenKinds; other++) {
                expect(
                  reaches[other].contains(at),
                  other == seen,
                  reason:
                      '$reason, $many: $kind/$level at $height, $other, where $seen '
                      'is seen',
                );
              }
            }
          }
          // Not over what else can be tapped there.
          for (final thing in [
            ...layout.decks,
            for (final row in layout.cards) ...row,
          ]) {
            for (final reach in reaches) {
              expect(
                shared(
                  reach,
                  Path()..addRect(thing.deflate(thing.width * 0.02)),
                ).isEmpty,
                isTrue,
                reason: reason,
              );
            }
          }
        }
      });
    });

    test('have their number by them, at least as large as what a card costs. It can lie '
        'over the outer ones where there are numbers on both sides, and hides nothing of '
        'what is in them anywhere else. A tap on it takes one of them', () {
      everywhere((layout, look, size, players, reason) {
        final many = [
          for (var kind = 0; kind < tokenKinds; kind++) countOf(kind, players),
        ];
        final reaches = layout.reaches(
          many,
          (kind) => look.tokenShade(resourceOf(kind)).corners,
        );
        final labels = [
          for (final (kind, count) in many.indexed) layout.countAt(kind, count),
        ];
        final far = layout.camera.scaleAt(Offset.zero, 0);
        // The middle of all that is in one of them, wherever that is seen.
        final there = [
          for (final (kind, count) in many.indexed)
            for (var level = 0; level < count; level++)
              (
                kind: kind,
                onTop: level == count - 1,
                depth: layout.depthOf(InPile(kind, level)),
                seen: seenOf(layout, look, kind, level),
                what: layout.camera.topOf(
                  layout.pileToken(kind, level).center,
                  layout.pileLift(kind, level) +
                      look.statureOf(resourceOf(kind))!.rim * layout.token,
                ),
              ),
        ];
        final contents = [
          for (final one in there)
            if (!there.any(
              (other) =>
                  other.depth > one.depth && other.seen.contains(one.what),
            ))
              one,
        ];
        expect(contents.length, greaterThanOrEqualTo(tokenKinds));
        for (final (kind, label) in labels.indexed) {
          expect(label.width, closeTo(label.height, 0.001));
          expect(
            label.width,
            greaterThan(max(12.99, layout.card.width * far * 0.279)),
            reason: reason,
          );
          expect(within(label, layout.view), isTrue, reason: '$reason: $kind');
          for (final (other, another) in labels.indexed) {
            if (other == kind) continue;
            expect(
              (another.center - label.center).distance,
              greaterThan((another.width + label.width) / 2),
              reason: '$reason: $kind and $other',
            );
          }
          final at = layout.camera.unproject(label.center);
          for (final (other, reach) in reaches.indexed) {
            expect(
              reach.contains(at),
              other == kind,
              reason: '$reason: the number of $kind, and $other',
            );
          }
          final hidden = [
            for (final one in contents)
              if (isLabel(layout, kind, many[kind], one.what)) one,
          ];
          final most = layout.clusters.countedRight(1) ? 1 : 0;
          expect(
            hidden.length,
            lessThanOrEqualTo(most),
            reason: '$reason: what is behind that of $kind',
          );
          for (final one in hidden) {
            expect(one.kind, kind, reason: reason);
            expect(one.onTop, isFalse, reason: '$reason: the top one of $kind');
          }
          // Not even close to a card, on the table that is seen there.
          for (final card in [for (final row in layout.cards) ...row]) {
            final seen = [
              for (final corner in [
                card.topLeft,
                card.topRight,
                card.bottomRight,
                card.bottomLeft,
              ])
                layout.camera.project(corner, 0),
            ];
            expect(
              shared(
                Path()..addPolygon(seen, true),
                Path()..addOval(label.inflate(1)),
              ).isEmpty,
              isTrue,
              reason: '$reason: $kind and the card at $card',
            );
          }
        }
      });
    });

    test('have their number at the left, but where two of them are side by side beside '
        'the market the right one has it at the right. The last one that is left of '
        'them is next to it', () {
      everywhere((layout, look, size, players, reason) {
        final Clusters(:place, :abreast) = layout.clusters;
        for (var kind = 0; kind < tokenKinds; kind++) {
          final right =
              place == ClusterPlace.beside && abreast == 2 && kind.isOdd;
          expect(layout.clusters.countedRight(kind), right, reason: reason);
          final label = layout.countAt(kind, 1).center;
          Offset foot(int kind, int level) =>
              layout.camera.project(layout.pileToken(kind, level).center, 0);
          for (var level = 0; level < countOf(kind, players); level++) {
            expect(
              foot(kind, level).dx,
              right ? lessThan(label.dx) : greaterThan(label.dx),
              reason: '$reason: $kind/$level',
            );
          }
          final middle = around([
            for (var level = 0; level < countOf(kind, players); level++)
              layout.pileToken(kind, level),
          ]).center;
          expect(
            layout.pileToken(kind, 0).center.dx,
            right ? greaterThan(middle.dx) : lessThan(middle.dx),
            reason: '$reason: $kind',
          );
          if (place == ClusterPlace.under) continue;
          for (var other = 0; other < tokenKinds; other++) {
            if (other == kind) continue;
            for (var level = 0; level < countOf(other, players); level++) {
              expect(
                (foot(other, level) - label).distance,
                greaterThan((foot(kind, 0) - label).distance * 1.1),
                reason: '$reason: $other/$level is near the number of $kind',
              );
            }
          }
        }
      });
    });

    test('have their numbers beside the market in lines that go the same way as the '
        'sides of the cards, with as much room before them as beyond them', () {
      everywhere((layout, look, size, players, reason) {
        final Clusters(:place, :abreast) = layout.clusters;
        if (place == ClusterPlace.under) return;
        final labels = [
          for (var kind = 0; kind < tokenKinds; kind++) layout.countAt(kind, 1),
        ];
        final behind = [
          for (final label in labels) layout.camera.unproject(label.center),
        ];
        for (var kind = 0; kind < tokenKinds; kind++) {
          expect(
            behind[kind].dx,
            closeTo(behind[kind % abreast].dx, layout.token * 0.05),
            reason: '$reason: $kind',
          );
          expect(
            labels[kind].center.dy,
            closeTo(labels[kind - kind % abreast].center.dy, 0.01),
            reason: '$reason: $kind',
          );
        }
        if (abreast == 1) return;
        // They are not to be right at the edge of the screen, nor of a card.
        final market = layout.cards.first.last.right;
        final before = [
          for (var kind = 0; kind < tokenKinds; kind += 2)
            labels[kind].left -
                layout.camera.project(Offset(market, behind[kind].dy), 0).dx,
        ].reduce(min);
        final beyond = size.width - labels.last.right;
        expect(before, closeTo(beyond, layout.gap * 0.5), reason: reason);
      });
    });

    test('have the next one to be taken of each where it is seen, whatever there is of '
        'the others', () {
      everywhere((layout, look, size, players, reason) {
        for (var kind = 0; kind < tokenKinds; kind++) {
          for (var level = 0; level < countOf(kind, players); level++) {
            final what = layout.camera.topOf(
              layout.pileToken(kind, level).center,
              layout.pileLift(kind, level) +
                  look.statureOf(resourceOf(kind))!.rim * layout.token,
            );
            for (var other = 0; other < tokenKinds; other++) {
              if (other == kind) continue;
              for (var i = 0; i < countOf(other, players); i++) {
                if (layout.depthOf(InPile(other, i)) <
                    layout.depthOf(InPile(kind, level))) {
                  continue;
                }
                expect(
                  seenOf(layout, look, other, i).contains(what),
                  isFalse,
                  reason: '$reason: $kind/$level is behind $other/$i',
                );
              }
            }
          }
        }
      });
    });

    test('are large on a screen on its side, and larger still on a tablet. On a phone they '
        'give way to the patrons, but numbers on both sides take nothing from them', () {
      everywhere((layout, look, size, players, reason) {
        final phone = phones.contains(size);
        if (!phone && !layout.clusters.countedRight(1)) return;
        final least = !phone
            ? 0.35
            : players == 2
            ? 0.32
            : 0.28;
        expect(
          layout.token / layout.card.width,
          greaterThan(least),
          reason: reason,
        );
      });
    });

    test(
      'leave the cards about as large as piles of chips do, and a phone shared '
      'out in the same way',
      () {
        everywhere((layout, look, size, players, reason) {
          final piles = layoutFor(size, players);
          if (phones.contains(size) || upright.contains(size)) {
            expect(layout.sharing, piles.sharing, reason: reason);
          }
          expect(
            layout.card.width,
            greaterThan(piles.card.width * 0.85),
            reason: reason,
          );
        });
      },
    );
  });

  test(
    'a draw pile stands half in the table. It is thicker the more cards are in '
    'it, and its front, which is the back of the first card, stays where it is',
    () {
      for (final vessels in tokens) {
        final layout = layoutFor(const Size(915, 412), 2, vessels: vessels);
        expect(layout.deckHigh, closeTo(layout.card.width / 2, 0.001));
        expect(layout.deckThickness(0), 0);
        expect(layout.deckThickness(1), layout.cardThickness);
        expect(layout.deckThickness(41), greaterThan(layout.deckThickness(20)));
        for (var tier = 1; tier <= tierCount; tier++) {
          final front = layout.pileOf(tier, 1).right;
          for (final cards in [1, 7, 20, 41]) {
            final pile = layout.pileOf(tier, cards);
            expect(pile.right, front);
            expect(pile.width, closeTo(layout.deckThickness(cards), 0.001));
            expect(within(pile, layout.deckSlot(tier)), isTrue);
            // The first card stands there on its edge, with its back to the market.
            final pose = layout.poseOf(OnDeck(tier, cards), PieceType.card);
            expect(pose.centre, pile.centerRight);
            expect((pose.turned, pose.over), (0.5, const Offset(-1, 0)));
            expect(pose.isOnEdge, isTrue);
            // It is as high as the pile, and the rest of it is out of sight.
            expect(
              pose.lift + layout.cardThickness + layout.card.width / 2,
              closeTo(layout.deckHigh, 0.001),
            );
            expect(
              layout.card.width - pose.sunk,
              closeTo(layout.deckHigh, 0.001),
            );
          }
        }
      }
    },
  );

  group('the number of cards in a draw pile', () {
    void everywhere(
      void Function(
        BoardLayout layout,
        Size size,
        int players,
        Look? vessels,
        String on,
      )
      check,
    ) {
      for (final size in sizes) {
        for (final (players, vessels) in tables) {
          final on = '$size, $players players, ${vessels?.name ?? 'chips'}';
          check(
            layoutFor(size, players, vessels: vessels),
            size,
            players,
            vessels,
            on,
          );
        }
      }
    }

    /// What is seen of the label with it, or of that but for its [edge], which is a share of
    /// how wide it is.
    Path labelOf(BoardLayout layout, int tier, [double edge = 0]) {
      final label = layout.deckCountAt(tier);
      return Path()..addRect(label.deflate(label.width * edge));
    }

    /// Whether more than its edge is over the pile.
    bool isOver(BoardLayout layout, int tier) =>
        !shared(seenPile(layout, tier), labelOf(layout, tier, 0.22)).isEmpty;

    test('is to the left of it, by its near end, as large as what a card costs. It '
        'hides a little of the piles at most, and nothing else', () {
      everywhere((layout, size, players, vessels, on) {
        final far = layout.camera.scaleAt(Offset.zero, 0);
        for (var tier = 1; tier <= tierCount; tier++) {
          final label = layout.deckCountAt(tier);
          final reason = '$on: that of tier $tier';
          expect(label.width, closeTo(label.height * cardShape, 0.001));
          expect(
            label.width,
            greaterThan(max(12.99, layout.card.width * far * 0.279)),
            reason: reason,
          );

          // It is right beside its own pile, or over the edge of that.
          final own = seenPile(layout, tier);
          expect(own.contains(label.center), isFalse, reason: reason);
          expect(
            shared(
              own,
              Path()..addRect(label.inflate(label.width * 0.5)),
            ).width,
            greaterThan(0),
            reason: '$reason is far away',
          );
          expect(
            label.center.dy,
            greaterThan(own.getBounds().center.dy),
            reason: reason,
          );
          // The first card has its back to the market. None of that is hidden.
          final Rect(:topRight, :bottomRight) = layout.pileOf(tier, 1);
          final back = Path()
            ..addPolygon([
              layout.camera.project(topRight),
              layout.camera.project(bottomRight),
              layout.camera.project(bottomRight, layout.deckHigh),
              layout.camera.project(topRight, layout.deckHigh),
            ], true);

          final edge = isOver(layout, 1) ? 0.3 : 0.12;
          expect(
            shared(back, labelOf(layout, tier, edge)).isEmpty,
            isTrue,
            reason: '$reason is over the back of the first card',
          );

          final MoveButtons(:first, :second, :cancel) = layout.buttons;
          final apartFrom = <(String, Rect)>[
            ('a hand', around(layout.panels)),
            for (final button in layout.corner) ('the corner', button),
            for (final button in [first, second, cancel])
              ('the buttons', layout.reachOf(button)),
            for (final StageSpots(:count, :card, :wild, :tokens)
                in layout.stages) ...[
              ('the number of tokens', count),
              ('the staged card', card),
              ('what is staged with it', layout.stagedIn(wild, wildKind)),
              for (final spot in tokens)
                for (final kind in Resource.values)
                  ('a staged token', layout.stagedIn(spot, kind.index)),
            ],
            for (final row in layout.cards)
              for (final card in row) ('a card', seen(layout, card)),
            for (final patron in layout.patrons)
              ('a patron', seen(layout, patron, layout.patronThickness)),
            for (var other = 1; other <= tierCount; other++)
              if (other != tier)
                ('that of tier $other', layout.deckCountAt(other)),
            for (var kind = 0; kind < tokenKinds; kind++) ...[
              ('a number', layout.countAt(kind, countOf(kind, players))),
              for (var level = 0; level < countOf(kind, players); level++)
                (
                  'a token',
                  seen(
                    layout,
                    layout.pileToken(kind, level),
                    vessels == null
                        ? (level + 1) * layout.tokenThickness
                        : heightOf(layout, vessels, kind, level),
                  ),
                ),
            ],
          ];
          expect(
            within(label, Offset.zero & size),
            isTrue,
            reason: '$reason is at $label',
          );
          for (final (what, place) in apartFrom) {
            expect(
              shared(Path()..addRect(place), labelOf(layout, tier)).isEmpty,
              isTrue,
              reason: '$reason at $label is over $what at $place',
            );
          }
        }
      });
    });

    test('is over the pile only where there is no room to spare, also not between the '
        'cards', () {
      var short = 0;
      everywhere((layout, size, players, vessels, on) {
        if (!isOver(layout, 1)) return;
        short++;
        final [first, second, ...] = layout.cards.first;
        expect(
          second.left - first.right,
          lessThan(layout.card.width * 0.13),
          reason: on,
        );
      });
      expect(short, greaterThan(0));
    });

    test('can be tapped as the pile can, while there is one', () {
      everywhere((layout, size, players, vessels, on) {
        final full = layout.deckReaches(fullDecks);
        for (var tier = 1; tier <= tierCount; tier++) {
          final label = layout.deckCountAt(tier);
          final pile = layout.deckSlot(tier).center;
          final without = layout.deckReaches([
            for (final (i, cards) in fullDecks.indexed)
              i == tier - 1 ? 0 : cards,
          ]);
          // In the middle, and all round just within its edge.
          final points = [
            for (final (x, y) in const [
              (0, 0),
              (-1, 0),
              (-1, -1),
              (0, -1),
              (1, -1),
              (1, 0),
              (1, 1),
              (0, 1),
              (-1, 1),
            ])
              label.center + Offset(x * label.width, y * label.height) * 0.47,
          ].map(layout.camera.unproject).toList();
          for (var other = 1; other <= tierCount; other++) {
            final reason = '$on: tier $tier, and the pile of tier $other';
            for (final at in points) {
              expect(
                full[other - 1].contains(at),
                other == tier,
                reason: reason,
              );
            }
            expect(full[other - 1].contains(pile), other == tier);
          }
          expect(
            without[tier - 1].contains(points[1]),
            isFalse,
            reason: '$on: tier $tier is empty',
          );
        }
      });
    });
  });

  test(
    'the board that the draw piles of Plunder stand in lies clear of all else, '
    'on every screen',
    () {
      final plunder = looks.whereType<Plunder>().single;
      for (final size in sizes) {
        for (var players = 2; players <= 4; players++) {
          final layout = layoutFor(size, players, vessels: plunder);
          final rack = Rack(layout);
          final Rect(:left, :top, :right, :bottom) = rack.board;
          final reason = '$size, $players players';
          final wide = layout.card.width;
          for (var tier = 1; tier <= tierCount; tier++) {
            expect(within(layout.deckSlot(tier), rack.board), isTrue);
            // A little of the deck is seen between it and the cards.
            expect(
              layout.cards[tier - 1].first.left - right,
              greaterThan(wide * 0.02),
              reason: reason,
            );
          }
          for (final patron in layout.patrons) {
            expect(patron.overlaps(rack.board), isFalse, reason: reason);
          }

          // And of what is flat on the screen, and the tokens as high as they are.
          final seenBoard = Path()
            ..addPolygon([
              for (final corner in [
                Offset(left, top),
                Offset(right, top),
                Offset(right, bottom),
                Offset(left, bottom),
              ])
                layout.camera.project(corner, rack.high),
            ], true);

          for (final (name, place) in [
            for (final hand in layout.panels) ('a hand', hand),
            for (final button in layout.corner) ('the corner', button),
            for (final StageSpots(:count, :card, :wild, :tokens)
                in layout.stages)
              for (final spot in [count, card, wild, ...tokens])
                ('what is staged', spot),
            for (var kind = 0; kind <= wildKind; kind++)
              for (var level = 0; level < countOf(kind, players); level++)
                (
                  'a token',
                  seen(
                    layout,
                    layout.pileToken(kind, level),
                    heightOf(layout, plunder, kind, level),
                  ),
                ),
          ]) {
            final both = Path.combine(
              PathOperation.intersect,
              seenBoard,
              Path()..addRect(place),
            );
            expect(both.getBounds().isEmpty, isTrue, reason: '$reason: $name');
          }
          // All of it is seen.
          expect(
            within(seenBoard.getBounds(), Offset.zero & size),
            isTrue,
            reason: '$reason: ${seenBoard.getBounds()}',
          );
        }
      }
    },
  );

  test('the light comes from the far right, so that no draw pile throws its '
      'shadow on the cards', () {
    expect(lightSlant.dx, lessThan(0));
    expect(lightSlant.dy, greaterThan(0));
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        final layout = layoutFor(size, players, vessels: vessels);
        for (var tier = 1; tier <= tierCount; tier++) {
          final pile = Shade.box(layout.pileOf(tier, 41), layout.deckHigh);
          final shadow = pile.reach(Offset.zero, 1, 0);
          for (final row in layout.cards) {
            expect(
              shadow.right,
              lessThan(row.first.left),
              reason: '$size, $players players, ${vessels?.name}',
            );
          }
        }
      }
    }
  });

  test(
    'a card comes straight up out of its draw pile before anything else, and '
    'goes straight down into it after everything else',
    () {
      for (final vessels in tokens) {
        final layout = layoutFor(const Size(752, 360), 3, vessels: vessels);
        const deck = OnDeck(2, 26);
        const slot = InMarket(2, 1);
        Pose at(Place from, Place to, double progress) =>
            layout.poseBetween(PieceType.card, from, to, progress);
        final there = layout.poseOf(deck, PieceType.card);
        expect(there.sunk, greaterThan(0));
        for (var i = 0; i <= 100; i++) {
          final up = at(deck, slot, i / 100);
          final down = at(slot, deck, 1 - i / 100);
          for (final pose in [up, down]) {
            if (pose.sunk > 0) {
              expect(pose.centre, there.centre);
              expect(pose.turned, 0.5);
              // Its upper edge goes up as what is out of sight gets less.
              expect(
                pose.lift + pose.sunk,
                closeTo(there.lift + there.sunk, 0.01),
              );
            }
          }
          expect((up.centre - down.centre).distance, lessThan(0.01));
          expect(up.turned, closeTo(down.turned, 0.001));
          expect(up.over, down.over);
        }
        expect(at(deck, slot, 0.5).sunk, 0);
        expect(at(deck, slot, 1).turned, 0);
        expect(at(slot, deck, 1).sunk, there.sunk);
      }
    },
  );

  test('whatever goes over a draw pile on its way is above it', () {
    for (final vessels in tokens) {
      var over = 0;
      for (final (size, players) in [
        (const Size(752, 360), 2),
        (const Size(752, 360), 4),
        (const Size(412, 915), 3),
      ]) {
        final layout = layoutFor(size, players, vessels: vessels);
        for (final (type, from, to) in [
          for (var player = 0; player < players; player++) ...[
            for (var kind = 0; kind < tokenKinds; kind++)
              (PieceType.token, HeldTokens(player, kind), InPile(kind, 0)),
            for (var i = 0; i < takeLimit; i++)
              (PieceType.token, InPile(i, 0), AmongStaged(player, i)),
            for (var tier = 1; tier <= tierCount; tier++)
              for (var slot = 0; slot < marketSize; slot++)
                (
                  PieceType.card,
                  InMarket(tier, slot),
                  OnStage(player, faceUp: true),
                ),
            (PieceType.patron, const InLine(0), HeldPatrons(player)),
          ],
        ]) {
          for (var i = 1; i < 100; i++) {
            final pose = layout.poseBetween(type, from, to, i / 100);
            for (final deck in layout.decks) {
              if (!deck.contains(pose.centre)) continue;
              over++;
              expect(
                pose.lift,
                greaterThan(layout.deckHigh),
                reason: '$from -> $to at $i%, $size, ${vessels?.name}',
              );
            }
          }
        }
      }
      expect(over, greaterThan(100));
    }
  });

  for (final vessels in tokens) {
    test('every place is somewhere on the screen'
        '${vessels == null ? '' : ', with the tokens of ${vessels.name}'}', () {
      const size = Size(915, 412);
      final layout = layoutFor(size, 4, vessels: vessels);
      final screen = Offset.zero & size;
      final spread = ScoreSpread([
        [1, 0, 2, 1],
        [0, 0, 0, 0],
        [0, 1, 0, 0],
        [2, 4, 1, 0],
      ]);
      final places = <(Place, PieceType)>[
        (const OnDeck(1, 41), PieceType.card),
        (const InMarket(3, 3), PieceType.card),
        (const OnStage(1, faceUp: true), PieceType.card),
        (const OnShow(2, 3), PieceType.card),
        (const OffDeck(3, 5, 0, 2), PieceType.card),
        (const OffDeck(1, 30, 8, 9), PieceType.card),
        (const HeldCards(3, Resource.black), PieceType.card),
        (const HeldReserved(2, 2, 3), PieceType.card),
        (const InLine(4), PieceType.patron),
        (const HeldPatrons(1), PieceType.patron),
        (const InPile(wildKind, 4), PieceType.token),
        (const HeldTokens(0, wildKind), PieceType.token),
        (const AmongStaged(2, 0), PieceType.token),
        (const WithStaged(2), PieceType.token),
        (OnScores(3, 1, 2, spread), PieceType.card),
        (OnScores(0, ScoreSpread.patrons, 0, spread), PieceType.patron),
      ];
      for (final (place, type) in places) {
        final pose = layout.poseOf(place, type);
        final shown = layout.camera.project(pose.centre, pose.lift);
        expect(screen.contains(shown), isTrue, reason: '$place');
        expect(pose.scale, greaterThan(0), reason: '$place');
        // What is in a hand is not drawn as a piece.
        expect(pose.opacity, place is InHand ? 0 : 1, reason: '$place');
        // What is off the table is held up to face the viewer.
        final offTable =
            place is InHand ||
            place is OnStage ||
            place is OnShow ||
            place is OnScores ||
            place is AmongStaged ||
            place is WithStaged;
        expect(pose.facing, offTable ? 1 : 0, reason: '$place');
      }
      // Cards stand on edge in a draw pile, and lie face down in a hand's reserve.
      expect(layout.poseOf(const OnDeck(1, 5), PieceType.card).turned, 0.5);
      const held = HeldReserved(0, 0, 3);
      expect(layout.poseOf(held, PieceType.card).turned, 1);
      // It is turned there as the fan is.
      expect(layout.poseOf(held, PieceType.card).tilt, lessThan(0));
      expect(layout.poseOf(const InMarket(1, 0), PieceType.card).turned, 0);
      // A piece lands in a hand where the symbol it joins is seen, and at
      // the size of that symbol.
      final dot = layout.hand.tokens[2].shift(layout.panels[1].topLeft);
      final landed = layout.poseOf(const HeldTokens(1, 2), PieceType.token);
      final at = layout.camera.project(landed.centre);
      expect(at.dx, closeTo(dot.center.dx, 0.001));
      expect(at.dy, closeTo(dot.center.dy, 0.001));
      expect(
        landed.scale * layout.token * layout.camera.scaleAt(landed.centre),
        closeTo(dot.width, 0.001),
      );
      // The same goes for what is staged, for each player, and for the cards a
      // player looks at: they are seen where the layout says they are, and as
      // large.
      for (final (place, type, width, spot) in [
        for (var player = 0; player < 4; player++) ...[
          (
            OnStage(player, faceUp: true),
            PieceType.card,
            layout.card.width,
            layout.stages[player].card,
          ),
          (
            WithStaged(player),
            PieceType.token,
            layout.token,
            layout.stages[player].wild,
          ),
          for (var i = 0; i < takeLimit; i++)
            (
              AmongStaged(player, i),
              PieceType.token,
              layout.token,
              layout.stages[player].tokens[i],
            ),
        ],
        (
          const OnShow(0, 2),
          PieceType.card,
          layout.card.width,
          layout.shown(0, 2),
        ),
        (
          OnScores(3, 1, 2, spread),
          PieceType.card,
          layout.card.width,
          layout.scored(OnScores(3, 1, 2, spread)).spot,
        ),
        (
          OnScores(0, ScoreSpread.patrons, 0, spread),
          PieceType.patron,
          layout.patronSize.width,
          layout.scored(OnScores(0, ScoreSpread.patrons, 0, spread)).spot,
        ),
      ]) {
        final pose = layout.poseOf(place, type);
        final lies = layout.camera.project(pose.centre);
        expect(lies.dx, closeTo(spot.center.dx, 0.001), reason: '$place');
        expect(lies.dy, closeTo(spot.center.dy, 0.001), reason: '$place');
        expect(
          pose.scale * width * layout.camera.scaleAt(pose.centre),
          closeTo(spot.width, 0.001),
          reason: '$place',
        );
        expect(pose.facing, 1, reason: '$place');
        expect(pose.turned, 0, reason: '$place');
      }
      final staged = layout.poseOf(
        const OnStage(0, faceUp: false),
        PieceType.card,
      );
      expect(staged.turned, 1);
      expect(staged.opacity, 1);
      // It is clear of what is behind it, and throws a shadow there.
      expect(staged.ground, lessThan(staged.lift));
    });
  }

  test('a piece on its way rises from the table, turns over in the air, '
      'turns up to face the viewer and fades into the hand', () {
    final layout = layoutFor(const Size(915, 412), 2);
    final from = layout.poseOf(const InMarket(1, 0), PieceType.card);
    final to = layout.poseOf(const HeldReserved(0, 0, 1), PieceType.card);
    Pose at(double progress) =>
        Pose.between(from, to, progress, hop: layout.hopOf(PieceType.card));

    expect(at(0).centre, from.centre);
    expect(at(0).lift, 0);
    expect(at(0).turned, 0);
    expect(at(0).facing, 0);
    expect(at(0).opacity, 1);
    expect(at(0.5).lift, closeTo(layout.hopOf(PieceType.card), 0.001));
    // Its shadow stays on the table while it is in the air.
    expect(at(0.5).ground, 0);
    expect(at(0.5).turned, closeTo(0.5, 0.001));
    expect(at(0.5).facing, closeTo(0.5, 0.001));
    expect(at(0.5).opacity, 1);
    expect(at(0.9).opacity, lessThan(1));
    expect(at(1).centre.dx, closeTo(to.centre.dx, 0.001));
    expect(at(1).lift, closeTo(0, 0.001));
    expect(at(1).turned, 1);
    expect(at(1).facing, 1);
    expect(at(1).opacity, 0);
    expect(at(1).scale, closeTo(to.scale, 0.001));
  });

  test('the table is as large as the view of it allows', () {
    for (final size in sizes) {
      final layout = layoutFor(size, 2);
      final room = Camera.roomIn(layout.view.size);
      expect(layout.table.width, closeTo(room.width, 0.001));
      expect(layout.table.height, lessThanOrEqualTo(room.height + 0.001));
      // Its near edge runs from side to side of the view.
      final nearLeft = layout.camera.project(layout.table.bottomLeft);
      final nearRight = layout.camera.project(layout.table.bottomRight);
      expect(nearLeft.dx, closeTo(layout.view.left, 0.001));
      expect(nearRight.dx, closeTo(layout.view.right, 0.001));
    }
  });
}
