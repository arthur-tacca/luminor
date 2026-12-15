import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/camera.dart';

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

  BoardLayout layoutFor(Size size, int players) =>
      BoardLayout(size, playerCount: players, patronCount: players + 1);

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

  bool within(Rect inner, Rect outer, [double slack = 0.01]) =>
      inner.left >= outer.left - slack &&
      inner.top >= outer.top - slack &&
      inner.right <= outer.right + slack &&
      inner.bottom <= outer.bottom + slack;

  for (final size in sizes) {
    for (var players = 2; players <= 4; players++) {
      final name =
          '${size.width.round()}x${size.height.round()} with $players players';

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
        'staging area': (layout.mat, 0),
        // A pile as high as it is at the start of a game for four.
        for (var i = 0; i < layout.piles.length; i++)
          'pile $i': (layout.pileToken(i, 0), 7 * layout.tokenThickness),
      };

      test('everything lies on the table without overlapping on $name', () {
        final layout = layoutFor(size, players);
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
        final layout = layoutFor(size, players);
        final screen = Offset.zero & size;
        expect(within(layout.view, screen), isTrue);
        expect(within(layout.menu, layout.view), isTrue);
        expect(layout.menu.width, greaterThan(0));
        expect(layout.menu.height, greaterThan(0));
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
        // The menu button is clear of the nearest pile, even a full one.
        final pile = seen(
          layout,
          layout.pileToken(0, 0),
          7 * layout.tokenThickness,
        );
        final overlap = pile.intersect(layout.menu);
        expect(overlap.width <= 0.5 || overlap.height <= 0.5, isTrue);
      });

      test('the parts of a hand lie inside its panel on $name', () {
        final hand = layoutFor(size, players).hand;
        final panel = Offset.zero & hand.size;
        final parts = <String, Rect>{
          'header': hand.header,
          'patrons': hand.patrons,
          for (var i = 0; i < hand.bonuses.length; i++)
            'bonus $i': hand.bonuses[i],
          for (var i = 0; i < hand.tokens.length; i++)
            'tokens $i': hand.tokens[i],
          for (var i = 0; i < hand.reserved.length; i++)
            'reserved $i': hand.reserved[i],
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

      test('what is staged lies on the mat on $name', () {
        final layout = layoutFor(size, players);
        for (final part in [
          layout.matCaption,
          layout.matCard,
          layout.matTokens,
          layout.matNote,
          layout.confirm,
          layout.cancel,
        ]) {
          expect(
            within(part, layout.mat),
            isTrue,
            reason: '$part is off the mat ${layout.mat}',
          );
        }
        expect(layout.matCard.size, layout.card);
        expect(layout.matCard.bottom, lessThanOrEqualTo(layout.matNote.top));
        expect(layout.matNote.bottom, lessThanOrEqualTo(layout.confirm.top));
        expect(layout.confirm.bottom, lessThanOrEqualTo(layout.cancel.top));

        // Three tokens taken, two of one kind taken, the dearest price
        // there could be, and the wild token that comes with a reservation.
        final staged = [
          (Tokens(Counts([1, 0, 1, 0, 1])), false),
          (Tokens(Counts([0, 2, 0, 0, 0])), false),
          (Tokens(Counts([7, 3, 3, 3, 3]), 5), true),
          (const Tokens(Counts.zero, 1), true),
        ];
        for (final (tokens, withCard) in staged) {
          for (var kind = 0; kind < tokenKinds; kind++) {
            for (var i = 0; i < tokensOfKind(tokens, kind); i++) {
              final place = AmongStaged(
                kind,
                i,
                all: tokens,
                withCard: withCard,
              );
              final rect = layout.stagedToken(place);
              expect(rect.width, greaterThan(0));
              expect(rect.width, closeTo(rect.height, 0.001));
              expect(
                within(rect, layout.mat) &&
                    rect.bottom <= layout.matNote.top + 0.01 &&
                    (!withCard || rect.top >= layout.matCard.bottom - 0.01),
                isTrue,
                reason: 'token $kind/$i of $tokens at $rect',
              );
              // Tokens of a kind staged with a card are one pile.
              final pose = layout.poseOf(place, PieceType.token);
              expect(
                pose.lift,
                withCard
                    ? closeTo(i * layout.tokenThickness * pose.scale, 0.001)
                    : 0,
              );
            }
          }
        }
      });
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

  test('the staging area lies between the market and the supply, as deep as '
      'the market and wide enough for a card', () {
    for (final size in sizes) {
      final layout = layoutFor(size, 4);
      expect(layout.mat.left, greaterThan(layout.cards[0].last.right));
      expect(layout.mat.right, lessThan(layout.piles.first.left));
      expect(layout.mat.width, greaterThan(layout.card.width));
      expect(layout.mat.top, layout.cards[tierCount - 1][0].top);
      expect(layout.mat.bottom, layout.cards[0][0].bottom);
    }
  });

  test('the patrons lie along the far edge, beyond the market and staging '
      'area', () {
    final layout = layoutFor(const Size(780, 360), 4);
    for (final patron in layout.patrons) {
      expect(patron.bottom, lessThan(layout.mat.top));
      expect(patron.bottom, lessThan(layout.cards[2][0].top));
      expect(patron.width, greaterThan(patron.height));
    }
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
    final layout = layoutFor(const Size(1024, 768), 2);
    expect(layout.handsBelow, isTrue);
    expect(layout.panels[0].right, lessThan(layout.panels[1].left));
    expect(layout.panels[0].top, layout.panels[1].top);
    expect(layout.panels[0].top, greaterThan(layout.view.bottom));
    expect(layout.panels.map((r) => r.size).toSet(), hasLength(1));

    final wide = layoutFor(const Size(1024, 400), 2);
    expect(wide.handsBelow, isFalse);
  });

  test('a hand is narrow when its panel is tall, with the reserved cards '
      'under the columns', () {
    final two = layoutFor(const Size(780, 360), 2);
    final four = layoutFor(const Size(780, 360), 4);
    expect(two.hand.reservedBelow, isTrue);
    expect(four.hand.reservedBelow, isFalse);
    expect(two.panels[0].width, lessThan(four.panels[0].width * 0.75));
    // The table gets the room: the cards are no smaller for it.
    expect(two.card.width, greaterThanOrEqualTo(four.card.width));
    expect(two.hand.reserved[0].top, greaterThan(two.hand.tokens[0].bottom));
    expect(four.hand.reserved[0].left, greaterThan(four.hand.tokens[5].right));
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

  test('every place is somewhere on the screen', () {
    const size = Size(915, 412);
    final layout = layoutFor(size, 4);
    final screen = Offset.zero & size;
    final places = <(Place, PieceType)>[
      (const OnDeck(1, 41), PieceType.card),
      (const InMarket(3, 3), PieceType.card),
      (const OnMat(faceUp: true), PieceType.card),
      (const HeldCards(3, Resource.purple), PieceType.card),
      (const HeldReserved(2, 2), PieceType.card),
      (const InRow(4), PieceType.patron),
      (const HeldPatrons(1), PieceType.patron),
      (const InPile(wildKind, 4), PieceType.token),
      (const HeldTokens(0, wildKind), PieceType.token),
      (
        AmongStaged(
          0,
          0,
          all: Tokens(Counts([1, 1, 1, 0, 0])),
          withCard: false,
        ),
        PieceType.token,
      ),
    ];
    for (final (place, type) in places) {
      final pose = layout.poseOf(place, type);
      final shown = layout.camera.project(pose.centre, pose.lift);
      expect(screen.contains(shown), isTrue, reason: '$place');
      expect(pose.scale, greaterThan(0), reason: '$place');
      // What is in a hand is not drawn as a piece.
      expect(pose.opacity, place is InHand ? 0 : 1, reason: '$place');
    }
    // Cards lie face down on a deck and in a hand's reserve.
    expect(layout.poseOf(const OnDeck(1, 5), PieceType.card).turned, 1);
    expect(layout.poseOf(const HeldReserved(0, 0), PieceType.card).turned, 1);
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
  });

  test('a piece on its way rises from the table, turns over in the air and '
      'fades into the hand', () {
    final layout = layoutFor(const Size(915, 412), 2);
    final from = layout.poseOf(const InMarket(1, 0), PieceType.card);
    final to = layout.poseOf(const HeldReserved(0, 0), PieceType.card);
    Pose at(double progress) =>
        Pose.between(from, to, progress, hop: layout.hopOf(PieceType.card));

    expect(at(0).centre, from.centre);
    expect(at(0).lift, 0);
    expect(at(0).turned, 0);
    expect(at(0).opacity, 1);
    expect(at(0.5).lift, closeTo(layout.hopOf(PieceType.card), 0.001));
    // Its shadow stays on the table while it is in the air.
    expect(at(0.5).ground, 0);
    expect(at(0.5).turned, closeTo(0.5, 0.001));
    expect(at(0.5).opacity, 1);
    expect(at(0.9).opacity, lessThan(1));
    expect(at(1).centre.dx, closeTo(to.centre.dx, 0.001));
    expect(at(1).lift, closeTo(0, 0.001));
    expect(at(1).turned, 1);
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
