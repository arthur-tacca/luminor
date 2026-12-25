import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/looks/homespun.dart';
import 'package:luminor/ui/looks/look.dart';
import 'package:luminor/ui/looks/prototype.dart';
import 'package:luminor/ui/pictured.dart';
import 'package:luminor/ui/pieces.dart';

/// A few shapes in a [colour], which count how often they are drawn. None goes
/// beyond the room there is.
class Shapes extends CustomPainter {
  Shapes(this.colour, {this.onDrawn}) : super(repaint: colour);

  final ValueNotifier<Color> colour;
  final VoidCallback? onDrawn;

  @override
  void paint(Canvas canvas, Size size) {
    onDrawn?.call();
    final paint = Paint()..color = colour.value;
    canvas.drawOval(Offset.zero & size, paint);
    paint
      ..color = const Color(0xffffffff)
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(3, 3), Offset(size.width - 3, 9), paint);
    canvas.drawRect(const Rect.fromLTWH(5, 5, 7, 3), paint);
  }

  @override
  bool shouldRepaint(Shapes old) => false;
}

void main() {
  const red = Color(0xffdd2200);
  const blue = Color(0xff0033cc);
  const size = Size(41, 29);

  // With the same key every time, what is shown stays the same thing, and only
  // changes.
  final key = GlobalKey();

  /// What is seen of a small part of the screen, as the red, green, blue and
  /// alpha of each pixel.
  Future<List<int>> seen(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: SizedBox(width: 80, height: 60, child: child),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    return (await tester.runAsync(() async {
      final picture = await boundary.toImage(
        pixelRatio: tester.view.devicePixelRatio,
      );
      final bytes = await picture.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      picture.dispose();
      return bytes!.buffer.asUint8List().toList();
    }))!;
  }

  /// How far two of those are apart where they differ most, of 255.
  int apart(List<int> a, List<int> b) {
    expect(a.length, b.length);
    var most = 0;
    for (var i = 0; i < a.length; i++) {
      final far = (a[i] - b[i]).abs();
      if (far > most) most = far;
    }
    return most;
  }

  testWidgets('what lasts is only made again when what it is made from is no '
      'longer the same', (tester) async {
    var made = 0;
    Widget lasting(int number, String word) => Lasting(
      of: (number, word),
      builder: () {
        made++;
        return Text('$number $word', textDirection: TextDirection.ltr);
      },
    );
    await tester.pumpWidget(lasting(1, 'card'));
    await tester.pumpWidget(lasting(1, 'card'));
    expect(made, 1);
    await tester.pumpWidget(lasting(2, 'cards'));
    expect(made, 2);
    expect(find.text('2 cards'), findsOneWidget);
  });

  testWidgets('what is in a picture is drawn once, however it moves, and again '
      'when it is to look otherwise', (tester) async {
    final colour = ValueNotifier(red);
    addTearDown(colour.dispose);
    var drawn = 0;
    final picture = Pictured(
      child: CustomPaint(
        size: size,
        painter: Shapes(colour, onDrawn: () => drawn++),
      ),
    );
    Widget turned(double angle) => Center(
      child: Transform.rotate(angle: angle, child: picture),
    );
    for (final angle in [0.0, 0.1, 0.2, 0.3]) {
      await tester.pumpWidget(turned(angle));
    }
    expect(drawn, 1);
    final before = await seen(tester, turned(0));
    colour.value = blue;
    drawn = 0;
    final after = await seen(tester, turned(0));
    expect(drawn, 1);
    expect(apart(before, after), greaterThan(100));
  });

  for (final sharpness in [1.0, 2.0, 2.625, 3.0]) {
    testWidgets('flat on the screen it looks as it would without a picture, '
        'wherever it is, with $sharpness pixels to a point', (tester) async {
      tester.view.devicePixelRatio = sharpness;
      addTearDown(tester.view.reset);
      final colour = ValueNotifier(red);
      addTearDown(colour.dispose);
      final shapes = CustomPaint(size: size, painter: Shapes(colour));
      for (final at in const [Offset(8, 6), Offset(10.2, 7.7)]) {
        Widget there(Widget child) => Stack(
          children: [Positioned(left: at.dx, top: at.dy, child: child)],
        );
        final without = await seen(tester, there(shapes));
        for (final region in [null, (Offset.zero & size).inflate(3.3)]) {
          final pictured = await seen(
            tester,
            there(Pictured(region: region, child: shapes)),
          );
          // Edges may be off by a little. Were it not laid out in the pixels of
          // the screen, they would be by a lot more.
          expect(apart(without, pictured), lessThan(20));
        }
      }
    });
  }

  testWidgets('a picture is made again whatever changes in it, even where that '
      'is drawn by itself', (tester) async {
    // A symbol has an opacity, and Flutter draws what is in that by itself.
    for (final (before, after) in const [
      (TokenDot(Resource.red, size: 40), TokenDot(Resource.blue, size: 40)),
      (
        TokenDot(Resource.red, size: 40),
        TokenDot(Resource.red, size: 40, faded: true),
      ),
    ]) {
      final first = await seen(tester, Pictured(child: before));
      final second = await seen(tester, Pictured(child: after));
      expect(apart(first, second), greaterThan(60));
      expect(apart(second, await seen(tester, after)), lessThan(20));
    }
  });

  testWidgets('another look reaches what is in a picture', (tester) async {
    const back = CardBack(tier: 2);
    final picture = Lasting(
      of: null,
      builder: () => const Pictured(child: back),
    );
    Future<List<int>> with_(Look look, Widget child) =>
        seen(tester, LookScope(look: look, child: child));
    final looks = [Prototype(), Homespun()];
    final seenIn = [for (final look in looks) await with_(look, picture)];
    expect(apart(seenIn[0], seenIn[1]), greaterThan(20));
    for (final (i, look) in looks.indexed) {
      expect(apart(seenIn[i], await with_(look, back)), lessThan(6));
    }
  });
}
