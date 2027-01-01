import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/clusters.dart';
import 'package:luminor/ui/game_controller.dart';
import 'package:luminor/ui/looks/look.dart';
import 'package:luminor/ui/looks/prototype.dart';
import 'package:luminor/ui/looks/starlight.dart';
import 'package:luminor/ui/motion.dart';
import 'package:luminor/ui/pictured.dart';
import 'package:luminor/ui/piece_layer.dart';
import 'package:luminor/ui/posture.dart';
import 'package:luminor/ui/pulse.dart';
import 'package:luminor/ui/shade.dart';
import 'package:luminor/ui/solids.dart';

import '../game/data_test.dart' show shippedData;

final rules = Rules(shippedData());

const screens = [Size(780, 360), Size(1280, 800), Size(412, 915)];

/// A look whose tokens are chips with lights in them.
final Look withLights = Starlight();

/// A look whose tokens are vessels, of which the wild ones can be shut. They are
/// drawn as far beyond their room as they may be.
class Tall extends Prototype {
  @override
  Stature? statureOf(Resource? resource) => resource == null
      ? (rim: 0.6, step: 0.8, top: 1.2)
      : (rim: 1.3, step: 1.3, top: 1.3);

  @override
  void vessel(
    Canvas canvas,
    Size size,
    Resource? resource, {
    required Offset lean,
    required double open,
  }) => canvas.drawRect(reachOf(size.width), Paint());

  /// All that such a token may cover, with its room at the origin.
  static Rect reachOf(double width) => Rect.fromLTRB(
    Look.vesselReach.left * width,
    Look.vesselReach.top * width,
    Look.vesselReach.right * width,
    Look.vesselReach.bottom * width,
  );
}

/// The same, and it remembers what it has drawn: the cards, the patrons and the
/// resources of the tokens, with null for each wild one.
class Remembering extends Tall {
  final List<Object?> drawn = [];

  @override
  void cardFace(Canvas canvas, Size size, GameCard card, double strip) {
    drawn.add(card);
    super.cardFace(canvas, size, card, strip);
  }

  @override
  void patronTile(
    Canvas canvas,
    Size size,
    Patron patron, {
    required bool chosen,
  }) {
    drawn.add(patron);
    super.patronTile(canvas, size, patron, chosen: chosen);
  }

  @override
  void vessel(
    Canvas canvas,
    Size size,
    Resource? resource, {
    required Offset lean,
    required double open,
  }) {
    drawn.add(resource);
    super.vessel(canvas, size, resource, lean: lean, open: open);
  }
}

BoardLayout layoutFor(Size size, {Look? vessels}) => BoardLayout(
  size,
  playerCount: 4,
  patronCount: 5,
  clusters: vessels == null
      ? null
      : Clusters.ways(
          rules.data.setupFor(4),
          coloured: vessels.statureOf(Resource.white)!,
          wild: vessels.statureOf(null)!,
          wildFooting: vessels.wildFooting,
        ),
);

