import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/game_controller.dart';
import 'package:luminor/ui/motion.dart';
import 'package:luminor/ui/piece_layer.dart';
import 'package:luminor/ui/solids.dart';

import '../game/data_test.dart' show shippedData;

final rules = Rules(shippedData());

const screens = [Size(780, 360), Size(1280, 800), Size(412, 915)];

BoardLayout layoutFor(Size size) =>
    BoardLayout(size, playerCount: 4, patronCount: 5);

/// How long the edges of a card in this [pose] are on the screen. Of two that
/// face each other, the one nearer to the eye is the longer.
({double left, double right, double top, double bottom}) edgesOf(
  BoardLayout layout,
  Pose pose,
) {
  final Size(:width, :height) = layout.card;
  final card =
      standing(
            key: 'card',
            camera: layout.camera,
            pose: pose,
            size: layout.card,
            thickness: layout.cardThickness,
            round: false,
            child: const SizedBox(),
          ).last
          as Positioned;
  final transform = (card.child as Transform).transform;
  Offset at(double x, double y) =>
      MatrixUtils.transformPoint(transform, Offset(x, y));
  return (
    left: (at(0, height) - at(0, 0)).distance,
    right: (at(width, height) - at(width, 0)).distance,
    top: (at(width, 0) - at(0, 0)).distance,
    bottom: (at(width, height) - at(0, height)).distance,
  );
}

