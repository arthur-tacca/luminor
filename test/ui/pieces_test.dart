import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/pieces.dart';
import 'package:luminor/ui/shapes.dart';
import 'package:luminor/game/game.dart';
import 'package:material_ui/material_ui.dart';

import '../game/data_test.dart' show shippedData;

void main() {
  final data = shippedData();

  /// Shows [face] by itself, that large, and gives the place it has.
  Future<Rect> show(WidgetTester tester, Widget face, Size size) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.fromSize(size: size, child: face),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    return tester.getRect(find.byWidget(face));
  }

  /// The places of all the widgets of a kind, which must not overlap.
  List<Rect> placesOf(WidgetTester tester, Type type, Rect face) {
    final found = find.byType(type);
    final places = [
      for (var i = 0; i < found.evaluate().length; i++)
        tester.getRect(found.at(i)),
    ];
    for (final (i, place) in places.indexed) {
      expect(face.expandToInclude(place), face);
      for (final other in places.skip(i + 1)) {
        expect(place.overlaps(other), isFalse);
      }
    }
    return places;
  }

  for (final width in [35.0, 61.0, 167.0]) {
    testWidgets('the cost of a card goes up its left side and leaves room for '
        'a picture, ${width.round()} wide', (tester) async {
      for (final card in data.cards) {
        final reason = describeCard(card);
        final face = await show(
          tester,
          CardFace(card),
          Size(width, width / cardShape),
        );
        final strip = face.top + face.height * 0.25;
        final costs = [
          for (final place in placesOf(tester, TokenDot, face))
            if (place.center.dy > strip) place,
        ];
        expect(costs, hasLength(card.cost.present.length), reason: reason);
        // The shape of what it gives is in the top right corner.
        final shape = find.byType(Emblem);
        expect(tester.widget<Emblem>(shape).resource, card.bonus);
        final corner = tester.getRect(shape);
        expect(corner.left, greaterThan(face.center.dx), reason: reason);
        // The line round the card, 1 wide on a small one, moves the strip down.
        expect(corner.bottom, lessThanOrEqualTo(strip + 1), reason: reason);
        // One above another from the bottom, and a fourth beside the lowest.
        for (final (i, place) in costs.indexed) {
          expect(place.top, greaterThan(strip), reason: reason);
          expect(place.width, closeTo(costs.first.width, 0.01), reason: reason);
          if (i < 3) {
            expect(place.right, lessThan(face.left + width * 0.36));
            if (i > 0) expect(place.top, greaterThan(costs[i - 1].bottom));
          } else {
            expect(place.top, closeTo(costs[2].top, 0.01), reason: reason);
          }
        }
        expect(
          costs.map((place) => place.bottom).reduce((a, b) => a > b ? a : b),
          closeTo(face.bottom, width * 0.1),
          reason: reason,
        );
      }
    });
  }

  test('every shape stays in its circle and is about as large as the others, '
      'and square corners are cut only where they should be', () {
    const box = Rect.fromLTWH(10, 20, 200, 200);
    // Whether a point is in a shape, as it would be if it were not tilted.
    bool has(Resource? kind, double x, double y) {
      final point = Offset(x, y);
      final turned = Offset.fromDirection(
        point.direction + tiltOf(kind) * pi / 180,
        point.distance,
      );
      return shapeOf(kind, box).contains(box.center + turned * 100);
    }

    for (final kind in <Resource?>[...Resource.values, null]) {
      final shape = shapeOf(kind, box);
      for (final line in shape.computeMetrics()) {
        for (var at = 0.0; at < line.length; at++) {
          final point = line.getTangentForOffset(at)!.position;
          expect(
            (point - box.center).distance,
            lessThanOrEqualTo(100),
            reason: '$kind',
          );
        }
      }
      // Slightly tilted, but not so far that it could be another shape.
      expect(tiltOf(kind).abs(), inInclusiveRange(8, 25), reason: '$kind');
      final bounds = shape.getBounds();
      expect(bounds.width, greaterThan(130), reason: '$kind');
      expect(bounds.height, greaterThan(100), reason: '$kind');
    }
    // Just inside the corners of the box round each.
    expect(has(null, 0.68, 0.68), isTrue);
    expect(has(Resource.black, 0.82, 0.52), isTrue);
    expect(has(Resource.red, 0.76, 0.76), isFalse);
    expect(has(Resource.green, 0.86, 0.6), isFalse);
    expect(has(Resource.blue, 0.94, 0.64), isFalse);
    // White is a triangle that stands on one of its sides.
    expect(has(Resource.white, 0, -0.9), isTrue);
    expect(has(Resource.white, 0.5, -0.7), isFalse);
    expect(has(Resource.white, -0.5, -0.7), isFalse);
    expect(has(Resource.white, 0.75, 0.5), isTrue);
    expect(has(Resource.white, -0.75, 0.5), isTrue);
    expect(has(Resource.white, 0, 0.6), isFalse);
  });

  for (final side in [35.0, 48.0, 135.0]) {
    testWidgets('what a patron requires goes up the left side of the tile, '
        'with the points in the bottom right corner, ${side.round()} wide', (
      tester,
    ) async {
      for (final patron in data.patrons) {
        for (final chosen in [false, true]) {
          final reason = '${describePatron(patron)}, chosen: $chosen';
          final face = await show(
            tester,
            PatronTile(patron, chosen: chosen),
            Size.square(side),
          );
          final needs = placesOf(tester, BonusChip, face);
          expect(needs, hasLength(patron.requirement.present.length));
          for (final (i, place) in needs.indexed) {
            expect(
              place.right,
              lessThan(face.left + side * 0.33 + (chosen ? 4 : 3)),
              reason: reason,
            );
            expect(place.height, greaterThan(side * 0.16), reason: reason);
            if (i > 0) expect(place.top, greaterThan(needs[i - 1].bottom));
          }
          // The number beside them is as large on every tile, and clear of
          // them.
          final points = tester.getRect(
            find.descendant(
              of: find.byType(PatronTile),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Text &&
                    (widget.style?.fontSize ?? 0) > side * 0.4,
              ),
            ),
          );
          expect(points.left, greaterThan(needs.first.right), reason: reason);
          expect(points.center.dx, greaterThan(face.center.dx), reason: reason);
          expect(points.top, greaterThan(face.center.dy), reason: reason);
          expect(points.bottom, lessThan(face.bottom), reason: reason);
        }
      }
    });
  }
}
