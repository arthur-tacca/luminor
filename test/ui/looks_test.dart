import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/arrangement.dart' show wildKind;
import 'package:luminor/ui/avatars.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/clusters.dart';
import 'package:luminor/ui/draw_pile.dart';
import 'package:luminor/ui/looks/afterglow.dart';
import 'package:luminor/ui/looks/bazaar.dart';
import 'package:luminor/ui/looks/bramble.dart';
import 'package:luminor/ui/looks/brushes.dart';
import 'package:luminor/ui/looks/homespun.dart';
import 'package:luminor/ui/looks/illustrated.dart';
import 'package:luminor/ui/looks/look.dart';
import 'package:luminor/ui/looks/looks.dart';
import 'package:luminor/ui/looks/plunder.dart';
import 'package:luminor/ui/looks/prototype.dart';
import 'package:luminor/ui/looks/retries.dart';
import 'package:luminor/ui/looks/starlight.dart';
import 'package:luminor/ui/looks/ultraviolet.dart';
import 'package:luminor/ui/looks/vessels.dart';
import 'package:luminor/ui/pieces.dart';
import 'package:luminor/ui/pulse.dart';
import 'package:luminor/ui/solids.dart';
import 'package:material_ui/material_ui.dart';

import '../game/data_test.dart' show shippedData;

/// A look whose pictures come when [arrive] is completed.
class Late extends Prototype {
  final Completer<void> arrive = Completer<void>();

  @override
  Future<void> load() => arrive.future;
}

/// A look that is left short of something each time it asks, for as long as it
/// is [lacking]. It takes down how often it [asked].
class Short extends Prototype {
  bool lacking = true;
  int asked = 0;
  bool _short = false;
  int _held = 0;

  @override
  bool get isShort => _short;

  @override
  int get held => _held;

  @override
  Future<void> load() async {
    asked++;
    _short = lacking;
    if (!lacking) _held++;
  }
}

/// How to get each look there is with none of its pictures there yet, by its
/// id. A new look is to be added here as well.
final Map<String, Look Function()> fresh = {
  'plunder': Plunder.new,
  'ultraviolet': () => Ultraviolet(Starlight()),
  'starlight': Starlight.new,
  'homespun': Homespun.new,
  'afterglow': Afterglow.new,
  'bramble': Bramble.new,
  'bazaar': Bazaar.new,
  'prototype': Prototype.new,
};

/// Has [look] fetch its pictures, and returns the files it asked for.
/// Those that are among [missing] are not there. It can also be asked
/// [again], for what did not come the last time.
Future<Set<String>> fetchedBy(
  WidgetTester tester,
  Look look, {
  bool Function(String file)? missing,
  bool again = false,
}) async {
  final asked = <String>{};
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMessageHandler('flutter/assets', (message) async {
    final name = Uri.decodeFull(const StringCodec().decodeMessage(message)!);
    asked.add(name);
    final file = File(name);
    if (!file.existsSync() || (missing?.call(name) ?? false)) return null;
    return ByteData.sublistView(file.readAsBytesSync());
  });
  addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
  await tester.runAsync(() => again ? look.again() : look.ready);
  return asked;
}

/// The names of the pictures that are in the folder of a look.
Set<String> inFolderOf(String id) => {
  for (final file in Directory('assets/looks/$id').listSync())
    if (file.uri.pathSegments.last.split('.') case [final name, 'webp']) name,
};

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
  final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final picture = await box.toImage();
    final bytes = await picture.toByteData(format: ui.ImageByteFormat.rawRgba);
    picture.dispose();
    return bytes!.buffer.asUint32List().toList();
  }))!;
}

