import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/air_shades.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/draw_pile.dart';
import 'package:luminor/ui/game_controller.dart';
import 'package:luminor/ui/looks/look.dart';
import 'package:luminor/ui/looks/prototype.dart';
import 'package:luminor/ui/motion.dart';

import '../game/data_test.dart' show shippedData;

/// A look whose table lies on something as large as the screen.
class Lying extends Prototype {
  @override
  bool get grounded => true;
}

const Size screen = Size(780, 360);

void main() {
  final rules = Rules(shippedData());
  final layout = BoardLayout(screen, playerCount: 4, patronCount: 5);
  late GameController game;
  late Motion motion;

  /// Every point of the screen on which something is drawn in that [layer].
  Future<Set<Offset>> drawn(WidgetTester tester, Finder layer) async {
    final box = tester.renderObject<RenderRepaintBoundary>(layer);
    final bytes = (await tester.runAsync<ByteData?>(() async {
      final picture = await box.toImage();
      return picture.toByteData();
    }))!;
    final width = screen.width.toInt();
    return {
      for (var i = 0; i < bytes.lengthInBytes ~/ 4; i++)
        if (bytes.getUint8(i * 4 + 3) > 8)
          Offset(i % width + 0.5, i ~/ width + 0.5),
    };
  }

  /// Every point of the screen on which there is a shadow of something in the air: first
  /// on the table, and then on what stands there.
  Future<List<Set<Offset>>> shadows(WidgetTester tester) async => [
    for (final air in find.byType(AirShades).evaluate())
      await drawn(
        tester,
        find.descendant(
          of: find.byWidget(air.widget),
          matching: find.byType(RepaintBoundary),
        ),
      ),
  ];

  /// Whether a point is in none of these, nor right beside one. Something may be off by a
  /// little at the edges.
  bool isBeyond(List<Path> shapes, Offset point) => ![
    Offset.zero,
    for (var way = 0; way < 8; way++) Offset.fromDirection(way * pi / 4, 2),
  ].any((beside) => shapes.any((shape) => shape.contains(point + beside)));

  Future<void> begin(WidgetTester tester, {Look? look}) async {
    game = GameController(
      rules,
      rules.newGame(names: ['A', 'B', 'C', 'D'], random: Random(1)),
    );
    motion = Motion(layout.wayBetween)..show(Arrangement.of(game));
    addTearDown(motion.dispose);
    addTearDown(game.dispose);
    game.addListener(() => motion.show(Arrangement.of(game)));
    motion.advance(const Duration(seconds: 20));
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = screen;
    await tester.pumpWidget(
      LookScope(
        look: look ?? Prototype(),
        child: Stack(
          textDirection: TextDirection.ltr,
          children: [
            for (final onTops in [false, true])
              AirShades(
                motion: motion,
                layout: layout,
                decks: [for (final deck in game.state.decks) deck.length],
                onTops: onTops,
              ),
          ],
        ),
      ),
    );
  }

  /// How the draw pile of a tier is seen on the screen.
  Path seen(int tier) {
    final under = layout.pileOf(tier, game.state.decks[tier - 1].length);
    return [
      for (final side in Side.values)
        outlineOf(layout.camera, side, under, layout.deckHigh),
    ].reduce((a, b) => Path.combine(PathOperation.union, a, b));
  }

  testWidgets(
    'while everything lies still there is no shadow of anything in the '
    'air',
    (tester) async {
      await begin(tester);
      expect(await shadows(tester), everyElement(isEmpty));
    },
  );

  testWidgets(
    'the shadow of a card that crosses a draw pile is on that as well, '
    'as far as it is seen and no further',
    (tester) async {
      await begin(tester);
      game.stage(const StagedFromMarket(2, 0));
      var most = 0;
      while (motion.isMoving) {
        motion.advance(motion.now + const Duration(milliseconds: 30));
        await tester.pump();
        final [table, tops] = await shadows(tester);
        most = max(most, tops.length);
        if (!motion.isMoving) expect((table.length, tops.length), (0, 0));
        // The wild token that comes with it has its own on those that it leaves. They
        // are far from where the two go.
        final piles = [
          for (var tier = 1; tier <= tierCount; tier++) seen(tier),
        ];
        final beyond = [
          for (final point in tops)
            if (point.dx < screen.width / 2 && isBeyond(piles, point)) point,
        ];
        expect(beyond, isEmpty);
      }
      expect(most, greaterThan(150));
    },
  );

  testWidgets('no shadow goes beyond the edge of the table, unless there is something for '
      'it to fall on', (tester) async {
    for (final look in [Prototype(), Lying()]) {
      final table = (Path()..addRRect(look.tableShape(layout))).transform(
        layout.camera.matrix.storage,
      );
      final falls = look.grounded ? isNotEmpty : isEmpty;

      // That of the draw pile that is nearest to the edge.
      await begin(tester, look: look);
      final cards = game.state.decks.first.length;
      final pile = ValueKey(look);
      await tester.pumpWidget(
        LookScope(
          look: look,
          child: RepaintBoundary(
            key: pile,
            child: DrawPile(layout: layout, tier: 1, cards: cards),
          ),
        ),
      );
      final standing = await drawn(tester, find.byKey(pile));
      expect(standing, isNotEmpty);
      expect(
        standing.where((point) => isBeyond([table, seen(1)], point)),
        falls,
      );

      // That of a card on its way to where it is staged.
      await begin(tester, look: look);
      game.stage(const StagedFromMarket(1, 0));
      final beyond = <Offset>{};
      while (motion.isMoving) {
        motion.advance(motion.now + const Duration(milliseconds: 30));
        await tester.pump();
        final [onTable, _] = await shadows(tester);
        beyond.addAll(onTable.where((point) => isBeyond([table], point)));
      }
      expect(beyond, falls);
    }
  });
}