void main() {
  for (final size in screens) {
    final name = '${size.width.round()}x${size.height.round()}';
    final layout = layoutFor(size);

    /// The pose of a card [progress] of the way between two places.
    Pose onTheWay(Place from, Place to, double progress) => Pose.between(
      layout.poseOf(from, PieceType.card),
      layout.poseOf(to, PieceType.card),
      progress,
      hop: layout.hopOf(PieceType.card),
    );

    test('whenever a card turns over on its way, the edge furthest from where '
        'it is going comes up first, on $name', () {
      final moves = <(Place, Place)>[
        for (var tier = 1; tier <= tierCount; tier++)
          for (var slot = 0; slot < marketSize; slot++) ...[
            (OnDeck(tier, 30), InMarket(tier, slot)),
            (InMarket(tier, slot), OnDeck(tier, 30)),
          ],
        // A deck being looked through, and put back.
        for (var tier = 1; tier <= tierCount; tier++)
          for (var passed = 1; passed <= 6; passed++) ...[
            (OnDeck(tier, 30), OffDeck(tier, 30, 0, passed + 0.0)),
            (OffDeck(tier, 25, 5, passed + 0.0), OnDeck(tier, 25)),
          ],
        for (var player = 0; player < 4; player++)
          for (var slot = 0; slot < reserveLimit; slot++) ...[
            // Reserving, looking at what is reserved, and taking it back.
            for (var count = slot + 1; count <= reserveLimit; count++) ...[
              (
                OnStage(player, faceUp: true),
                HeldReserved(player, slot, count),
              ),
              (HeldReserved(player, slot, count), OnShow(slot, count)),
              (OnShow(slot, count), HeldReserved(player, slot, count)),
              for (var tier = 1; tier <= tierCount; tier++)
                (HeldReserved(player, slot, count), InMarket(tier, slot)),
            ],
          ],
      ];
      Offset seen(Place place) =>
          layout.camera.project(layout.poseOf(place, PieceType.card).centre);
      final ways = <String>{};
      for (final (from, to) in moves) {
        final way = seen(to) - seen(from);
        final slope = way.dx.abs() / way.dy.abs();
        // Going cornerwise, two edges are about as far.
        if (slope > 0.75 && slope < 1.33) continue;
        final early = onTheWay(from, to, 0.38);
        final late = onTheWay(from, to, 0.62);
        expect((early.turned - 0.5) * (late.turned - 0.5), lessThan(0));
        for (final (pose, first) in [(early, true), (late, false)]) {
          final edges = edgesOf(layout, pose);
          final (furthest, nearest, which) = slope > 1
              ? way.dx > 0
                    ? (edges.left, edges.right, 'left')
                    : (edges.right, edges.left, 'right')
              : way.dy > 0
              ? (edges.top, edges.bottom, 'top')
              : (edges.bottom, edges.top, 'bottom');
          ways.add(which);
          // Over the top, that edge is the one in front, coming down.
          expect(
            first ? furthest / nearest : nearest / furthest,
            greaterThan(1.01),
            reason: '$from -> $to, $which edge ${first ? 'first' : 'later'}',
          );
        }
      }
      expect(ways, containsAll(['left', 'right']));
      if (layout.handsBelow) expect(ways, containsAll(['top', 'bottom']));
    });

    test('a card that a finger draws off its deck turns over like any that is '
        'dealt, on $name', () {
      for (var tier = 1; tier <= tierCount; tier++) {
        for (final (passed, first) in [(0.4, true), (0.6, false)]) {
          final edges = edgesOf(
            layout,
            layout.poseOf(OffDeck(tier, 20, 3, passed), PieceType.card),
          );
          expect(
            first ? edges.left / edges.right : edges.right / edges.left,
            greaterThan(1.01),
          );
        }
      }
    });

    testWidgets('of the cards piled up off a deck only the top one is drawn, '
        'as high as the pile, on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final over = rules
          .newGame(names: ['A', 'B', 'C', 'D'], random: Random(1))
          .copyWith(phase: Phase.gameOver);
      final deck = over.decks[0].reversed.toList();
      final game = GameController(rules, over);
      final motion = Motion()..show(Arrangement.of(game));
      addTearDown(motion.dispose);
      addTearDown(game.dispose);
      motion.advance(const Duration(seconds: 20));
      game.showDeck(1, cards: 12);
      motion
        ..show(Arrangement.of(game))
        ..advance(const Duration(seconds: 40));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: PieceLayer(
            motion: motion,
            layout: layout,
            data: rules.data,
            group: PieceGroup.onShow,
          ),
        ),
      );
      List<CardPiece> drawn() =>
          tester.widgetList<CardPiece>(find.byType(CardPiece)).toList();
      final piled = 12 - layout.deckRow + 1;
      expect(
        [for (final piece in drawn()) piece.card?.id],
        [for (var i = piled - 1; i < 12; i++) deck[i]],
      );
      expect(drawn().first.thickness, layout.deckThickness(piled));
      expect(drawn()[1].thickness, layout.cardThickness);

      // One on its way there is seen above the pile, and one more leaves the
      // deck with its back up.
      game.offDeck.value = 12.3;
      motion.slide(Arrangement.of(game));
      await tester.pump();
      expect(
        [for (final piece in drawn()) piece.card?.id],
        [for (var i = piled - 1; i < 12; i++) deck[i], null],
      );
      expect(drawn().first.thickness, layout.deckThickness(piled));
    });

    test('a card sent back while it is turning over does not jump, on '
        '$name', () {
      const deck = OnDeck(2, 30);
      const slot = InMarket(2, 3);
      const held = HeldReserved(2, 1, 3);
      const shown = OnShow(1, 3);
      for (final (from, to, elsewhere) in const [
        (deck, slot, OnStage(0, faceUp: true)),
        (held, shown, OnStage(2, faceUp: true)),
        (shown, held, shown),
        (deck, OffDeck(2, 30, 0, 4), OffDeck(2, 30, 0, 6)),
        (OffDeck(2, 30, 0, 6), deck, OffDeck(2, 30, 0, 4)),
      ]) {
        for (final progress in [0.3, 0.45, 0.55, 0.7]) {
          final before = edgesOf(layout, onTheWay(from, to, progress));
          for (final next in [from, to, elsewhere]) {
            final after = edgesOf(
              layout,
              onTheWay(Midway(from, to, progress), next, 0.001),
            );
            for (final (was, now) in [
              (before.left, after.left),
              (before.right, after.right),
              (before.top, after.top),
              (before.bottom, after.bottom),
            ]) {
              expect(now, closeTo(was, was * 0.01 + 0.1), reason: '$next');
            }
          }
        }
      }
    });

    test('a card held up without turning over is seen straight on, on '
        '$name', () {
      for (final place in const [
        OnStage(1, faceUp: true),
        OnStage(1, faceUp: false),
        OnShow(0, 2),
        HeldReserved(3, 0, 1),
      ]) {
        final edges = edgesOf(layout, layout.poseOf(place, PieceType.card));
        expect(edges.left, closeTo(edges.right, 0.001));
        expect(edges.top, closeTo(edges.bottom, 0.001));
      }
    });

    testWidgets('while the market is dealt the top card of a deck goes first, '
        'and no card passes through another, on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final motion = Motion();
      addTearDown(motion.dispose);
      final game = GameController(
        rules,
        rules.newGame(
          names: ['Ann', 'Bob', 'Cat', 'Dan'],
          random: Random(5),
          firstPlayer: 0,
        ),
      );
      addTearDown(game.dispose);
      motion.show(Arrangement.of(game));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: PieceLayer(
            motion: motion,
            layout: layout,
            data: rules.data,
            group: PieceGroup.moving,
          ),
        ),
      );

      final cards = {
        for (final sprite in motion.sprites)
          if (sprite.type == PieceType.card) sprite.serial: sprite,
      };
      expect(cards, hasLength(tierCount * marketSize));
      var together = 0;
      while (motion.isMoving) {
        // Those on their way, or waiting to be, from the lowest up.
        final drawn = [
          for (final piece in tester.widgetList<Positioned>(
            find.byType(Positioned),
          ))
            if (piece.key case ValueKey(:final int value)) cards[value]!,
        ];
        Offset at(Sprite card) =>
            onTheWay(card.from, card.to, card.progress(motion.now)).centre;
        for (var i = 0; i < drawn.length; i++) {
          for (var j = i + 1; j < drawn.length; j++) {
            final under = drawn[i];
            final over = drawn[j];
            if ((under.to as InMarket).tier != (over.to as InMarket).tier) {
              continue;
            }
            if ((at(under).dx - at(over).dx).abs() >= layout.card.width) {
              continue;
            }
            together++;
            expect(
              over.begin,
              lessThan(under.begin),
              reason: '$over is over $under at ${motion.now}',
            );
          }
        }
        motion.advance(motion.now + const Duration(milliseconds: 10));
        await tester.pump();
      }
      expect(together, greaterThan(100));
    });
  }
}
