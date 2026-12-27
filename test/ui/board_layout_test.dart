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

import '../game/data_test.dart' show shippedData;

void main() {
  // Phones on their side, tablets, a desktop window and two awkward ones.
  const sizes = [
    Size(640, 360),
    Size(780, 360),
    Size(915, 412),
    Size(1024, 768),
    Size(1280, 800),
    Size(1920, 1080),
    Size(500, 400),
  ];

  final data = shippedData();

  /// With chips in piles, or with the [vessels] of a look in clusters.
  BoardLayout layoutFor(
    Size size,
    int players, {
    int cornerCount = 2,
    Look? vessels,
  }) => BoardLayout(
    size,
    playerCount: players,
    patronCount: players + 1,
    cornerCount: cornerCount,
    clusters: vessels == null
        ? null
        : Clusters.ways(
            data.setupFor(players),
            coloured: vessels.statureOf(Resource.white)!,
            wild: vessels.statureOf(null)!,
            wildFooting: vessels.wildFooting,
          ),
  );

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

  /// How much of the table a token takes up, and how high all of it is. A chip is only
  /// told how high its pile is when a game for four begins.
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
  const fullDecks = [41, 26, 16];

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

  bool patronsInRow(BoardLayout layout) =>
      layout.patrons[0].top == layout.patrons[1].top;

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

  for (final size in sizes) {
    for (var players = 2; players <= 4; players++) {
      for (final vessels in tokens) {
        final name =
            '${size.width.round()}x${size.height.round()} with $players players'
            '${vessels == null ? '' : ' and the tokens of ${vessels.name}'}';

        /// Everything that lies on the table, with how high it stands.
        Map<String, (Rect, double)> onTable(BoardLayout layout) => {
          for (var t = 0; t < tierCount; t++)
            'deck ${t + 1}': (
              layout.decks[t],
              layout.deckThickness(fullDecks[t]),
            ),
          for (var t = 0; t < tierCount; t++)
            for (var s = 0; s < marketSize; s++)
              'card ${t + 1}/$s': (layout.cards[t][s], layout.cardThickness),
          for (var i = 0; i <= players; i++)
            'patron $i': (layout.patrons[i], layout.patronThickness),
          // A pile as high as it is at the start of a game for four, or each vessel
          // of a cluster.
          for (var kind = 0; kind < tokenKinds; kind++)
            if (vessels != null)
              for (var level = 0; level < countOf(kind, players); level++)
                'supply $kind/$level': (
                  layout.pileToken(kind, level),
                  heightOf(layout, vessels, kind, level),
                )
            else
              'supply $kind': (
                layout.pileToken(kind, 0),
                7 * layout.tokenThickness,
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
              final overlap = things[names[a]]!.$1.intersect(
                things[names[b]]!.$1,
              );
              expect(
                overlap.width <= 0 || overlap.height <= 0,
                isTrue,
                reason: '${names[a]} overlaps ${names[b]}',
              );
            }
          }
        });

        test('the table is seen whole, beside the hands, on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          final screen = Offset.zero & size;
          expect(within(layout.view, screen), isTrue);
          for (var i = 0; i < players; i++) {
            final panel = layout.panels[i];
            expect(within(panel, screen), isTrue, reason: 'hand $i $panel');
            final overlap = panel.intersect(layout.view);
            expect(
              overlap.width <= 0 || overlap.height <= 0,
              isTrue,
              reason: 'hand $i lies over the table',
            );
          }
          // Whatever stands on the table shows inside the view, to its top:
          // only a tall thing at the very edge may lean a little past it.
          final things = onTable(layout);
          for (final name in things.keys) {
            final (rect, height) = things[name]!;
            final shown = seen(layout, rect, height);
            expect(
              within(shown, layout.view, max(4, size.height * 0.012)),
              isTrue,
              reason: '$name is seen at $shown, outside ${layout.view}',
            );
          }
        });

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
              expect(button.height, lessThan(button.width * 1.2));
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
              final overlap = seen(layout, far, height).intersect(all);
              expect(
                overlap.width <= 0.5 || overlap.height <= 0.5,
                isTrue,
                reason: 'the buttons $all are over $name by ${overlap.size}',
              );
            });
            // They cost the cards nothing.
            expect(
              layout.card,
              layoutFor(size, players, vessels: vessels).card,
            );
          });
        }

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
          // The reserved cards are held in front of the avatar, as many as
          // there are, and over nothing else. One that can be afforded sticks
          // up, and leaves the name to be read.
          for (var count = 1; count <= reserveLimit; count++) {
            for (var i = 0; i < count; i++) {
              final reason = 'card $i of $count';
              final around = fanned(hand, i, count);
              expect(within(around, panel), isTrue, reason: reason);
              expect(
                around.top - hand.unit * 0.25,
                greaterThan(hand.name.bottom),
                reason: reason,
              );
              expect(
                around.top,
                greaterThan(hand.avatar.center.dy),
                reason: '$reason hides the face',
              );
              for (final part in [
                ...hand.bonuses,
                ...hand.tokens,
                hand.points,
              ]) {
                final overlap = part.intersect(around);
                expect(
                  overlap.width <= 0.5 || overlap.height <= 0.5,
                  isTrue,
                  reason: '$reason lies over $part',
                );
              }
            }
          }
          // What is said of a player is over the avatar, where it hides
          // nothing else.
          for (final sign in [hand.finished, hand.place, hand.first]) {
            expect(within(sign, hand.avatar), isTrue);
            expect(sign.height, lessThan(hand.avatar.height * 0.35));
          }
          expect(hand.first.overlaps(hand.finished), isFalse);
          expect(hand.first.overlaps(hand.place), isFalse);
          for (var a = 0; a < names.length; a++) {
            for (var b = a + 1; b < names.length; b++) {
              final overlap = parts[names[a]]!.intersect(parts[names[b]]!);
              expect(
                overlap.width <= 0.01 || overlap.height <= 0.01,
                isTrue,
                reason: '${names[a]} overlaps ${names[b]}',
              );
            }
          }
        });

        test('what a player stages lies beside their hand, as large as on the '
            'table, in the middle of the room there is on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          expect(layout.stages, hasLength(players));
          // The table, as it is seen at some height on the screen.
          double tableEdge(double y) {
            final at = layout.camera.unproject(Offset(0, y)).dy;
            final table = layout.table;
            return layout.camera
                .project(Offset(table.left, at.clamp(table.top, table.bottom)))
                .dx;
          }

          for (var player = 0; player < players; player++) {
            final spots = layout.stages[player];
            final panel = layout.panels[player];
            expect(spots.tokens, hasLength(takeLimit));
            // Everything that can be staged at once, with all that is seen of it. It
            // is the card alone, and the tokens together, that are by the middle of
            // the hand.
            Rect whole(Rect spot) => [
              for (final resource in Resource.values)
                layout.stagedIn(spot, resource.index),
            ].reduce((a, b) => a.expandToInclude(b));
            final tokens = [for (final spot in spots.tokens) whole(spot)];
            final groups = {
              'a card and a wild token': (
                [spots.card, layout.stagedIn(spots.wild, wildKind)],
                spots.card,
              ),
              'three tokens': (
                tokens,
                tokens.reduce((a, b) => a.expandToInclude(b)),
              ),
            };
            for (final MapEntry(key: what, value: (pieces, level))
                in groups.entries) {
              final all = pieces.reduce((a, b) => a.expandToInclude(b));
              final reason = '$what of player $player at $all';
              expect(within(all, Offset.zero & size), isTrue, reason: reason);
              // Clear of the hands, of the buttons and, below, of the table.
              for (final other in [
                ...layout.panels,
                if (layout.handsBelow) layout.view,
                layout.buttons.count,
                layout.buttons.first,
                layout.buttons.second,
                layout.buttons.cancel,
              ]) {
                final overlap = all.intersect(other);
                expect(
                  overlap.width <= 0.01 || overlap.height <= 0.01,
                  isTrue,
                  reason: '$reason is over $other',
                );
              }
              for (var a = 0; a < pieces.length; a++) {
                for (var b = 0; b < a; b++) {
                  expect(pieces[a].overlaps(pieces[b]), isFalse);
                }
              }
              if (layout.handsBelow) {
                // Over the hand, and over the middle of it unless that would
                // take it past the side of the screen.
                expect(all.bottom, lessThanOrEqualTo(panel.top));
                expect(all.top, greaterThan(layout.view.bottom));
                final wanted = panel.center.dx.clamp(
                  layout.panels.first.left + level.width / 2,
                  layout.panels.last.right - all.width + level.width / 2,
                );
                expect(level.center.dx, closeTo(wanted, 0.01), reason: reason);
              } else {
                // Level with the middle of the hand unless that would take
                // it past the top or bottom of the screen, and half way
                // between the hand and the table.
                final top = layout.panels.first.top;
                final highest = top + level.height / 2;
                final wanted = panel.center.dy.clamp(
                  highest,
                  max(
                    highest,
                    size.height - top - all.height + level.height / 2,
                  ),
                );
                expect(level.center.dy, closeTo(wanted, 0.01), reason: reason);
                expect(
                  level.left - panel.right,
                  closeTo(tableEdge(level.center.dy) - level.right, 0.01),
                  reason: reason,
                );
                expect(all.left, greaterThan(panel.right), reason: reason);
                // The table reaches furthest to the left at its near edge.
                for (final piece in pieces) {
                  expect(
                    piece.right,
                    lessThan(tableEdge(piece.bottom)),
                    reason: reason,
                  );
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
            final all = cards.reduce((a, b) => a.expandToInclude(b));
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
                expect(pose.centre, layout.cards[tier - 1][place - 1].center);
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
              expect(pose.lift, greaterThan(under.lift));
              expect(
                poseOf(OffDeck(tier, count - order, order, 60)).lift,
                pose.lift,
              );
              expect(
                within(layout.seenOffDeck(place), Offset.zero & size),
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
            expect(poseOf(first(0)).turned, 1);
            var before = poseOf(first(0));
            for (var step = 1; step <= (last + 1) * 50; step++) {
              final pose = poseOf(first(step / 50));
              final moved = pose.centre.dx - before.centre.dx;
              expect(moved, greaterThanOrEqualTo(0));
              expect(moved, lessThan(layout.card.width * 0.05));
              expect(pose.centre.dy, closeTo(deck.centre.dy, 0.001));
              expect(
                (pose.lift - before.lift).abs(),
                lessThan(layout.card.height * 0.08),
              );
              expect(pose.turned, lessThanOrEqualTo(before.turned));
              expect(before.turned - pose.turned, lessThan(0.12));
              // It turns over in the air and not in the pile, and lies flat
              // once it is beside the deck.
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

        test('the buttons are in a row under the table, large enough to hit, '
            'on $name', () {
          final layout = layoutFor(size, players, vessels: vessels);
          final buttons = layout.buttons;
          // From the left: the thing to do, what to do instead, the cross.
          final row = [buttons.first, buttons.second, buttons.cancel];
          for (var i = 0; i < row.length; i++) {
            final button = row[i];
            expect(button.width, greaterThanOrEqualTo(40));
            expect(button.height, greaterThanOrEqualTo(40));
            expect(button.top, buttons.first.top);
            expect(button.height, buttons.first.height);
            if (i > 0) expect(button.left, greaterThan(row[i - 1].right));
            // Under the whole of the table, and no further to either side.
            expect(button.left, greaterThanOrEqualTo(layout.view.left));
            expect(button.right, lessThanOrEqualTo(layout.view.right));
            expect(
              button.top,
              greaterThan(layout.camera.project(layout.table.bottomLeft).dy),
            );
            expect(button.bottom, lessThanOrEqualTo(size.height));
            for (final panel in layout.panels) {
              expect(button.overlaps(panel), isFalse);
            }
          }
          // The number of tokens is at the left end of the same row.
          final count = buttons.count;
          expect(count.left, greaterThanOrEqualTo(layout.view.left));
          expect(count.right, lessThan(buttons.first.left));
          expect(count.top, buttons.first.top);
          expect(count.height, buttons.first.height);
          expect(count.width, greaterThanOrEqualTo(50));
          // The two that make a move are alike.
          expect(buttons.first.width, buttons.second.width);
          expect(buttons.first.width, greaterThan(buttons.cancel.width));
        });
      }
    }
  }

  test('the top tier is the far row, and decks stand left of their cards', () {
    final layout = layoutFor(const Size(915, 412), 4);
    expect(layout.decks[2].top, lessThan(layout.decks[1].top));
    expect(layout.decks[1].top, lessThan(layout.decks[0].top));
    for (var t = 0; t < tierCount; t++) {
      expect(layout.decks[t].right, lessThan(layout.cards[t][0].left));
      expect(layout.cards[t][0].top, layout.decks[t].top);
      // A deck is a pile of cards: as large as the cards beside it.
      expect(layout.decks[t].size, layout.card);
      expect(layout.cards[t][0].size, layout.card);
    }
    // On the screen the far row is higher up, and smaller.
    final far = seen(layout, layout.cards[2][0]);
    final near = seen(layout, layout.cards[0][0]);
    expect(far.bottom, lessThan(near.top));
    expect(far.width, lessThan(near.width * 0.97));
  });

  test('the patrons lie in a row along the far edge, or one behind another '
      'down the right edge, beyond the supply', () {
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        final layout = layoutFor(size, players, vessels: vessels);
        final patrons = layout.patrons;
        expect(patrons, hasLength(players + 1));
        final inRow = patrons[1].top == patrons[0].top;
        final under = layout.clusters?.place == ClusterPlace.under;
        for (var i = 0; i < patrons.length; i++) {
          final patron = patrons[i];
          expect(patron.size, patrons[0].size);
          if (inRow) {
            if (!under) {
              expect(patron.right, lessThan(layout.piles.first.left));
            }
            // Beyond the far row of the market, over its width.
            expect(patron.bottom, lessThan(layout.cards[tierCount - 1][0].top));
            expect(patron.left, greaterThanOrEqualTo(layout.decks[0].left));
            expect(patron.right, lessThanOrEqualTo(layout.cards[0].last.right));
            if (i > 0) {
              expect(patron.top, patrons[0].top);
              expect(patron.left, greaterThan(patrons[i - 1].right));
            }
          } else {
            // Along the market: no further off than its far row, no nearer
            // than its near one.
            for (final pile in layout.piles) {
              if (!under) expect(patron.left, greaterThan(pile.right));
            }
            expect(
              patron.top,
              greaterThanOrEqualTo(layout.cards[tierCount - 1][0].top),
            );
            expect(patron.bottom, lessThanOrEqualTo(layout.cards[0][0].bottom));
            if (i > 0) {
              expect(patron.left, patrons[0].left);
              expect(patron.top, greaterThan(patrons[i - 1].bottom));
            }
          }
        }
      }
    }
  });

  test('there is a good space between things on the table, and around them '
      'all', () {
    for (final size in sizes) {
      for (final (players, vessels) in tables) {
        final layout = layoutFor(size, players, vessels: vessels);
        final reason = '$size, $players players, ${vessels?.name}';
        final w = layout.card.width;
        void apart(double space, double share) =>
            expect(space, greaterThan(w * share), reason: reason);
        final rows = [
          for (var t = 0; t < tierCount; t++)
            [layout.decks[t], ...layout.cards[t]],
        ];
        for (var t = 0; t < tierCount; t++) {
          for (var i = 1; i < rows[t].length; i++) {
            apart(rows[t][i].left - rows[t][i - 1].right, 0.12);
          }
          if (t > 0) apart(rows[t - 1][0].top - rows[t][0].bottom, 0.22);
        }
        for (var i = 1; i < layout.patrons.length; i++) {
          final (one, next) = (layout.patrons[i - 1], layout.patrons[i]);
          apart(max(next.left - one.right, next.top - one.bottom), 0.07);
        }
        // The market, the supply and the patrons are further apart than the
        // cards are.
        final market = rows[0][0].expandToInclude(rows[tierCount - 1].last);
        final supply = layout.piles.reduce((a, b) => a.expandToInclude(b));
        final patrons = layout.patrons.first.expandToInclude(
          layout.patrons.last,
        );
        apart(max(supply.left - market.right, supply.top - market.bottom), 0.3);
        apart(
          max(patrons.left - market.right, market.top - patrons.bottom),
          0.22,
        );
        apart(
          [
            patrons.left - supply.right,
            supply.left - patrons.right,
            supply.top - patrons.bottom,
          ].reduce(max),
          0.22,
        );
        final all = market.expandToInclude(supply).expandToInclude(patrons);
        // Vessels stand nearer to the edge than anything else.
        final around = vessels == null ? 0.17 : 0.12;
        apart(all.left - layout.table.left, around);
        apart(all.top - layout.table.top, 0.17);
        apart(layout.table.right - all.right, around);
        apart(layout.table.bottom - all.bottom, around);
      }
    }
  });

  test('a patron tile is square on every screen, wherever it lies, and of a '
      'size that goes with the cards', () {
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
            expect(patron.size, layout.patronSize, reason: reason);
          }
          expect(
            layout.patron,
            // Down the right edge they make way for the buttons in the
            // corner, however many those are.
            inInclusiveRange(layout.card.width * 0.7, layout.card.width),
            reason: reason,
          );
        }
      }
    }
  });

  test('the patrons go where the cards are larger for it: along the far '
      'edge on a high screen, down the right edge on a low and wide one', () {
    bool inRow(BoardLayout layout) =>
        layout.patrons[1].top == layout.patrons[0].top;
    expect(inRow(layoutFor(const Size(1024, 768), 2)), isTrue);
    expect(inRow(layoutFor(const Size(915, 412), 2)), isFalse);
  });

  test('the hands leave most of the screen to the table', () {
    for (final size in sizes) {
      for (var players = 2; players <= 4; players++) {
        final layout = layoutFor(size, players);
        final reason = '$size, $players players';
        if (layout.handsBelow) continue;
        // They take no more than a quarter of the width, but in a window much
        // narrower than any phone on its side.
        expect(
          layout.panels[0].width,
          lessThan(size.width * (size.width < 600 ? 0.34 : 0.255)),
          reason: reason,
        );
        // Their symbols can still be read. In a window narrower than a phone
        // on its side they are a little smaller.
        final small = size.width < 700;
        expect(
          layout.hand.tokens[0].width,
          greaterThanOrEqualTo(small ? 15 : 16.5),
          reason: reason,
        );
        // The points are plain to see from across the table.
        expect(
          layout.hand.points.height,
          greaterThan(layout.hand.tokens[0].height * 1.35),
          reason: reason,
        );
      }
    }
  });

  test('the supply stands two piles abreast where that costs the cards '
      'nothing, and in single file where it would', () {
    // A window much wider than it is high has width to spare.
    final roomy = layoutFor(const Size(1100, 360), 2);
    expect(roomy.piles[1].top, roomy.piles[0].top);
    expect(roomy.piles[1].left, greaterThan(roomy.piles[0].right));
    expect(roomy.piles[2].top, greaterThan(roomy.piles[0].bottom));
    expect(roomy.piles[2].left, roomy.piles[0].left);

    final tight = layoutFor(const Size(780, 360), 4);
    for (var kind = 1; kind < tokenKinds; kind++) {
      expect(tight.piles[kind].left, tight.piles[0].left);
      expect(tight.piles[kind].top, greaterThan(tight.piles[kind - 1].bottom));
    }
    // Abreast, the tokens are the larger for it.
    expect(
      roomy.token / roomy.card.width,
      greaterThan(tight.token / tight.card.width),
    );
  });

  test('the corner buttons stay buttons when the view is much higher than '
      'the table needs', () {
    // An upright window on a computer: nothing asks for it to be turned.
    final layout = layoutFor(const Size(412, 915), 2);
    expect(layout.corner.last.height, lessThan(48));
    expect(layout.corner.last.top, layout.view.top);
    expect(layout.corner.last.right, layout.view.right);
  });

  test('on a wide screen the hands are stacked down the side in turn order, '
      'all alike', () {
    for (final size in const [Size(780, 360), Size(915, 412)]) {
      for (var players = 2; players <= 4; players++) {
        final layout = layoutFor(size, players);
        expect(layout.handsBelow, isFalse);
        for (var i = 1; i < players; i++) {
          expect(layout.panels[i - 1].bottom, lessThan(layout.panels[i].top));
          expect(layout.panels[i].left, layout.panels[0].left);
        }
        expect(layout.panels.map((r) => r.size).toSet(), hasLength(1));
        expect(layout.panels[0].right, lessThan(layout.view.left));
      }
    }
  });

  test('on a squarer screen the hands go in a row along the bottom when that '
      'makes the cards larger', () {
    final layout = layoutFor(const Size(800, 1000), 2);
    expect(layout.handsBelow, isTrue);
    expect(layout.panels[0].right, lessThan(layout.panels[1].left));
    expect(layout.panels[0].top, layout.panels[1].top);
    expect(layout.panels[0].top, greaterThan(layout.view.bottom));
    expect(layout.panels.map((r) => r.size).toSet(), hasLength(1));

    final wide = layoutFor(const Size(1024, 400), 2);
    expect(wide.handsBelow, isFalse);
  });

  test('the avatar in a hand is large, whatever the shape of the hand', () {
    final shapes = <HandShape>{};
    for (final size in sizes) {
      for (var players = 2; players <= 4; players++) {
        final hand = layoutFor(size, players).hand;
        final reason = '$size, $players players, ${hand.shape}';
        shapes.add(hand.shape);
        expect(hand.avatar.width, closeTo(hand.avatar.height, 0.01));
        // More than twice as wide as the symbols are, and where the hands
        // are at the side large enough for the face to be seen over cards.
        expect(
          hand.avatar.width,
          greaterThan(hand.tokens[0].width * 2.3),
          reason: reason,
        );
        if (!layoutFor(size, players).handsBelow) {
          expect(hand.showsFace, isTrue, reason: reason);
        }
        // The name is right over it, the points are in the top right corner,
        // and the columns are either beside it or under it.
        expect(hand.name.bottom, closeTo(hand.avatar.top, 0.01));
        expect(hand.name.center.dx, closeTo(hand.avatar.center.dx, 0.6));
        expect(hand.points.right, greaterThan(hand.size.width * 0.93));
        expect(hand.points.bottom, lessThan(hand.bonuses[4].top));
        if (hand.shape == HandShape.tall) {
          expect(hand.tokens[wildKind].top, greaterThan(hand.points.bottom));
          expect(hand.bonuses[0].top, greaterThan(hand.avatar.bottom));
        } else {
          expect(hand.tokens[wildKind].right, lessThan(hand.points.left));
          expect(hand.bonuses[0].left, greaterThan(hand.avatar.right));
        }
      }
    }
    expect(shapes, HandShape.values.toSet());

    // On a phone on its side the shape goes by how many share the height.
    HandShape onPhone(int players) =>
        layoutFor(const Size(780, 360), players).hand.shape;
    expect(onPhone(2), HandShape.tall);
    expect(onPhone(3), HandShape.low);
    expect(onPhone(4), HandShape.low);
  });

  test('a hand is narrower when its panel is tall', () {
    final two = layoutFor(const Size(780, 360), 2);
    final four = layoutFor(const Size(780, 360), 4);
    expect(two.panels[0].width, lessThan(four.panels[0].width * 0.9));
    // The table gets the room: the cards are no smaller for it.
    expect(two.card.width, greaterThanOrEqualTo(four.card.width));
  });

  test('reserved cards are held in a small fan, evenly about the middle of '
      'the avatar', () {
    for (final size in sizes) {
      final hand = layoutFor(size, 4).hand;
      final middle = hand.avatar.center.dx;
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
          expect(step, greaterThan(fan[i].spot.width * 0.5));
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
      final layout = layoutFor(size, 3);
      expect(layout.token, lessThanOrEqualTo(layout.card.width * 0.8));
      expect(layout.tokenSize.width, layout.tokenSize.height);
      expect(layout.tokenThickness, lessThan(layout.token * 0.2));
    }
  });

  test('a supply pile stands in one place, each token on the one below', () {
    final layout = layoutFor(const Size(915, 412), 4);
    for (var kind = 0; kind < tokenKinds; kind++) {
      final cell = layout.piles[kind];
      for (var level = 0; level < 7; level++) {
        final token = layout.pileToken(kind, level);
        expect(within(token, cell, 1), isTrue);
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
    const all = [...sizes, Size(752, 360), Size(412, 915), Size(768, 1024)];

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
      for (final size in all) {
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

    Rect shared(Path a, Path b) =>
        Path.combine(PathOperation.intersect, a, b).getBounds();

    test('have a spot each for as many as there are, and nothing is inside '
        'anything else', () {
      everywhere((layout, look, size, players, reason) {
        final spots = [
          for (var kind = 0; kind < tokenKinds; kind++)
            for (var level = 0; level < countOf(kind, players); level++)
              (kind, level),
        ];
        final outlines = [
          for (final (kind, level) in spots)
            outlineOf(layout, look, kind, level),
        ];
        for (var a = 0; a < spots.length; a++) {
          for (var b = a + 1; b < spots.length; b++) {
            final (one, other) = (spots[a], spots[b]);
            // Either they are beside each other, or the one is on the other.
            final lifts = [
              for (final (kind, level) in [one, other])
                layout.pileLift(kind, level),
            ];
            if (lifts[0] == lifts[1]) {
              expect(
                shared(outlines[a], outlines[b]).isEmpty,
                isTrue,
                reason: '$reason: $one and $other',
              );
            } else if (one.$1 != other.$1) {
              expect(shared(outlines[a], outlines[b]).isEmpty, isTrue);
            }
          }
        }
      });
    });

    test('are never more than two high. Those on top stand on others, on both '
        'sides of their middle, and are the first to be taken', () {
      everywhere((layout, look, size, players, reason) {
        for (var kind = 0; kind < tokenKinds; kind++) {
          final count = countOf(kind, players);
          final step = look.statureOf(resourceOf(kind))!.step * layout.token;
          final lifts = [
            for (var level = 0; level < count; level++)
              layout.pileLift(kind, level),
          ];
          expect(lifts, [...lifts]..sort(), reason: reason);
          expect(lifts.toSet().difference({0.0, step}), isEmpty);
          expect(lifts.where((lift) => lift == 0).length, greaterThan(2));
          for (var level = 0; level < count; level++) {
            final pose = layout.poseOf(InPile(kind, level), PieceType.token);
            expect(pose.lift, lifts[level]);
            expect(pose.ground, lifts[level]);
            if (lifts[level] == 0) continue;
            final outline = outlineOf(layout, look, kind, level);
            final under = [
              for (var below = 0; below < level; below++)
                if (lifts[below] == 0)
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

    test('are four with one on top of all of them, if they are the five wild '
        'ones', () {
      for (final look in withVessels) {
        final layout = layoutFor(const Size(752, 360), 4, vessels: look);
        expect(countOf(wildKind, 4), 5);
        final centres = [
          for (var level = 0; level < 5; level++)
            layout.pileToken(wildKind, level).center,
        ];
        expect(
          [for (var i = 0; i < 5; i++) layout.pileLift(wildKind, i) > 0],
          [false, false, false, false, true],
        );
        final middle = centres.take(4).reduce((a, b) => a + b) / 4;
        expect((centres.last - middle).distance, lessThan(0.001));
      }
    });

    test('hide nothing of what stands behind them or beside them, and lean over '
        'nothing', () {
      everywhere((layout, look, size, players, reason) {
        final clusters = layout.clusters!;

        /// All that is seen of a kind, as far as it covers the table. Any of them may
        /// be the one that is open, if they have lids.
        Rect seenOf(int kind) {
          final Cluster(:footing, :reach, :stature) = clusters.kinds[kind];
          final corners = [
            for (final high in [0.0, stature.rim])
              for (final far in [reach.top, reach.bottom]) (far, high),
            if (footing.lid case final lid?) (-lid, stature.top),
          ];
          return [
            for (var level = 0; level < countOf(kind, players); level++)
              for (final (far, high) in corners)
                for (final side in [reach.left, reach.right])
                  layout.camera.topOf(
                        layout.pileToken(kind, level).center +
                            Offset(side, far) * layout.token,
                        layout.pileLift(kind, level) + high * layout.token,
                      ) &
                      Size.zero,
          ].reduce((a, b) => a.expandToInclude(b));
        }

        final all = [
          for (var kind = 0; kind < tokenKinds; kind++) seenOf(kind),
        ];
        final market = layout.decks.last.expandToInclude(
          layout.cards.first.last,
        );
        final beside = clusters.place == ClusterPlace.beside;
        for (final (kind, seen) in all.indexed) {
          final what = '$reason: $kind at $seen';
          expect(within(seen, layout.table), isTrue, reason: what);
          expect(
            seen.left > market.right || seen.top > market.bottom,
            isTrue,
            reason: '$what over the market $market',
          );
          for (final patron in layout.patrons) {
            expect(seen.overlaps(patron), isFalse, reason: '$what, $patron');
          }
          // Those of the next rank. Beside the market there is not always room
          // between the columns for all that leans out over the next one.
          if (kind + clusters.abreast < tokenKinds) {
            for (var next = 0; next < tokenKinds; next++) {
              if (next ~/ clusters.abreast != kind ~/ clusters.abreast + 1) {
                continue;
              }
              expect(
                all[next].top,
                greaterThan(seen.bottom),
                reason: '$what, $next at ${all[next]}',
              );
            }
          }
          if (beside && patronsInRow(layout)) {
            // The buttons in the corner are over the far end of the table.
            final top = layout.camera.project(seen.topRight).dy;
            expect(top, greaterThan(layout.corner.first.bottom), reason: what);
          }
        }
      });
    });

    test('are tapped where they are seen, and nowhere else', () {
      everywhere((layout, look, size, players, reason) {
        final reaches = [
          for (var kind = 0; kind < tokenKinds; kind++) layout.reach(kind),
        ];
        for (var kind = 0; kind < tokenKinds; kind++) {
          for (var level = 0; level < countOf(kind, players); level++) {
            final foot = layout.pileToken(kind, level).center;
            final lift = layout.pileLift(kind, level);
            final rim = look.statureOf(resourceOf(kind))!.rim * layout.token;
            // What is in it, and the middle of its side.
            for (final height in [lift + rim, lift + rim / 2]) {
              final at = layout.camera.topOf(foot, height);
              for (var other = 0; other < tokenKinds; other++) {
                expect(
                  reaches[other].contains(at),
                  other == kind,
                  reason: '$reason: $kind/$level at $height, $other',
                );
              }
            }
          }
        }
        // Not over the cards or the patrons.
        for (final thing in [
          ...layout.decks,
          for (final row in layout.cards) ...row,
          ...layout.patrons,
        ]) {
          for (final reach in reaches) {
            expect(
              shared(
                reach,
                Path()..addRect(thing.deflate(thing.width * 0.1)),
              ).isEmpty,
              isTrue,
              reason: reason,
            );
          }
        }
      });
    });

    test('are large enough for what is in them to be seen, beside cards that '
        'are not much smaller for it', () {
      everywhere((layout, look, size, players, reason) {
        expect(
          layout.token / layout.card.width,
          inInclusiveRange(0.42, 0.63),
          reason: reason,
        );
        expect(
          layout.card.width,
          greaterThan(layoutFor(size, players).card.width * 0.8),
          reason: reason,
        );
      });
    });

    test('change nothing about the hands', () {
      everywhere((layout, look, size, players, reason) {
        final piles = layoutFor(size, players);
        expect(layout.handsBelow, piles.handsBelow);
        expect(layout.panels, piles.panels);
        expect(layout.hand.size, piles.hand.size);
        expect(layout.hand.shape, piles.hand.shape);
      });
    });

    test(
      'are under the market on an upright screen, which is larger there than '
      'beside piles',
      () {
        const upright = Size(412, 915);
        for (final look in withVessels) {
          for (var players = 2; players <= 4; players++) {
            final layout = layoutFor(upright, players, vessels: look);
            expect(layout.clusters!.place, ClusterPlace.under);
            for (final pile in layout.piles) {
              expect(pile.top, greaterThan(layout.cards[0][0].bottom));
            }
            expect(
              layout.card.width,
              greaterThan(layoutFor(upright, players).card.width),
            );
          }
        }
      },
    );
  });

  test('a deck is higher the more cards are in it', () {
    final layout = layoutFor(const Size(915, 412), 2);
    expect(layout.deckThickness(0), 0);
    expect(layout.deckThickness(1), layout.cardThickness);
    expect(layout.deckThickness(41), greaterThan(layout.deckThickness(20)));
    // The top card of a deck lies on the cards under it.
    final top = layout.poseOf(const OnDeck(1, 41), PieceType.card);
    expect(top.lift, layout.deckThickness(40));
    expect(top.centre, layout.decks[0].center);
    // Even the fullest deck does not show in front of the row behind it.
    expect(
      seen(layout, layout.decks[0], layout.deckThickness(41)).top,
      greaterThan(seen(layout, layout.decks[1]).bottom),
    );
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
      // Cards lie face down on a deck and in a hand's reserve.
      expect(layout.poseOf(const OnDeck(1, 5), PieceType.card).turned, 1);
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
