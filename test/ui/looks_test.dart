import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/looks/look.dart';
import 'package:luminor/ui/looks/looks.dart';
import 'package:luminor/ui/looks/prototype.dart';
import 'package:luminor/ui/looks/starlight.dart';
import 'package:luminor/ui/pieces.dart';
import 'package:material_ui/material_ui.dart';

import '../game/data_test.dart' show shippedData;

/// A look whose pictures come when [arrive] is completed.
class Late extends Prototype {
  final Completer<void> arrive = Completer<void>();

  @override
  Future<void> load() => arrive.future;
}

/// How to get each look there is with none of its pictures there yet, by its
/// id. A new look is to be added here as well.
const Map<String, Look Function()> fresh = {
  'starlight': Starlight.new,
  'prototype': Prototype.new,
};

void main() {
  final data = shippedData();

  test('the looks there are, and what the choice of each is kept under', () {
    // Players have these ids on their devices. A change to one loses the
    // choice of it for them.
    expect([for (final look in looks) look.id], fresh.keys);
    for (final MapEntry(key: id, value: make) in fresh.entries) {
      expect(make().id, id);
      expect(lookNamed(id).runtimeType, make().runtimeType);
    }
    // Each is told from the others by its name where it is chosen.
    expect({for (final look in looks) look.name}, hasLength(looks.length));
    expect(defaultLook, isA<Starlight>());
  });

  test('a look is found by its id, and one that there is not is the '
      'default', () {
    for (final look in looks) {
      expect(lookNamed(look.id), same(look));
    }
    expect(lookNamed('steampunk'), same(defaultLook));
    expect(lookNamed(null), same(defaultLook));
  });

  group('the pictures of Starlight', () {
    const folder = 'assets/looks/starlight';

    /// Has [look] fetch its pictures, and returns the files it asked for.
    /// Those that are among [missing] are not there.
    Future<Set<String>> fetchedBy(
      WidgetTester tester,
      Look look, {
      bool Function(String file)? missing,
    }) async {
      final asked = <String>{};
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final name = Uri.decodeFull(
          const StringCodec().decodeMessage(message)!,
        );
        asked.add(name);
        final file = File(name);
        if (!file.existsSync() || (missing?.call(name) ?? false)) return null;
        return ByteData.sublistView(file.readAsBytesSync());
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      await tester.runAsync(() => look.ready);
      return asked;
    }

    testWidgets('are all there, and there is none that it does not use', (
      tester,
    ) async {
      final asked = await fetchedBy(tester, Starlight());
      final there = {
        for (final file in Directory(folder).listSync())
          if (file.path.endsWith('.webp')) file.path.replaceAll(r'\', '/'),
      };
      expect(asked, there);
    });

    /// The colours a widget comes out in, from left to right and downwards.
    Future<List<int>> seen(WidgetTester tester, Look look, Widget child) async {
      const size = Size(90, 120);
      final key = GlobalKey();
      await tester.pumpWidget(
        LookScope(
          look: look,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox.fromSize(size: size, child: child),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final picture = await box.toImage();
        final bytes = await picture.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        picture.dispose();
        return bytes!.buffer.asUint32List().toList();
      }))!;
    }

    /// Something of every kind that has a picture on it.
    final pieces = <String, Widget>{
      'card-claw-white': CardFace(data.cards.first),
      'back-1': const CardBack(tier: 1),
      'patron-1': PatronTile(data.patrons.first),
    };

    testWidgets('are what is seen, and there is something else to see for '
        'any that is not there', (tester) async {
      final whole = Starlight();
      await fetchedBy(tester, whole);
      final none = Starlight();
      await fetchedBy(tester, none, missing: (_) => true);
      // It has done what it can, and is not waited for any more.
      expect(none.isReady, isTrue);
      for (final MapEntry(:key, :value) in pieces.entries) {
        final with_ = await seen(tester, whole, value);
        final without = await seen(tester, none, value);
        expect(with_, isNot(without), reason: key);
        // Neither is an empty space.
        expect(with_.toSet().length, greaterThan(50), reason: key);
        expect(without.toSet().length, greaterThan(5), reason: key);
      }
    });

    testWidgets('have the name of the game among them, which is read out '
        'whether it is there or not', (tester) async {
      final handle = tester.ensureSemantics();
      final look = Starlight();
      for (final ready in [false, true]) {
        if (ready) await fetchedBy(tester, look);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(child: look.title(56)),
          ),
        );
        expect(find.bySemanticsLabel('Luminor'), findsOneWidget);
        expect(find.byType(Text), ready ? findsNothing : findsOneWidget);
      }
      handle.dispose();
    });
  });

  test('every card has a picture, and the cards that give the same share '
      'them out evenly', () {
    // The pictures are by tier, by what a card gives, and by its place among
    // those: with four pictures for each, no two that are next to each other
    // have the same.
    for (var tier = 1; tier <= tierCount; tier++) {
      for (final resource in Resource.values) {
        final used = <int, int>{};
        for (final card in data.cards) {
          if (card.tier != tier || card.bonus != resource) continue;
          used.update(card.id % 4, (n) => n + 1, ifAbsent: () => 1);
        }
        final counts = used.values.toList()..sort();
        expect(counts.last - counts.first, lessThanOrEqualTo(1));
        final cards = used.values.fold(0, (a, b) => a + b);
        expect(used, hasLength(cards < 4 ? cards : 4));
      }
    }
  });

  testWidgets('a look that has all it draws with is not waited for, and one '
      'that is stuck not for ever', (tester) async {
    final late_ = Late();
    var waited = false;
    unawaited(late_.readyOrLate.then((_) => waited = true));
    await tester.pump(const Duration(seconds: 7));
    expect(waited, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(waited, isTrue);
    expect(late_.isReady, isFalse);

    // They come after all.
    late_.arrive.complete();
    await tester.pump();
    expect(late_.isReady, isTrue);
    waited = false;
    unawaited(late_.readyOrLate.then((_) => waited = true));
    await tester.pump();
    expect(waited, isTrue);
  });

  testWidgets('what stays as it is is only drawn again when something about '
      'it changes', (tester) async {
    var drawn = 0;
    void draw(Look look, Canvas canvas, Size size) {
      drawn++;
      canvas.drawColor(look.ground, BlendMode.src);
    }

    Future<void> show({
      Look? look,
      Object? of = 1,
      Size size = const Size(80, 40),
    }) => tester.pumpWidget(
      LookScope(
        look: look ?? looks.last,
        child: Center(
          child: SizedBox.fromSize(
            size: size,
            child: Still(draw, of: of),
          ),
        ),
      ),
    );

    await show();
    expect(drawn, 1);
    expect(tester.getSize(find.byType(RawImage)), const Size(80, 40));
    await show();
    await show();
    expect(drawn, 1);
    await show(of: 2);
    expect(drawn, 2);
    await show(of: 2, size: const Size(60, 40));
    expect(drawn, 3);
    final late_ = Late();
    await show(of: 2, size: const Size(60, 40), look: late_);
    expect(drawn, 4);
    // Nor is it left as it was when the pictures it is drawn with come.
    unawaited(late_.ready);
    late_.arrive.complete();
    await tester.pump();
    await show(of: 2, size: const Size(60, 40), look: late_);
    expect(drawn, 5);
    // And there is nothing to draw where there is no room.
    await show(of: 3, size: Size.zero);
    expect(drawn, 5);
    expect(tester.takeException(), isNull);
  });

  for (final MapEntry(key: id, value: make) in fresh.entries) {
    testWidgets('$id draws the table and what is behind it, with and without '
        'its pictures', (tester) async {
      final look = make();
      for (final ready in [false, true]) {
        if (ready) await tester.runAsync(() => look.ready);
        for (final size in const [Size(780, 360), Size(412, 915)]) {
          final layout = BoardLayout(size, playerCount: 4, patronCount: 5);
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          look.backdrop(canvas, size, inGame: false);
          look.backdrop(canvas, size, inGame: true);
          look.table(canvas, layout);
          recorder.endRecording().dispose();
        }
      }
    });
  }
}
