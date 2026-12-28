import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/draw_pile.dart';
import 'package:luminor/ui/looks/look.dart';
import 'package:luminor/ui/looks/looks.dart';

void main() {
  const screen = Size(780, 360);
  final layout = BoardLayout(screen, playerCount: 4, patronCount: 5);

  /// How much there is to be seen at a point of the screen, up to 255, of a draw pile and
  /// nothing else.
  Future<int Function(Offset)> drawn(
    WidgetTester tester,
    Look look,
    int tier,
  ) async {
    await tester.pumpWidget(
      LookScope(
        look: look,
        child: RepaintBoundary(
          child: DrawPile(layout: layout, tier: tier, cards: 20),
        ),
      ),
    );
    final box = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    final bytes = (await tester.runAsync<ByteData?>(() async {
      final picture = await box.toImage();
      return picture.toByteData();
    }))!;
    return (at) => bytes.getUint8(
      (at.dy.floor() * screen.width.toInt() + at.dx.floor()) * 4 + 3,
    );
  }

  testWidgets(
    'of a draw pile no more is seen than what stands out of the table, '
    'unless one can look into its slot',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = screen;
      final open = <String>{};
      for (final look in looks) {
        for (var tier = 1; tier <= tierCount; tier++) {
          final at = await drawn(tester, look, tier);
          final reason = '${look.id}, tier $tier';
          final Offset(dx: front, dy: middle) = layout
              .pileOf(tier, 20)
              .centerRight;
          final wide = layout.card.width;
          Offset seen(double before, double high) => layout.camera.project(
            Offset(front + wide * before, middle),
            high,
          );

          // The back of the first card stands there.
          expect(at(seen(0, wide * 0.25)), 255, reason: reason);
          // Before it is the slot, and then the table. There is only a shadow on that.
          final inSlot = seen(0.025, 0);
          expect(at(seen(0.09, 0)), lessThan(100), reason: reason);
          if (look.slotOpening(layout, tier) case final opening?) {
            open.add(look.id);
            expect(opening.contains(inSlot), isTrue, reason: reason);
            expect(at(inSlot), 255, reason: reason);
          } else {
            expect(at(inSlot), lessThan(100), reason: reason);
          }
        }
      }
      expect(open, {'plunder'});
    },
  );
}
