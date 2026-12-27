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
import 'package:luminor/ui/looks/tray.dart';
import 'package:luminor/ui/motion.dart';

import '../game/data_test.dart' show shippedData;

/// A look whose draw piles stand in something, as high as they can.
class Standing extends Prototype {
  @override
  Holding get holding => Tray.holding;
}

const Size screen = Size(780, 360);

void main() {
  final rules = Rules(shippedData());
  final layout = BoardLayout(
    screen,
    playerCount: 4,
    patronCount: 5,
    holding: Tray.holding,
  );
  late GameController game;
  late Motion motion;

  /// Every point of the screen on which there is a shadow of something in the air: first
  /// on the table, and then on what stands there.
  Future<List<Set<Offset>>> shadows(WidgetTester tester) async {
    final found = <Set<Offset>>[];
    for (final air in find.byType(AirShades).evaluate()) {
      final layer = tester.renderObject<RenderRepaintBoundary>(
        find.descendant(
          of: find.byWidget(air.widget),
          matching: find.byType(RepaintBoundary),
        ),
      );
      final bytes = (await tester.runAsync<ByteData?>(() async {
        final picture = await layer.toImage();
        return picture.toByteData();
      }))!;
      final width = screen.width.toInt();
      found.add({
        for (var i = 0; i < bytes.lengthInBytes ~/ 4; i++)
          if (bytes.getUint8(i * 4 + 3) > 8)
            Offset(i % width + 0.5, i ~/ width + 0.5),
      });
    }
    return found;
  }

  Future<void> begin(WidgetTester tester) async {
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
        look: Standing(),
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

  /// How everything that stands on the table for a tier is seen on the screen.
  Path seen(int tier) => [
    for (final (:under, :from, :to) in layout.blocksOf(
      tier,
      game.state.decks[tier - 1].length,
    ))
      for (final side in Side.values)
        outlineOf(layout.camera, side, under, from: from, to: to),
  ].reduce((a, b) => Path.combine(PathOperation.union, a, b));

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
        // It may be off by a little at the edges.
        final besides = [
          Offset.zero,
          for (var way = 0; way < 8; way++)
            Offset.fromDirection(way * pi / 4, 2),
        ];
        final beyond = [
          for (final point in tops)
            if (point.dx < screen.width / 2 &&
                !besides.any(
                  (beside) =>
                      piles.any((pile) => pile.contains(point + beside)),
                ))
              point,
        ];
        expect(beyond, isEmpty);
      }
      expect(most, greaterThan(150));
    },
  );
}
