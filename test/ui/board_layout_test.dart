import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/board_layout.dart';

void main() {
  // Phones on their side, tablets, a desktop window and an awkward narrow one.
  const sizes = [
    Size(640, 360),
    Size(780, 360),
    Size(915, 412),
    Size(1024, 768),
    Size(1280, 800),
    Size(1920, 1080),
    Size(500, 400),
  ];

  for (final size in sizes) {
    for (var players = 2; players <= 4; players++) {
      test('everything fits on ${size.width.round()}x${size.height.round()} '
          'with $players players', () {
        final layout = BoardLayout(
          size,
          playerCount: players,
          patronCount: players + 1,
        );
        final regions = <String, Rect>{
          for (var i = 0; i < players; i++) 'player $i': layout.panels[i],
          for (var t = 0; t < tierCount; t++) 'deck ${t + 1}': layout.decks[t],
          for (var t = 0; t < tierCount; t++)
            for (var s = 0; s < marketSize; s++)
              'card ${t + 1}/$s': layout.cards[t][s],
          for (var i = 0; i <= players; i++) 'patron $i': layout.patrons[i],
          'staging area': layout.staging,
          'menu': layout.menu,
          for (var i = 0; i < layout.piles.length; i++)
            'pile $i': layout.piles[i],
        };
        final screen = Offset.zero & size;
        final names = regions.keys.toList();
        for (final name in names) {
          final rect = regions[name]!;
          expect(rect.width, greaterThan(0), reason: name);
          expect(rect.height, greaterThan(0), reason: name);
          expect(
            screen.contains(rect.topLeft) &&
                rect.right <= size.width &&
                rect.bottom <= size.height,
            isTrue,
            reason: '$name $rect is off the screen',
          );
        }
        for (var a = 0; a < names.length; a++) {
          for (var b = a + 1; b < names.length; b++) {
            final overlap = regions[names[a]]!.intersect(regions[names[b]]!);
            expect(
              overlap.width <= 0 || overlap.height <= 0,
              isTrue,
              reason: '${names[a]} overlaps ${names[b]}',
            );
          }
        }
      });
    }
  }

  test('the top tier is the top row, and decks sit left of their cards', () {
    final layout = BoardLayout(
      const Size(915, 412),
      playerCount: 4,
      patronCount: 5,
    );
    expect(layout.decks[2].top, lessThan(layout.decks[1].top));
    expect(layout.decks[1].top, lessThan(layout.decks[0].top));
    for (var t = 0; t < tierCount; t++) {
      expect(layout.decks[t].right, lessThan(layout.cards[t][0].left));
      expect(layout.cards[t][0].top, layout.decks[t].top);
      expect(layout.cards[t][0].size, layout.card);
    }
  });

  test('the staging area stands between the market and the supply, as tall as '
      'the market and wide enough for a card', () {
    for (final size in sizes) {
      final layout = BoardLayout(size, playerCount: 4, patronCount: 5);
      expect(layout.staging.left, greaterThan(layout.cards[0].last.right));
      expect(layout.staging.right, lessThan(layout.piles.first.left));
      expect(layout.staging.width, greaterThan(layout.card.width));
      expect(layout.staging.top, layout.cards[tierCount - 1][0].top);
      expect(layout.staging.bottom, layout.cards[0][0].bottom);
    }
  });

  test('the patrons lie along the top, above the market and staging area', () {
    final layout = BoardLayout(
      const Size(780, 360),
      playerCount: 4,
      patronCount: 5,
    );
    for (final patron in layout.patrons) {
      expect(patron.bottom, lessThan(layout.staging.top));
      expect(patron.bottom, lessThan(layout.cards[2][0].top));
      expect(patron.width, greaterThan(patron.height));
    }
  });

  test('players are stacked in turn order with equal room', () {
    final layout = BoardLayout(
      const Size(1280, 800),
      playerCount: 3,
      patronCount: 4,
    );
    expect(layout.panels[0].bottom, lessThan(layout.panels[1].top));
    expect(layout.panels[1].bottom, lessThan(layout.panels[2].top));
    expect(layout.panels.map((r) => r.size).toSet(), hasLength(1));
  });
}