void main() {
  final data = shippedData();

  for (final look in <IllustratedLook>[Afterglow(), Bramble()]) {
    testWidgets(
      '${look.name} loads each sheet and keeps the title accessible',
      (tester) async {
        final handle = tester.ensureSemantics();
        for (final loaded in [false, true]) {
          if (loaded) await tester.runAsync(() => look.ready);
          await tester.pumpWidget(
            LookScope(
              look: look,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Center(child: look.title(48)),
              ),
            ),
          );
          expect(find.bySemanticsLabel('Luminor'), findsOneWidget);
          expect(find.byType(RawImage), loaded ? findsOneWidget : findsNothing);
        }
        handle.dispose();

        // A missing or undecodable asset is otherwise silently replaced by
        // its fallback, even after the look has finished loading.
        expect(look.pictureNames.toSet(), inFolderOf(look.id));
        for (final name in look.pictureNames) {
          expect(look.pictures[name], isNotNull, reason: name);
        }
      },
    );
  }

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
    // It is the first of them that a first visit gets.
    expect(defaultLook.id, 'plunder');
  });

  test(
    'the game is called Plunder in the look of that name, and Luminor, as it '
    'was at first, in every other',
    () {
      for (final look in looks) {
        expect(look.gameName, look.id == 'plunder' ? 'Plunder' : 'Luminor');
      }
    },
  );

  test(
    'in Plunder a patron is called a pirate, and is recruited. In every other '
    'look it is called a patron, and is taken',
    () {
      for (final look in looks) {
        final plunder = look.id == 'plunder';
        expect(look.patronWord, plunder ? 'pirate' : 'patron');
        expect(
          look.patronChoice,
          plunder
              ? (asked: 'recruit one pirate', button: 'Recruit')
              : (asked: 'choose one patron', button: 'Take patron'),
        );
      }
    },
  );

  test('a look is found by its id, and one that there is not is the '
      'default', () {
    for (final look in looks) {
      expect(lookNamed(look.id), same(look));
    }
    expect(lookNamed('steampunk'), same(defaultLook));
    expect(lookNamed(null), same(defaultLook));
  });

  /// The looks that have pictures of their own for everything.
  for (final (name, make, card) in [
    ('Starlight', Starlight.new, 'claw'),
    ('Homespun', Homespun.new, 'needle'),
    ('Plunder', Plunder.new, 'spyglass'),
    ('Bazaar', Bazaar.new, 'mortar'),
  ]) {
    group('the pictures of $name', () {
      final id = name.toLowerCase();

      testWidgets('are all there, and there is none that is not used', (
        tester,
      ) async {
        expect(await fetchedBy(tester, make()), {
          for (final name in inFolderOf(id)) 'assets/looks/$id/$name.webp',
        });
      });

      /// Something of every kind that has a picture on it, by the name of
      /// that.
      final pieces = <String, Widget>{
        'card-$card-white': CardFace(data.cards.first),
        'back-1': const CardBack(tier: 1),
        'patron-1': PatronTile(data.patrons.first),
        'token-red': TokenPiece(kind: Resource.red.index, thickness: 0),
        'token-wild': const TokenPiece(kind: wildKind, thickness: 0),
        'an avatar': const AvatarDisc(avatar: 0),
        'an avatar that is marked': const AvatarDisc(avatar: 0, marked: true),
      };

      testWidgets('are what is seen, and there is something else to see for '
          'any that is not there', (tester) async {
        final whole = make();
        await fetchedBy(tester, whole);
        final none = make();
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
        final look = make();
        for (final ready in [false, true]) {
          if (ready) await fetchedBy(tester, look);
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: Center(child: look.title(56)),
            ),
          );
          expect(find.bySemanticsLabel(look.gameName), findsOneWidget);
          expect(find.byType(Text), ready ? findsNothing : findsOneWidget);
        }
        handle.dispose();
      });
    });
  }

  testWidgets('all go over their rings in Plunder', (tester) async {
    final look = Plunder();
    await fetchedBy(tester, look);
    final over = <String>{}, beyond = <String>{};
    for (final (avatar, (name, _)) in look.faces.indexed) {
      // The disc is 60 across, in the middle of 90 x 120.
      final colours = await seen(
        tester,
        look,
        Padding(
          padding: const EdgeInsets.all(15),
          child: AvatarDisc(avatar: avatar),
        ),
      );
      final ring = <int>{};
      for (final (i, colour) in colours.indexed) {
        final out = Offset(i % 90 - 44.5, i ~/ 90 - 59.5).distance / 30;
        if (out > 0.94 && out < 0.96) ring.add(colour);
        if (out > 1.03 && colour >> 24 > 0) beyond.add(name);
      }
      // The middle of the ring itself is all of one colour.
      if (ring.length > 1) over.add(name);
    }
    final all = {for (final (name, _) in look.faces) name};
    expect(over, all);
    // They go a little further than the ring does.
    expect(beyond, all);
  });

  group('the pictures that Ultraviolet has in the place of those of '
      'Starlight', () {
    testWidgets('are all there, and there is none that is not used', (
      tester,
    ) async {
      final starlights = inFolderOf('starlight');
      final own = inFolderOf('ultraviolet');
      expect(own, isNotEmpty);
      // The black light throws none about, for a picture to be in its place.
      expect(own.difference(starlights), {'glow-black'});
      expect(await fetchedBy(tester, Ultraviolet(Starlight())), {
        for (final name in starlights.union(own))
          'assets/looks/${own.contains(name) ? 'ultraviolet' : 'starlight'}/'
              '$name.webp',
      });
    });

    testWidgets('are only fetched once where both have the same', (
      tester,
    ) async {
      final starlight = Starlight();
      await fetchedBy(tester, starlight);
      expect(await fetchedBy(tester, Ultraviolet(starlight)), {
        for (final name in inFolderOf('ultraviolet'))
          'assets/looks/ultraviolet/$name.webp',
      });
    });

    testWidgets('are asked for again by the other if they did not come', (
      tester,
    ) async {
      const lost = 'assets/looks/starlight/sky.webp';
      final starlight = Starlight();
      await fetchedBy(tester, starlight, missing: (file) => file == lost);
      expect(await fetchedBy(tester, Ultraviolet(starlight)), {
        for (final name in inFolderOf('ultraviolet'))
          'assets/looks/ultraviolet/$name.webp',
        lost,
      });
    });

    /// Everything that is of a resource. The card asks for none that is black.
    Map<String, Widget> of(Resource resource) => {
      'token of $resource': TokenPiece(kind: resource.index, thickness: 0),
      'card of $resource': CardFace(
        data.cards.firstWhere(
          (card) => card.bonus == resource && card.cost[Resource.black] == 0,
        ),
      ),
      'light of $resource': Emblem(resource, size: 90, light: 0),
      'symbol of $resource': TokenDot(resource, size: 90),
      'bonus of $resource': BonusChip(
        resource: resource,
        count: 1,
        width: 90,
        height: 90,
      ),
    };

    testWidgets('are the same in both but for what is purple in one of them, '
        'or would be too near to that', (tester) async {
      final starlight = Starlight();
      final ultraviolet = Ultraviolet(starlight);
      await fetchedBy(tester, starlight);
      await fetchedBy(tester, ultraviolet);
      for (final (alike, widgets) in [
        for (final resource in Resource.values)
          (resource != Resource.black, of(resource)),
        for (var tier = 1; tier <= tierCount; tier++)
          (tier != 3, {'back $tier': CardBack(tier: tier)}),
        for (final patron in data.patrons)
          if (patron.requirement[Resource.black] == 0)
            (
              // These two have robots on another ground.
              patron.id != 5 && patron.id != 6,
              {'patron ${patron.id}': PatronTile(patron)},
            ),
      ]) {
        for (final MapEntry(:key, :value) in widgets.entries) {
          final here = await seen(tester, ultraviolet, value);
          final there = await seen(tester, starlight, value);
          expect(here, alike ? there : isNot(there), reason: key);
        }
      }
    });

    testWidgets('are never replaced by a black one in Ultraviolet, even if its '
        'own are not there', (tester) async {
      final starlight = Starlight();
      await fetchedBy(tester, starlight);
      final whole = Ultraviolet(starlight);
      await fetchedBy(tester, whole);
      final lost = Ultraviolet(starlight);
      await fetchedBy(
        tester,
        lost,
        missing: (file) => file.contains('ultraviolet'),
      );
      for (final look in [whole, lost]) {
        for (final MapEntry(:key, :value) in of(Resource.black).entries) {
          final colours = await seen(tester, look, value);
          var (red, green, blue) = (0, 0, 0);
          for (final colour in colours) {
            red += colour & 0xFF;
            green += colour >> 8 & 0xFF;
            blue += colour >> 16 & 0xFF;
          }
          // Purple has more blue than red, and more red than green. In white,
          // black and grey there is as much of each.
          expect(blue - red, greaterThan(10 * colours.length), reason: key);
          expect(red - green, greaterThan(10 * colours.length), reason: key);
        }
      }
    });
  });

  group('the lights of Starlight and Ultraviolet', () {
    /// The [child] with all the lights in it that strong, in percent.
    Widget at(int strength, Widget child) => Pulsing(
      Pulse.steady,
      reach: (least: 0, most: strength),
      cards: true,
      child: child,
    );

    /// How bright it is in all, out of what is seen from [from] to [to] away
    /// from the middle. The token goes as far as 1.
    double brightness(List<int> colours, [double from = 0, double to = 9]) {
      const width = 90;
      const height = 120;
      var sum = 0;
      var count = 0;
      for (final (i, colour) in colours.indexed) {
        final x = (i % width + 0.5) / width * 2 - 1;
        final y = (i ~/ width + 0.5) / height * 2 - 1;
        final away = sqrt(x * x + y * y);
        if (away < from || away >= to) continue;
        sum += (colour & 0xFF) + (colour >> 8 & 0xFF) + (colour >> 16 & 0xFF);
        count++;
      }
      return sum / count;
    }

    /// How far apart two pictures are where they are furthest from being the
    /// same, out of 255.
    int apart(List<int> one, List<int> other) => [
      for (final (i, colour) in one.indexed)
        for (var shift = 0; shift < 32; shift += 8)
          ((colour >> shift & 0xFF) - (other[i] >> shift & 0xFF)).abs(),
    ].reduce(max);

    testWidgets('are halfway up as they are on cards on which they stay as '
        'they are', (tester) async {
      final starlight = Starlight();
      for (final look in [starlight, Ultraviolet(starlight)]) {
        await fetchedBy(tester, look);
        for (final resource in Resource.values) {
          final card = data.cards.firstWhere((card) => card.bonus == resource);
          final still = await seen(tester, look, CardFace(card));
          Future<List<int>> lit(int strength) =>
              seen(tester, look, at(strength, CardFace(card)));
          expect(apart(await lit(50), still), lessThan(4));
          for (final strength in [25, 100]) {
            expect(apart(await lit(strength), still), greaterThan(40));
          }
        }
      }
    });

    testWidgets('are lit halfway up, and from there on burn brighter and throw '
        'more about', (tester) async {
      final look = Ultraviolet(Starlight());
      await fetchedBy(tester, look);
      for (var kind = 0; kind <= wildKind; kind++) {
        // For 0%, 25% and so on: the light itself, the plate that it is on, and
        // the table.
        final lights = <double>[];
        final plates = <double>[];
        final tables = <double>[];
        for (final strength in [0, 25, 50, 75, 100]) {
          final token = await seen(
            tester,
            look,
            at(strength, TokenPiece(kind: kind, thickness: 0)),
          );
          lights.add(brightness(token, 0, 0.2));
          plates.add(brightness(token, 0.6, 0.7));
          tables.add(
            brightness(
              await seen(tester, look, at(strength, TokenLight(kind: kind))),
            ),
          );
        }
        final [off, _, halfway, _, most] = lights;
        expect(off, lessThan(0.3 * most), reason: '$kind');
        expect(halfway - off, greaterThan(0.6 * (most - off)), reason: '$kind');
        // There is not much more to a white one. Nothing is brighter than that.
        expect(most, greaterThan(halfway + 10), reason: '$kind');
        for (var i = 1; i < 5; i++) {
          expect(lights[i], greaterThan(lights[i - 1]), reason: '$kind');
          expect(plates[i], greaterThan(plates[i - 1]), reason: '$kind');
        }
        for (final (i, share) in [0, 0.15, 0.3, 0.65, 1].indexed) {
          expect(tables[i] / tables[4], closeTo(share, 0.02), reason: '$kind');
        }
      }
    });
  });

  group('what is written can be read in every look:', () {
    /// How far apart two colours are in how bright they are, which is what it
    /// takes to read one on the other: from 1 for the same to 21 for black on
    /// white. Large letters need 3, small ones 4.5.
    double contrast(Color one, Color other) {
      final (a, b) = (one.computeLuminance(), other.computeLuminance());
      return (max(a, b) + 0.05) / (min(a, b) + 0.05);
    }

    for (final look in looks) {
      test(look.name, () {
        final dimmed = Color.alphaBlend(look.dimming, look.ground);
        expect(contrast(look.words, look.ground), greaterThan(7));
        expect(contrast(look.lesserWords, look.ground), greaterThan(4.5));
        expect(contrast(look.tooHigh, look.ground), greaterThan(4.5));
        // Who has no points is said over the table while that is dimmed.
        expect(contrast(look.lesserWords, dimmed), greaterThan(4.5));
        for (final strong in [false, true]) {
          expect(
            contrast(
              look.buttonInk(strong: strong),
              look.buttonGround(strong: strong),
            ),
            greaterThan(3),
          );
        }
        // Flutter draws its own parts to go with that.
        expect(
          look.brightness,
          ThemeData.estimateBrightnessForColor(look.ground),
        );
        // A figure with a line round it is read by that line, wherever it is.
        for (final Lettering ink in [
          look.cardPoints,
          look.tilePoints,
          for (final resource in [null, ...Resource.values])
            look.count(resource, lit: true),
        ]) {
          if (ink.line case final line?) {
            expect(contrast(ink.colour, line), greaterThan(4.5));
          }
        }
      });
    }

    /// The colour in the middle of what [draw] draws, or of 20 rows of that that begin
    /// somewhere else.
    Future<Color> middle(
      WidgetTester tester,
      Look look,
      void Function(Look look, Canvas canvas, Size size) draw,
      Object of, {
      int from = 50,
    }) async {
      final pixels = await seen(tester, look, Drawn(draw, of: of));
      final sums = [0, 0, 0];
      for (var y = from; y < from + 20; y++) {
        for (var x = 35; x < 55; x++) {
          for (var part = 0; part < 3; part++) {
            sums[part] += pixels[y * 90 + x] >> (8 * part) & 0xff;
          }
        }
      }
      final [red, green, blue] = [for (final sum in sums) sum ~/ 400];
      return Color.fromARGB(255, red, green, blue);
    }

    testWidgets('the numbers by the draw piles', (tester) async {
      for (final MapEntry(key: id, value: make) in fresh.entries) {
        final look = make();
        await fetchedBy(tester, look);
        for (var tier = 1; tier <= tierCount; tier++) {
          final (:colour, :line) = look.deckLabelInk(tier);
          expect(line, isNull);
          final label = await middle(
            tester,
            look,
            (look, canvas, size) => look.deckLabel(
              canvas,
              rounded(Offset.zero & size, size.width * 0.2),
              tier,
            ),
            (id, tier),
          );
          expect(
            contrast(colour, label),
            greaterThan(4.5),
            reason: 'tier $tier in $id',
          );
          if (look is! VesselLook) continue;
          // It has the colour of the picture that is on the backs of those cards.
          final back = await middle(
            tester,
            look,
            (look, canvas, size) => look.cardBack(canvas, size, tier),
            (id, 'back', tier),
            from: 15,
          );
          final [hue, other] = [
            for (final each in [label, back]) HSLColor.fromColor(each).hue,
          ];
          expect(hue, closeTo(other, 15), reason: 'tier $tier in $id');
        }
      }
    });

    testWidgets('the numbers in the hands', (tester) async {
      for (final MapEntry(key: id, value: make) in fresh.entries) {
        final look = make();
        await fetchedBy(tester, look);
        for (final resource in [null, ...Resource.values]) {
          final ink = look.heldCount(resource);
          final reason = '$resource in $id';
          if (ink.line case final line?) {
            expect(
              contrast(ink.colour, line),
              greaterThan(4.5),
              reason: reason,
            );
            continue;
          }
          // One without a line round it is read by what it is on.
          final dot = await middle(
            tester,
            look,
            (look, canvas, size) => look.heldDot(
              canvas,
              Size.square(size.width),
              resource,
              lit: true,
            ),
            (id, 'dot', resource),
          );
          expect(contrast(ink.colour, dot), greaterThan(3), reason: reason);
          if (resource == null) continue;
          final chip = await middle(
            tester,
            look,
            (look, canvas, size) =>
                look.heldChip(canvas, size, resource, lit: true),
            (id, 'chip', resource),
          );
          expect(contrast(ink.colour, chip), greaterThan(3), reason: reason);
        }
      }
    });
  });

  test('Ultraviolet calls the light that is purple in it by that colour, and '
      'only that one', () {
    final look = lookNamed('ultraviolet');
    expect(
      [for (final resource in Resource.values) look.wordFor(resource)],
      ['white', 'blue', 'green', 'red', 'purple'],
    );
    final card = data.cards.firstWhere(
      (card) => card.bonus == Resource.black && card.cost[Resource.red] > 0,
    );
    final other = lookNamed('starlight');
    expect(describeCard(card, other), contains(' black card, '));
    expect(describeCard(card, look), contains(' purple card, '));
    expect(
      describeCard(card, look).replaceAll('purple', 'black'),
      describeCard(card, other),
    );
    final patron = data.patrons.firstWhere(
      (patron) => patron.requirement[Resource.black] > 0,
    );
    expect(describePatron(patron, look), contains(' purple'));
    expect(describePatron(patron, look), isNot(contains('black')));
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

  testWidgets(
    'a draw pile has the back of any other card, with nothing but the '
    'light on it',
    (tester) async {
      // How much two pictures differ in one of their colours at the most. It goes by small
      // squares of them, as no line is as sharp where it is laid on more than once.
      double apart(List<int> one, List<int> other) {
        const wide = 90, square = 6;
        var most = 0.0;
        for (var bits = 0; bits < 24; bits += 8) {
          final sums = <(int, int), int>{};
          for (final (i, a) in one.indexed) {
            final at = (i % wide ~/ square, i ~/ wide ~/ square);
            final more = (a >> bits & 0xFF) - (other[i] >> bits & 0xFF);
            sums.update(at, (sum) => sum + more, ifAbsent: () => more);
          }
          for (final sum in sums.values) {
            most = max(most, sum.abs() / (square * square));
          }
        }
        return most;
      }

      const out = BoardLayout.deckOut;
      for (final MapEntry(key: id, value: make) in fresh.entries) {
        final look = make();
        for (final ready in [false, true]) {
          if (ready) await tester.runAsync(() => look.ready);
          for (final tier in [1, 2, 3]) {
            final card = await seen(
              tester,
              look,
              Drawn((look, canvas, size) {
                look.cardBack(canvas, size, tier);
                look.deckLight(canvas, size, out);
              }, of: tier),
            );
            final pile = await seen(
              tester,
              look,
              DeckFace(tier: tier, out: out),
            );
            expect(
              apart(card, pile),
              lessThan(12),
              reason: '$id, tier $tier, ${ready ? 'with' : 'without'} pictures',
            );
          }
        }
      }
    },
  );

  testWidgets('all cards beside vessels have the same line round them', (
    tester,
  ) async {
    Future<int> lineOf(Look look, {required bool heldUp}) async {
      final lines = <int>{};
      for (final resource in Resource.values) {
        final card = data.cards.firstWhere((card) => card.bonus == resource);
        final face = CardFace(card, heldUp: heldUp);
        final pixels = await seen(tester, look, face);
        // The first and the last point of a row half way down.
        lines.addAll([pixels[60 * 90], pixels[60 * 90 + 89]]);
      }
      expect(lines, hasLength(1), reason: '${look.name}, held up: $heldUp');
      return lines.first;
    }

    for (final make in fresh.values) {
      final look = make();
      if (look is! VesselLook) continue;
      final onTable = await lineOf(look, heldUp: false);
      final heldUp = await lineOf(look, heldUp: true);
      // Over the dimmed table it is a pale one, and on the planks it is black.
      expect(heldUp & 0xFF, greaterThan(0xA0), reason: look.name);
      expect(onTable, look is Plunder ? 0xFF000000 : heldUp, reason: look.name);
    }
  });

  testWidgets('a draw pile shows all the dots of its tier', (tester) async {
    // It stands on its right edge with half of it in the table. So the dots are in the left
    // half of a back, one above another.
    expect(BoardLayout.deckOut, 0.5);
    for (final MapEntry(key: id, value: make) in fresh.entries) {
      final look = make();
      for (final ready in [false, true]) {
        if (ready) await tester.runAsync(() => look.ready);
        for (var tier = 1; tier <= tierCount; tier++) {
          final pixels = await seen(tester, look, CardBack(tier: tier));
          // How light it is about a place that is so many dots [down] from the middle, where
          // they are or [across] from there.
          double light(double down, {bool across = false}) {
            final x = across ? 65 : 24;
            final y = 60 + (down * 22).round();
            var sum = 0.0;
            for (var i = -4; i <= 4; i++) {
              for (var j = -4; j <= 4; j++) {
                final bits = pixels[(y + j) * 90 + x + i];
                sum += Color.fromARGB(
                  255,
                  bits & 0xff,
                  bits >> 8 & 0xff,
                  bits >> 16 & 0xff,
                ).computeLuminance();
              }
            }
            return sum / 81;
          }

          final places = [for (var i = 0; i < tier; i++) i - (tier - 1) / 2];
          final dots = places.map(light);
          final others = [
            for (final place in places) light(place, across: true),
            // There are no more of them above or below those.
            light(places.first - 1),
            light(places.last + 1),
          ];
          expect(
            dots.reduce(min),
            greaterThan(others.reduce(max) * 1.5),
            reason: '$id, tier $tier, ${ready ? 'with' : 'without'} pictures',
          );
        }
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

  testWidgets('a look that was left short of pictures asks again for those '
      'that did not come, one of them first, and for no others', (
    tester,
  ) async {
    final look = Plunder();
    bool avatar(String file) => file.contains('/avatar-');
    final all = await fetchedBy(tester, look, missing: avatar);
    final lost = all.where(avatar).toSet();
    expect(lost.length, greaterThan(1));
    // It has done what it can, and says that this was not all.
    expect(look.isReady, isTrue);
    expect(look.isShort, isTrue);
    expect(look.fetched, 1);

    // One is asked for by itself. While that does not come the others are
    // left alone, and there is nothing to draw again.
    final inVain = await fetchedBy(tester, look, missing: avatar, again: true);
    expect(inVain, hasLength(1));
    expect(lost, containsAll(inVain));
    expect(look.isShort, isTrue);
    expect(look.fetched, 1);

    // When it comes, so do all the others.
    expect(await fetchedBy(tester, look, again: true), lost);
    expect(look.isShort, isFalse);
    expect(look.fetched, 2);
    expect(await fetchedBy(tester, look, again: true), isEmpty);
    expect(look.fetched, 2);
  });

  testWidgets('a single picture that did not come is asked for again like '
      'any other, and a look that is short of nothing asks for nothing', (
    tester,
  ) async {
    const title = 'assets/looks/bazaar/title.webp';
    final look = Bazaar();
    // Not before it has been asked for anything at all.
    expect(await fetchedBy(tester, look, again: true), isEmpty);
    expect(look.isReady, isFalse);

    await fetchedBy(tester, look, missing: (file) => file == title);
    expect(look.isShort, isTrue);
    expect(await fetchedBy(tester, look, again: true), {title});
    expect(look.isShort, isFalse);
    expect(look.fetched, 2);

    final whole = Bazaar();
    await fetchedBy(tester, whole);
    expect(whole.isShort, isFalse);
    expect(await fetchedBy(tester, whole, again: true), isEmpty);
    expect(whole.fetched, 1);
  });

  testWidgets('what Ultraviolet has of the pictures of Starlight is asked for '
      'again by whichever of the two is', (tester) async {
    bool shared(String file) => file.contains('starlight/back-');
    final starlight = Starlight();
    final ultraviolet = Ultraviolet(starlight);
    final asked = await fetchedBy(tester, ultraviolet, missing: shared);
    final lost = asked.where(shared).toSet();
    expect(lost, isNotEmpty);
    expect(ultraviolet.isShort, isTrue);
    expect(await fetchedBy(tester, ultraviolet, again: true), lost);
    expect(ultraviolet.isShort, isFalse);
    // Starlight has them as well then.
    expect(await fetchedBy(tester, starlight), isNot(containsAll(lost)));
    expect(starlight.isShort, isFalse);
  });

  testWidgets('a look that was left short of something is asked again by '
      'itself, after ever longer, until it has all of it', (tester) async {
    final whole = Short()..lacking = false;
    final short = Short();
    final never = Short();
    final retries = Retries([whole, short, never]);
    addTearDown(retries.dispose);
    unawaited(whole.ready);
    unawaited(short.ready);
    await tester.pump();
    expect((whole.asked, short.asked, never.asked), (1, 1, 0));

    // After 2 seconds, and then after 4, 8 and 16 more, and from there on
    // every 30.
    var asked = 1;
    for (final pause in [...Retries.pauses, 30, 30]) {
      await tester.pump(Duration(seconds: pause - 1));
      expect(short.asked, asked, reason: 'before $pause seconds are over');
      await tester.pump(const Duration(seconds: 1));
      expect(short.asked, ++asked, reason: 'after $pause seconds');
    }
    expect(asked, 8);

    // What was missing comes, and that is the end of it. The next time that
    // something is missing it begins with the short pauses again.
    short.lacking = false;
    await tester.pump(const Duration(seconds: 30));
    expect(short.asked, 9);
    expect(short.isShort, isFalse);
    await tester.pump(const Duration(minutes: 10));
    expect(short.asked, 9);

    // One that is short of nothing is left alone, and so is one that nobody
    // has asked for anything yet.
    expect((whole.asked, never.asked), (1, 0));
    never.lacking = true;
    unawaited(never.ready);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(never.asked, 2);
  });

  testWidgets('nothing is asked for again while nobody can see it, and it is '
      'at once when somebody can', (tester) async {
    final short = Short();
    final retries = Retries([short]);
    addTearDown(retries.dispose);
    unawaited(short.ready);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 4));
    expect(short.asked, 3);

    retries.resting = true;
    await tester.pump(const Duration(minutes: 10));
    expect(short.asked, 3);

    // Whoever comes back may well have a network again. If not, it goes on
    // from the short pauses.
    retries.resting = false;
    await tester.pump();
    expect(short.asked, 4);
    await tester.pump(const Duration(seconds: 2));
    expect(short.asked, 5);
    await tester.pump(const Duration(seconds: 4));
    expect(short.asked, 6);

    // Once it is done with, there is nothing left that would ask.
    retries.dispose();
    await tester.pump(const Duration(minutes: 10));
    expect(short.asked, 6);
  });

  test('a light spreads evenly round the ends of something thin', () async {
    const place = Rect.fromLTWH(30, 30, 80, 8);
    const scale = 4;
    final recorder = ui.PictureRecorder();
    // It is asked to be rounder there than it can be.
    spread(
      Canvas(recorder)..scale(scale.toDouble()),
      rounded(place, 9),
      12,
      const Color(0xFFFFFFFF),
      strength: 1,
    );
    const wide = 140 * scale;
    final picture = await recorder.endRecording().toImage(wide, 68 * scale);
    final bytes = (await picture.toByteData())!;
    int lightAt(Offset at) {
      final Offset(:dx, :dy) = at * scale.toDouble();
      return bytes.getUint8((dy.floor() * wide + dx.floor()) * 4 + 3);
    }

    // It is the same wherever it has come as far.
    final light = lightAt(place.topCenter.translate(0, -5));
    expect(light, inInclusiveRange(60, 120));
    for (var angle = 0; angle <= 180; angle += 15) {
      final up = Offset.fromDirection(-angle * pi / 180, 4 + 5);
      final end = up.dx < 0 ? place.left + 4 : place.right - 4;
      expect(
        lightAt(Offset(end, place.center.dy) + up),
        closeTo(light, 10),
        reason: '$angle degrees',
      );
    }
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
    expect(tester.getSize(find.byType(CustomPaint)), const Size(80, 40));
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
    // Some may come later than the rest. It is drawn again when they have, and
    // not when they were asked for in vain.
    final short = Short();
    unawaited(short.ready);
    await tester.pump();
    await show(of: 2, size: const Size(60, 40), look: short);
    expect(drawn, 6);
    unawaited(short.again());
    await tester.pump();
    await show(of: 2, size: const Size(60, 40), look: short);
    expect(drawn, 6);
    short.lacking = false;
    unawaited(short.again());
    await tester.pump();
    await show(of: 2, size: const Size(60, 40), look: short);
    expect(drawn, 7);
    // And there is nothing to draw where there is no room.
    await show(of: 3, size: Size.zero);
    expect(drawn, 7);
    expect(tester.takeException(), isNull);
  });

  for (final MapEntry(key: id, value: make) in fresh.entries) {
    testWidgets(
      '$id draws the table and what is behind it, and the draw piles on '
      'it, with and without its pictures',
      (tester) async {
        final look = make();
        final setup = shippedData().setupFor(4);
        final coloured = look.statureOf(Resource.white);
        final wild = look.statureOf(null);
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1;
        for (final ready in [false, true]) {
          if (ready) await tester.runAsync(() => look.ready);
          for (final size in const [Size(780, 360), Size(412, 915)]) {
            final layout = BoardLayout(
              size,
              playerCount: 4,
              patronCount: 5,
              clusters: coloured == null || wild == null
                  ? Clusters.piles(setup)
                  : Clusters.ways(
                      setup,
                      coloured: coloured,
                      wild: wild,
                      wildFooting: look.wildFooting,
                    ),
            );
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder);
            look.backdrop(canvas, size, inGame: false);
            look.backdrop(canvas, size, inGame: true);
            look.table(canvas, layout, Offset.zero & size);
            recorder.endRecording().dispose();
            // One as it is when a game begins, one with a single card and an empty one.
            tester.view.physicalSize = size;
            await tester.pumpWidget(
              LookScope(
                look: look,
                child: Stack(
                  textDirection: TextDirection.ltr,
                  children: [
                    for (final (i, cards) in [40, 1, 0].indexed)
                      DrawPile(layout: layout, tier: i + 1, cards: cards),
                  ],
                ),
              ),
            );
            expect(tester.takeException(), isNull);
          }
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