/// How long the edges of a card in this [pose] are on the screen. Of two that
/// face each other, the one nearer to the eye is the longer.
({double left, double right, double top, double bottom}) edgesOf(
  BoardLayout layout,
  Pose pose,
) {
  final Size(:width, :height) = layout.card;
  final card = solid(
    key: 'card',
    camera: layout.camera,
    pose: pose,
    size: layout.card,
    thickness: layout.cardThickness,
    child: const SizedBox(),
  ) as Positioned;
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

/// The number of the sprite that is drawn there, if it is one.
int? _serialOf(Positioned piece) => switch (piece.key) {
  ValueKey(:final int value) => value,
  _ => null,
};

void main() {
  test('a card turns over sideways, whichever way it is going', () {
    final layout = layoutFor(const Size(1280, 800));
    Pose at(Offset steps, {required bool faceUp}) => Pose(
      layout.table.center + steps * layout.card.width,
      turned: faceUp ? 0 : 1,
    );
    for (final (way, faceUp, leftFirst) in const [
      // Across, it rolls the way it is going.
      (Offset(2, 1), true, true),
      (Offset(2, -1), false, true),
      (Offset(-2, 1), true, false),
      (Offset(-2, -1), false, false),
      // Up or down, its left edge comes up first if it is to be face up, and its right
      // edge if it is to be face down.
      (Offset(1, 2), true, true),
      (Offset(-1, 2), true, true),
      (Offset(1, -2), true, true),
      (Offset(-1, -2), true, true),
      (Offset(1, 2), false, false),
      (Offset(-1, 2), false, false),
      (Offset(1, -2), false, false),
      (Offset(-1, -2), false, false),
    ]) {
      final pose = Pose.between(
        at(Offset.zero, faceUp: !faceUp),
        at(way, faceUp: faceUp),
        0.38,
        hop: layout.hopOf(PieceType.card),
      );
      final edges = edgesOf(layout, pose);
      expect(
        leftFirst ? edges.left / edges.right : edges.right / edges.left,
        greaterThan(1.01),
        reason: 'going $way to be face ${faceUp ? 'up' : 'down'}',
      );
    }
  });

  test('a card is held up over the dimmed table, and on its way there and '
      'back', () {
    const held = HeldReserved(0, 1, 3);
    const shown = OnShow(1, 3);
    const staged = OnStage(0, faceUp: true);
    const slot = InMarket(2, 3);
    const deck = OnDeck(2, 30);
    const off = OffDeck(2, 30, 0, 4);
    const bought = HeldCards(0, Resource.red);
    const scored = OnScores(0, 1, 0, ScoreSpread([]));
    for (final (from, to, heldUp) in const [
      (held, shown, true),
      (shown, shown, true),
      (shown, held, true),
      (Midway(held, shown, 0.4), held, true),
      (bought, scored, true),
      (scored, bought, true),
      (deck, off, true),
      (off, deck, true),
      // What is staged lies where nothing is dimmed, like the market.
      (shown, staged, false),
      (Midway(shown, staged, 0.4), held, false),
      (shown, slot, false),
      (held, staged, false),
      (staged, held, false),
      (staged, bought, false),
      (slot, staged, false),
      (deck, slot, false),
      (slot, slot, false),
    ]) {
      expect(isHeldUp(from, to), heldUp, reason: '$from -> $to');
    }
  });

  testWidgets('a reserved card that is looked at is drawn as one that is held '
      'up until it is staged', (tester) async {
    final game = GameController(
      rules,
      rules.newGame(names: ['A', 'B', 'C', 'D'], random: Random(1)),
    );
    final motion = Motion((_, _, _) => 0)..show(Arrangement.of(game));
    addTearDown(motion.dispose);
    addTearDown(game.dispose);
    var now = Duration.zero;

    /// Whether the cards that a layer draws face up are held up, that long after the game
    /// has changed.
    Future<Set<bool>> heldUp(PieceGroup group, {required int after}) async {
      motion
        ..show(Arrangement.of(game))
        ..advance(now += Duration(milliseconds: after));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: PieceLayer(
            motion: motion,
            layout: layoutFor(screens.first),
            data: rules.data,
            group: group,
          ),
        ),
      );
      return {
        for (final piece in tester.widgetList<CardPiece>(
          find.byType(CardPiece),
        ))
          if (piece.card != null) piece.heldUp,
      };
    }

    const atRest = 20000;
    motion.advance(now += const Duration(milliseconds: atRest));
    for (var turn = 0; turn < 4; turn++) {
      game
        ..stage(const StagedFromMarket(1, 0))
        ..play(game.reserveMove!);
    }
    expect(await heldUp(PieceGroup.onTable, after: atRest), {false});
    game.showReserved(game.state.current);
    expect(await heldUp(PieceGroup.moving, after: 330), {true});
    expect(await heldUp(PieceGroup.onShow, after: atRest), {true});
    game.putAway();
    expect(await heldUp(PieceGroup.moving, after: 50), {true});
    // It turns round on its way, and is then staged before it has arrived.
    game.showReserved(game.state.current);
    expect(await heldUp(PieceGroup.moving, after: 350), {true});
    game.stage(const StagedFromReserve(0));
    expect(await heldUp(PieceGroup.moving, after: 10), {false});
    expect(await heldUp(PieceGroup.staged, after: atRest), {false});
  });

  for (final size in screens) {
    final name = '${size.width.round()}x${size.height.round()}';
    final layout = layoutFor(size);

    /// The pose of a card [progress] of the way between two places.
    Pose onTheWay(Place from, Place to, double progress) =>
        layout.poseBetween(PieceType.card, from, to, progress);

    test('a card that turns over on its way goes over sideways, with the right '
        'edge first or the left as it should be, on $name', () {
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
        final early = onTheWay(from, to, 0.38);
        final late = onTheWay(from, to, 0.62);
        // Up or down, it is as if a card went to the right to be face up, and to the
        // left to be face down. Going cornerwise, it may be either.
        final faceUp = late.turned < early.turned;
        if (slope > 0.75 && slope < 1.33 && (way.dx > 0) != faceUp) continue;
        final across = slope > 1;
        final toRight = across ? way.dx > 0 : faceUp;
        // In a draw pile a card is half turned over. The rest of the way round is all
        // that there is for one that comes from there or goes back.
        final (fromPile, toPile) = (from is OnDeck, to is OnDeck);
        if (!fromPile && !toPile) {
          expect((early.turned - 0.5) * (late.turned - 0.5), lessThan(0));
        }
        for (final (pose, first) in [
          if (!fromPile) (early, true),
          if (!toPile) (late, false),
        ]) {
          final edges = edgesOf(layout, pose);
          final (furthest, nearest, which) = toRight
              ? (edges.left, edges.right, 'left')
              : (edges.right, edges.left, 'right');
          ways.add('$which, going ${across ? 'across' : 'up or down'}');
          // Over the top, that edge is the one in front, coming down.
          expect(
            first ? furthest / nearest : nearest / furthest,
            greaterThan(1.01),
            reason: '$from -> $to, $which edge ${first ? 'first' : 'later'}',
          );
        }
      }
      expect(ways, containsAll(['left, going across', 'right, going across']));
      if (layout.handsBelow) {
        expect(
          ways,
          containsAll(['left, going up or down', 'right, going up or down']),
        );
      }
    });

    test('a card that a finger draws off its deck turns over like any that is '
        'dealt, on $name', () {
      for (var tier = 1; tier <= tierCount; tier++) {
        final there = layout.poseOf(OnDeck(tier, 20), PieceType.card);
        for (final passed in [0.0, 0.05, 0.3, 0.45, 0.6]) {
          final pose = layout.poseOf(
            OffDeck(tier, 20, 3, passed),
            PieceType.card,
          );
          expect(pose.over, there.over);
          if (passed < 0.1) {
            // First it is drawn straight up.
            expect((pose.centre, pose.turned), (there.centre, there.turned));
            continue;
          }
          // The edge that was up goes before the other, whichever side is seen.
          final edges = edgesOf(layout, pose);
          expect(
            showsFace(layout.camera, pose)
                ? edges.right / edges.left
                : edges.left / edges.right,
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
      final motion = Motion((_, _, _) => 0)..show(Arrangement.of(game));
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

    testWidgets('the lights of the tokens are under all the pieces, one for '
        'each pile, and one goes with each token that leaves it, on $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final game = GameController(
        rules,
        rules.newGame(names: ['A', 'B', 'C', 'D'], random: Random(1)),
      );
      final motion = Motion((_, _, _) => 0)..show(Arrangement.of(game));
      addTearDown(motion.dispose);
      addTearDown(game.dispose);
      motion.advance(const Duration(seconds: 20));

      /// Which lights a layer draws, each with where it is, once it is seen
      /// that nothing it draws is under any of them, and that they and their
      /// tokens are [loose] or not.
      Future<Map<int, Offset>> lightsOf(
        PieceGroup group, {
        required bool loose,
      }) async {
        await tester.pumpWidget(
          LookScope(
            look: withLights,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  for (final group in [
                    group,
                    // The tokens in the supply are over the cards, and their lights are
                    // under those.
                    if (group == PieceGroup.onTable) PieceGroup.supply,
                  ])
                    PieceLayer(
                      key: ValueKey(group),
                      motion: motion,
                      layout: layout,
                      data: rules.data,
                      group: group,
                    ),
                ],
              ),
            ),
          ),
        );
        final drawn = [
          for (final element
              in find
                  .byWidgetPredicate(
                    (widget) =>
                        widget is TokenLight ||
                        widget is TokenPiece ||
                        widget is CardPiece ||
                        widget is CastShadow,
                  )
                  .evaluate())
            element.widget,
        ];
        final lights = drawn.whereType<TokenLight>().toList();
        expect(drawn.take(lights.length), lights);
        expect(lights.map((light) => light.loose), everyElement(loose));
        final tokens = drawn.whereType<TokenPiece>().toList();
        expect(tokens.map((token) => token.loose), everyElement(loose));
        // Only those are covered that have none.
        expect([
          for (final token in tokens)
            if (!token.covered) token.kind,
        ], unorderedEquals(lights.map((light) => light.kind)));
        return {
          for (final light in lights)
            light.kind: tester.getCenter(find.byWidget(light)),
        };
      }

      /// Where the token of a [kind] is that is drawn over all others.
      Offset topOf(int kind) => tester.getCenter(
        find
            .byWidgetPredicate(
              (widget) => widget is TokenPiece && widget.kind == kind,
            )
            .last,
      );

      final piles = await lightsOf(PieceGroup.onTable, loose: false);
      expect(piles.keys, unorderedEquals([0, 1, 2, 3, 4, wildKind]));
      for (final MapEntry(key: kind, value: at) in piles.entries) {
        expect((at - topOf(kind)).distance, lessThan(0.01));
      }
      expect(await lightsOf(PieceGroup.staged, loose: true), isEmpty);
      expect(await lightsOf(PieceGroup.moving, loose: true), isEmpty);

      final red = Resource.red.index;
      game.pick(Resource.red);
      motion.show(Arrangement.of(game));
      expect((await lightsOf(PieceGroup.moving, loose: true)).keys, [red]);
      motion.advance(const Duration(seconds: 40));
      expect((await lightsOf(PieceGroup.staged, loose: true)).keys, [red]);
      // The pile goes on shining, from one token lower.
      final left = await lightsOf(PieceGroup.onTable, loose: false);
      expect(left.keys, unorderedEquals(piles.keys));
      expect((left[red]! - topOf(red)).distance, lessThan(0.01));
      expect(left[red], isNot(piles[red]));
      expect(left[wildKind], piles[wildKind]);
    });

    testWidgets('vessels stand in clusters, each with a shadow and seen from '
        'where it is, and none of them is cut off, on $name', (tester) async {
      final look = Tall();
      final layout = layoutFor(size, vessels: look);
      final game = GameController(
        rules,
        rules.newGame(names: ['A', 'B', 'C', 'D'], random: Random(1)),
      );
      final motion = Motion((_, _, _) => 0)..show(Arrangement.of(game));
      addTearDown(motion.dispose);
      addTearDown(game.dispose);
      motion.advance(const Duration(seconds: 20));

      /// Where the tokens are that a layer draws, by their kind.
      Future<Map<int, List<Offset>>> tokensOf(PieceGroup group) async {
        await tester.pumpWidget(
          LookScope(
            look: look,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: PieceLayer(
                motion: motion,
                layout: layout,
                data: rules.data,
                group: group,
              ),
            ),
          ),
        );
        final kinds = <int, List<Offset>>{};
        for (final element in find.byType(TokenPiece).evaluate()) {
          final token = element.widget as TokenPiece;
          (kinds[token.kind] ??= []).add(
            tester.getCenter(find.byWidget(token)),
          );
          expect(token.covered, isFalse);
          expect(token.lean, layout.leanOf(token.kind));
        }
        // Each throws a shadow on the table, or on whatever it stands on. That of one
        // on its way is not drawn here (AirShades).
        expect(find.byType(CastShadow), findsNothing);
        final casters = [
          for (final shades in tester.widgetList<Shades>(find.byType(Shades)))
            if (shades.on == null) ...shades.casters,
        ];
        expect(
          casters,
          hasLength(
            group == PieceGroup.moving
                ? 0
                : kinds.values.expand((all) => all).length,
          ),
        );
        return kinds;
      }

      /// Looks at each of the first [counts] of a kind.
      void expectWhole(Map<int, int> counts) {
        for (final MapEntry(key: kind, value: count) in counts.entries) {
          final picture = tester
              .widget<Pictured>(
                find
                    .ancestor(
                      of: find.byWidgetPredicate(
                        (widget) => widget is TokenPiece && widget.kind == kind,
                      ),
                      matching: find.byType(Pictured),
                    )
                    .first,
              )
              .region!
              .inflate(0.01);
          final Stature(:rim) = look.statureOf(
            kind == wildKind ? null : Resource.values[kind],
          )!;
          for (var level = 0; level < count; level++) {
            final at = layout.pileToken(kind, level);
            final reach = Tall.reachOf(layout.token).shift(at.topLeft);
            for (final corner in [
              reach.topLeft,
              reach.topRight,
              reach.bottomLeft,
              reach.bottomRight,
            ]) {
              final seen = layout.camera.project(
                corner,
                layout.pileLift(kind, level) + rim * layout.token,
              );
              expect(picture.contains(seen), isTrue, reason: 'kind $kind');
            }
          }
        }
      }

      final clusters = await tokensOf(PieceGroup.supply);
      final counts = {
        for (var kind = 0; kind < 5; kind++) kind: 7,
        wildKind: 5,
      };
      expect({
        for (final MapEntry(:key, :value) in clusters.entries)
          key: value.length,
      }, counts);
      expectWhole(counts);

      // Whichever is taken, the others stay where they are.
      final red = Resource.red.index;
      game.pick(Resource.red);
      motion.show(Arrangement.of(game));
      for (final group in [PieceGroup.moving, PieceGroup.staged]) {
        final alone = await tokensOf(group);
        expect(alone.keys, [red]);
        expect(alone[red], hasLength(1));
        motion.advance(const Duration(seconds: 40));
      }
      final left = await tokensOf(PieceGroup.supply);
      expect(left[red], hasLength(6));
      expect(clusters[red], containsAll(left[red]!));
      expect(left[wildKind], clusters[wildKind]);
      expectWhole({...counts, red: 6});
    });

    testWidgets('of the vessels that can be shut only one is open, whatever '
        'becomes of them, on $name', (tester) async {
      final look = Tall();
      final layout = layoutFor(size, vessels: look);
      final game = GameController(
        rules,
        rules.newGame(names: ['A', 'B', 'C', 'D'], random: Random(1)),
      );
      final motion = Motion(layout.wayBetween)..show(Arrangement.of(game));
      addTearDown(motion.dispose);
      addTearDown(game.dispose);
      game.addListener(() => motion.show(Arrangement.of(game)));
      motion.advance(const Duration(seconds: 20));
      await tester.pumpWidget(
        LookScope(
          look: look,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListenableBuilder(
              listenable: motion,
              builder: (context, _) => Stack(
                children: [
                  for (final group in PieceGroup.values)
                    PieceLayer(
                      motion: motion,
                      layout: layout,
                      data: rules.data,
                      group: group,
                    ),
                ],
              ),
            ),
          ),
        ),
      );

      /// How far each of them is open.
      List<double> lids() => [
        for (final token in tester.widgetList<TokenPiece>(
          find.byType(TokenPiece),
        ))
          if (token.kind == wildKind) token.open,
      ];

      /// Lets everything arrive, and gives how far open the one is that is open at
      /// each moment until then.
      Future<List<double>> watch() async {
        final seen = <double>[];
        do {
          motion.advance(motion.now + const Duration(milliseconds: 20));
          await tester.pump();
          expect(lids().where((open) => open > 0).length, lessThan(2));
          seen.add(lids().reduce(max));
        } while (motion.isMoving);
        return seen;
      }

      // The one that is staged with a card stays as it is, there and back.
      const card = StagedFromMarket(3, 1);
      expect(lids()..sort(), [0, 0, 0, 0, 1]);
      game.stage(card);
      expect(await watch(), everyElement(1));
      game.clearStage();
      expect(await watch(), everyElement(1));
      // When it is taken it is shut, and the next is opened.
      game.stage(card);
      expect(await watch(), everyElement(1));
      game.play(game.reserveMove!);
      final taken = await watch();
      expect(taken.first, 1);
      expect(taken, contains(0));
      expect(taken.toSet().length, greaterThan(4));
      expect(taken.last, 1);
      expect(lids()..sort(), [0, 0, 0, 1]);
    });

    testWidgets('what lies still is not drawn again when a vessel that can be '
        'shut sets off or arrives, on $name', (tester) async {
      final look = Remembering();
      final layout = layoutFor(size, vessels: look);
      final game = GameController(
        rules,
        rules.newGame(names: ['A', 'B', 'C', 'D'], random: Random(1)),
      );
      final motion = Motion(layout.wayBetween)..show(Arrangement.of(game));
      addTearDown(motion.dispose);
      addTearDown(game.dispose);
      game.addListener(() => motion.show(Arrangement.of(game)));
      motion.advance(const Duration(seconds: 20));
      await tester.pumpWidget(
        LookScope(
          look: look,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListenableBuilder(
              listenable: motion,
              builder: (context, _) => Stack(
                children: [
                  for (final group in [PieceGroup.onTable, PieceGroup.supply])
                    PieceLayer(
                      motion: motion,
                      layout: layout,
                      data: rules.data,
                      group: group,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(
        look.drawn.whereType<GameCard>(),
        hasLength(tierCount * marketSize),
      );
      expect(look.drawn.whereType<Patron>(), hasLength(5));
      expect(look.drawn.whereType<Resource>(), hasLength(5 * 7));

      /// Lets everything arrive, and gives what is drawn on the table until then.
      /// The wild tokens are, as one of them has come or gone, and are left out.
      Future<List<Object?>> watch() async {
        look.drawn.clear();
        do {
          motion.advance(motion.now + const Duration(milliseconds: 20));
          await tester.pump();
        } while (motion.isMoving);
        expect(look.drawn, contains(null));
        return look.drawn.nonNulls.toList();
      }

      // Of all the others there is only the card that comes to lie in the place of
      // the one that was taken.
      const taken = StagedFromMarket(3, 1);
      GameCard there() => rules.data.card(game.state.market[2][1]!);
      game.stage(taken);
      expect(await watch(), isEmpty);
      game.clearStage();
      expect(await watch(), [there()]);
      game.stage(taken);
      expect(await watch(), isEmpty);
      game.play(game.reserveMove!);
      expect(await watch(), [there()]);
    });

    testWidgets('what lies still is one picture for each place, but for the '
        'lights that go up and down, on $name', (tester) async {
      final game = GameController(
        rules,
        rules.newGame(names: ['A', 'B', 'C', 'D'], random: Random(1)),
      );
      final motion = Motion((_, _, _) => 0)..show(Arrangement.of(game));
      addTearDown(motion.dispose);
      addTearDown(game.dispose);
      motion.advance(const Duration(seconds: 20));

      /// The pieces that a layer draws by themselves, and those in pictures.
      Future<({List<Widget> alone, List<Widget> pictured})> piecesOf(
        PieceGroup group, {
        Pulse pulse = Pulse.steady,
        bool cards = false,
      }) async {
        await tester.pumpWidget(
          LookScope(
            look: withLights,
            child: Pulsing(
              pulse,
              cards: cards,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: PieceLayer(
                  motion: motion,
                  layout: layout,
                  data: rules.data,
                  group: group,
                ),
              ),
            ),
          ),
        );
        final pieces = find
            .byWidgetPredicate(
              (widget) =>
                  widget is TokenPiece ||
                  widget is CardPiece ||
                  widget is TilePiece,
            )
            .evaluate();
        bool isPictured(Element piece) =>
            piece.findAncestorWidgetOfExactType<Pictured>() != null;
        return (
          alone: [
            for (final piece in pieces)
              if (!isPictured(piece)) piece.widget,
          ],
          pictured: [
            for (final piece in pieces)
              if (isPictured(piece)) piece.widget,
          ],
        );
      }

      const market = tierCount * marketSize;
      const piles = wildKind + 1;
      expect((await piecesOf(PieceGroup.onTable)).alone, isEmpty);
      expect(find.byType(Pictured), findsNWidgets(market + 5));
      // A pile has one, and another has its shadow.
      final steady = await piecesOf(PieceGroup.supply);
      expect(steady.alone, isEmpty);
      expect(find.byType(Pictured), findsNWidgets(2 * piles));

      // The token on top of each pile, and whatever is under it stays.
      final lit = await piecesOf(PieceGroup.supply, pulse: Pulse.together);
      expect(lit.alone, hasLength(piles));
      expect(
        lit.alone,
        everyElement(
          isA<TokenPiece>().having((token) => token.covered, 'covered', false),
        ),
      );
      expect(lit.pictured, hasLength(steady.pictured.length - piles));
      final all = await piecesOf(
        PieceGroup.onTable,
        pulse: Pulse.together,
        cards: true,
      );
      expect(all.alone.whereType<CardPiece>(), hasLength(market));
      expect(all.pictured.whereType<CardPiece>(), isEmpty);

      // On its way a card has a picture of its face, and one again of all of it
      // where it comes to rest.
      game.stage(const StagedFromMarket(1, 2));
      motion
        ..show(Arrangement.of(game))
        ..advance(const Duration(seconds: 20, milliseconds: 30));
      final onItsWay = await piecesOf(PieceGroup.moving);
      expect(onItsWay.alone.whereType<CardPiece>(), hasLength(1));
      expect(
        find.descendant(
          of: find.byType(CardPiece),
          matching: find.byType(Pictured),
        ),
        findsOneWidget,
      );
      motion.advance(const Duration(seconds: 40));
      final staged = await piecesOf(PieceGroup.staged);
      expect(staged.pictured.whereType<CardPiece>(), hasLength(1));
      expect(staged.alone, isEmpty);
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

    /// A new game, with its market about to be dealt.
    Future<Motion> dealt(WidgetTester tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final motion = Motion((_, _, _) => 0);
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
      return motion;
    }

    testWidgets('a card that comes up out of its draw pile is darkest where it '
        'goes into the table, on $name', (tester) async {
      final motion = await dealt(tester);
      final seen = <double>{};
      while (motion.isMoving) {
        for (final sprite in motion.sprites) {
          final piece = find.descendant(
            of: find.byWidgetPredicate(
              (piece) =>
                  piece is Positioned && _serialOf(piece) == sprite.serial,
            ),
            matching: find.byType(CardPiece),
          );
          if (piece.evaluate().isEmpty) continue;
          final CardPiece(:asInPile, :out) = tester.widget(piece);
          final pose = onTheWay(
            sprite.from,
            sprite.to,
            sprite.progress(motion.now),
          );
          expect(out, closeTo(1 - pose.sunk / layout.card.width, 0.04));
          if (pose.sunk > 0) expect(asInPile, 1);
          if (asInPile > 0) seen.add(out);
        }
        motion.advance(motion.now + const Duration(milliseconds: 10));
        await tester.pump();
      }
      expect(seen, containsAll([BoardLayout.deckOut, 0.75, 1]));
    });

    testWidgets('while the market is dealt the top card of a deck goes first, '
        'and no card passes through another, on $name', (tester) async {
      final motion = await dealt(tester);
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
            if (_serialOf(piece) case final serial?) cards[serial]!,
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
