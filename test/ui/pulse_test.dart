import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/pulse.dart';

/// How often in a second the lights are looked at here.
const int often = 30;

/// How far up the lights of all kinds are at each of those times, for so many
/// [seconds], or with those on the [cards] in the market after them.
List<List<double>> seen(Pulse pulse, int seconds, {bool cards = false}) => [
  for (var i = 0; i < seconds * often; i++)
    [
      for (var light = 0; light < (cards ? looseLights : marketLights); light++)
        pulse.heightOf(light, i / often, cards: cards),
    ],
];

/// The most that two [lights] are ever apart in [seconds].
double apart(Pulse pulse, (int, int) lights, int seconds) => [
  for (var i = 0; i < seconds * often; i++)
    (pulse.heightOf(lights.$1, i / often) -
            pulse.heightOf(lights.$2, i / often))
        .abs(),
].reduce(max);

/// When the light of a [kind] glows in [times], from when to when in seconds,
/// where it is low in between. What has begun before or goes on after that is
/// left out.
List<(double, double)> glowsOf(int kind, List<List<double>> times) {
  final glows = <(double, double)>[];
  int? begun;
  for (var i = 1; i < times.length; i++) {
    final was = times[i - 1][kind] > 1e-9;
    final now = times[i][kind] > 1e-9;
    if (now && !was) begun = i - 1;
    if (was && !now && begun != null) glows.add((begun / often, i / often));
  }
  return glows;
}

/// Whether a flickering [light] goes all the way up at [from] or [to], between
/// them or within half a second of them, all in steps of [times].
bool goesUpAbout(List<List<double>> times, int light, int from, int to) => times
    .sublist(max(0, from - often ~/ 2), min(times.length, to + often ~/ 2))
    .any((all) => all[light] > 0.26);

/// A timer that goes off when it is told to.
class HandTimer implements Timer {
  HandTimer(this._goesOff);

  final void Function(Timer timer) _goesOff;

  @override
  int tick = 0;

  @override
  bool isActive = true;

  void goOff(int tick) {
    this.tick = tick;
    _goesOff(this);
  }

  @override
  void cancel() => isActive = false;
}

/// How strong each of the [lights] is whenever it is looked whether they are to
/// be drawn again, for so many [seconds], with what [before] does to them just
/// before that.
List<List<double>> drawnBy(
  Lights lights,
  int seconds, {
  void Function(double seconds)? before,
}) {
  late HandTimer timer;
  return runZoned(
    () {
      lights.addListener(() {});
      final times = [
        for (var tick = 1; tick * 33 < seconds * 1000; tick++)
          () {
            before?.call(tick * 0.033);
            timer.goOff(tick);
            return [
              for (var light = 0; light < looseLights; light++)
                lights.strengthOf(light),
            ];
          }(),
      ];
      lights.dispose();
      return times;
    },
    zoneSpecification: ZoneSpecification(
      createPeriodicTimer: (self, parent, zone, period, goesOff) =>
          timer = HandTimer(goesOff),
    ),
  );
}

void main() {
  test('unless it is steady, every light goes all the way down and up', () {
    for (final pulse in Pulse.values) {
      final times = seen(pulse, 400, cards: true);
      for (var light = 0; light < looseLights; light++) {
        final strengths = [for (final all in times) all[light]]..sort();
        final reason = '$light, ${pulse.title}';
        expect(strengths.first, greaterThanOrEqualTo(-1e-9));
        expect(strengths.last, lessThanOrEqualTo(1 + 1e-9));
        expect(strengths.last, closeTo(1, 0.01), reason: reason);
        expect(
          strengths.first,
          closeTo(pulse == Pulse.steady ? 1 : 0, 0.01),
          reason: reason,
        );
      }
    }
  });

  test('no light ever jumps', () {
    for (final pulse in Pulse.values) {
      final times = seen(pulse, 600, cards: true);
      final step = pulse == Pulse.flickering ? 0.22 : 0.06;
      for (var i = 1; i < times.length; i++) {
        for (var light = 0; light < looseLights; light++) {
          expect(
            (times[i][light] - times[i - 1][light]).abs(),
            lessThan(step),
            reason: '$light at ${i / often} s, ${pulse.title}',
          );
        }
      }
    }
  });

  test('the lights on the cards in the market are numbered after those in the '
      'tokens, each next to the one before it, and all others after them', () {
    final places = {
      for (var tier = 1; tier <= tierCount; tier++)
        for (var slot = 0; slot < marketSize; slot++)
          InMarket(tier, slot).light: InMarket(tier, slot),
    };
    expect(
      places.keys,
      unorderedEquals([
        for (var light = marketLights; light < looseLights; light++) light,
      ]),
    );
    for (var light = marketLights + 1; light < looseLights; light++) {
      final InMarket(:tier, :slot) = places[light]!;
      final before = places[light - 1]!;
      expect((tier - before.tier).abs() + (slot - before.slot).abs(), 1);
    }

    // Of the others, no two that are out at the same time are alike.
    const spread = ScoreSpread([]);
    for (final out in <List<Place>>[
      [for (var i = 0; i < reserveLimit; i++) OnShow(i, reserveLimit)],
      [for (var i = 0; i < 36; i++) OffDeck(1, 36 - i, i, 1)],
      [
        for (var player = 0; player < 4; player++)
          for (var group = 0; group < ScoreSpread.patrons; group++)
            for (var i = 0; i < 9; i++) OnScores(player, group, i, spread),
      ],
    ]) {
      final lights = [for (final place in out) place.light!];
      expect(lights.toSet(), hasLength(out.length));
      expect(lights, everyElement(greaterThanOrEqualTo(looseLights)));
    }
    // It takes the one that it has along to the staging area and into a hand.
    expect(const OnStage(0, faceUp: true).light, isNull);
    expect(const HeldReserved(0, 0, 1).light, isNull);
  });

  test('the tokens go as they do without the cards, and no two cards go '
      'together, unless all do or it is every other one', () {
    for (final pulse in [Pulse.nowAndThen, Pulse.oneByOne, Pulse.drifting]) {
      for (var i = 0; i < 60; i++) {
        for (var kind = 0; kind <= wildKind; kind++) {
          expect(
            pulse.heightOf(kind, i * 0.7, cards: true),
            pulse.heightOf(kind, i * 0.7),
          );
        }
      }
      // Those in the market, and any that are out to be looked at.
      for (var one = marketLights; one < looseLights + 5; one++) {
        for (var other = 0; other < one; other++) {
          expect(
            apart(pulse, (one, other), 120),
            greaterThan(other < marketLights ? 0.4 : 0.8),
            reason: '$one and $other, ${pulse.title}',
          );
        }
      }
    }
  });

  for (final (cards, all) in [
    (false, 'the tokens'),
    (true, 'the tokens and the cards'),
  ]) {
    test('rarely: no more than one of $all glows, briefly, and the next begins '
        '10 to 20 seconds after it did', () {
      final lights = cards ? looseLights : marketLights;
      final times = seen(Pulse.rarely, 3600, cards: cards);
      for (final all in times) {
        expect(
          all.where((strength) => strength > 1e-9).length,
          lessThanOrEqualTo(1),
        );
      }
      final glows = [
        for (var light = 0; light < lights; light++)
          for (final (from, to) in glowsOf(light, times)) (from, to, light),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      expect(glows.length, inInclusiveRange(3600 ~/ 20, 3600 ~/ 10));
      final waits = <double>[];
      for (final (i, (from, to, kind)) in glows.indexed) {
        expect(to - from, lessThan(2.2));
        if (i == 0) continue;
        final (before, _, other) = glows[i - 1];
        expect(kind, isNot(other));
        waits.add(from - before);
      }
      waits.sort();
      expect(waits.first, inInclusiveRange(10 - 0.1, 12));
      expect(waits.last, inInclusiveRange(18, 20 + 0.1));
      // All of them have their turns.
      expect(glows.map((glow) => glow.$3).toSet(), hasLength(lights));
    });
  }

  test('now and then: each glows by itself, once in a while and never as '
      'regularly as a clock', () {
    final times = seen(Pulse.nowAndThen, 1200);
    final begins = <double>{};
    for (var kind = 0; kind <= wildKind; kind++) {
      final glows = glowsOf(kind, times);
      expect(glows.length, inInclusiveRange(1200 ~/ 15 - 2, 1200 ~/ 15 + 1));
      final waits = [
        for (var i = 1; i < glows.length; i++) glows[i].$1 - glows[i - 1].$1,
      ]..sort();
      expect(waits.first, lessThan(8));
      expect(waits.last, greaterThan(22));
      begins.addAll(glows.map((glow) => glow.$1));
    }
    // Hardly any two begin at the same moment.
    expect(begins.length, greaterThan(6 * 1200 ~/ 15 * 0.9));
  });

  test('one by one: they are at their strongest in the order of the '
      'resources, the wild one last, and then it begins again', () {
    final times = seen(Pulse.oneByOne, 60);
    final order = <int>[];
    for (final all in times) {
      final strongest = all.indexOf(all.reduce((a, b) => a > b ? a : b));
      if (order.isEmpty || order.last != strongest) order.add(strongest);
      // While one goes up the one before goes down, and the rest are low.
      expect(
        all.where((strength) => strength > 1e-9).length,
        lessThanOrEqualTo(3),
      );
    }
    expect(order.length, greaterThan(40));
    for (final (i, kind) in order.indexed) {
      expect(kind, i % (wildKind + 1));
    }
  });

  test('one by one: so are the cards in the market, along the rows and back, '
      'each while no token is', () {
    final times = seen(Pulse.oneByOne, 60, cards: true);
    final order = <int>[];
    for (final all in times) {
      final cards = all.sublist(marketLights);
      final strongest = cards.reduce(max);
      final light = cards.indexOf(strongest);
      if (order.isEmpty || order.last != light) order.add(light);
      expect(
        cards.where((strength) => strength > 1e-9).length,
        lessThanOrEqualTo(3),
      );
      if (strongest > 0.99) {
        expect(all.take(marketLights).reduce(max), lessThan(0.9));
      }
    }
    expect(order.length, greaterThan(38));
    for (final (i, light) in order.skip(1).indexed) {
      expect(light, (order.first + i + 1) % (tierCount * marketSize));
    }
  });

  test('in turns: every other one is as far up as those between are down', () {
    for (final all in seen(Pulse.inTurns, 20)) {
      expect(all[2], closeTo(all[0], 1e-9));
      expect(all[4], closeTo(all[0], 1e-9));
      for (final other in [1, 3, 5]) {
        expect(all[0] + all[other], closeTo(1, 1e-9));
      }
    }
    // In the market that goes for those beside and those above each other.
    for (final all in seen(Pulse.inTurns, 20, cards: true)) {
      double at(int tier, int slot) => all[InMarket(tier, slot).light];
      for (var tier = 1; tier <= tierCount; tier++) {
        for (var slot = 0; slot < marketSize; slot++) {
          if (slot > 0) {
            expect(at(tier, slot) + at(tier, slot - 1), closeTo(1, 1e-9));
          }
          if (tier > 1) {
            expect(at(tier, slot) + at(tier - 1, slot), closeTo(1, 1e-9));
          }
        }
      }
    }
  });

  test('together: all of them are the same', () {
    for (final all in seen(Pulse.together, 20, cards: true)) {
      for (final strength in all) {
        expect(strength, closeTo(all.first, 1e-9));
      }
    }
  });

  test('drifting: no two of them go together', () {
    final times = seen(Pulse.drifting, 60);
    for (var a = 0; a <= wildKind; a++) {
      for (var b = a + 1; b <= wildKind; b++) {
        final apart = times.map((all) => (all[a] - all[b]).abs());
        expect(
          apart.reduce((a, b) => a > b ? a : b),
          greaterThan(0.75),
          reason: '$a and $b',
        );
      }
    }
  });

  test('flickering: each goes up and down in a wave in the lowest quarter, and '
      'all the way up by itself for a second once in a while', () {
    const seconds = 600;
    final times = seen(Pulse.flickering, seconds, cards: true);
    final begins = <double>{};
    for (var light = 0; light < looseLights; light++) {
      final strengths = [for (final all in times) all[light]];
      // From when to when it is all the way up, or as good as that.
      final ups = glowsOf(0, [
        for (final strength in strengths) [max(0, strength - 0.99)],
      ]);
      expect(
        ups.length,
        inInclusiveRange(seconds ~/ 15 - 2, seconds ~/ 15 + 1),
      );
      for (final (from, to) in ups) {
        expect(to - from, closeTo(0.55, 0.07), reason: '$light at $from');
      }
      begins.addAll(ups.map((up) => up.$1));
      // All of it takes a second. Where it begins and where it ends cannot be
      // seen while it is still among the waves.
      final out = glowsOf(0, [
        for (final strength in strengths) [max(0, strength - 0.25)],
      ]);
      expect(out.length, inInclusiveRange(ups.length - 1, ups.length + 1));
      for (final (from, to) in out) {
        expect(
          to - from,
          inInclusiveRange(0.8, 1.05),
          reason: '$light at $from',
        );
      }

      // In between it goes on turning round, and only where it has gone as far
      // as it may.
      const near = often ~/ 2;
      var turns = 0;
      for (var i = near; i + near < strengths.length; i++) {
        if (strengths.sublist(i - near, i + near).reduce(max) > 0.25) continue;
        final [before, now, after] = strengths.sublist(i - 1, i + 2);
        if (now >= before && now > after) {
          expect(now, greaterThan(0.24), reason: '$light at ${i / often}');
          turns++;
        } else if (now <= before && now < after) {
          expect(now, lessThan(0.01), reason: '$light at ${i / often}');
        }
      }
      expect(turns / seconds, inInclusiveRange(1.2, 1.7), reason: '$light');
      // No other does the same.
      for (var other = 0; other < light; other++) {
        final apart = [
          for (final all in times)
            if (max(all[light], all[other]) <= 0.25)
              (all[light] - all[other]).abs(),
        ];
        expect(apart.reduce((a, b) => a + b) / apart.length, greaterThan(0.08));
      }
    }
    expect(begins.length, greaterThan(looseLights * seconds ~/ 15 * 0.8));
  });

  test('flickering: they are as quick as is asked for, each a little quicker '
      'or slower than that', () {
    for (final flicker in [slowestFlicker, flickerAtFirst, quickestFlicker]) {
      final times = drawnBy(
        Lights(
          Pulse.flickering,
          reach: (least: 0, most: 100),
          flicker: flicker,
          cards: true,
        ),
        120,
      );
      final paces = <double>[];
      for (var light = 0; light < looseLights; light++) {
        // Once in every wave it comes up through the middle of it.
        final ups = [
          for (var i = 1; i < times.length; i++)
            if (times[i - 1][light] < 0.125 && times[i][light] >= 0.125) i,
        ];
        var waves = 0;
        var ticks = 0;
        for (var i = 1; i < ups.length; i++) {
          // But for those about the time that it goes all the way up.
          if (goesUpAbout(times, light, ups[i - 1], ups[i])) continue;
          waves++;
          ticks += ups[i] - ups[i - 1];
          // Nor is a single one much shorter or longer. Where it begins and
          // where it ends can each be told to a tick.
          final tick = 0.033 * flicker / 10;
          expect(
            (ups[i] - ups[i - 1]) * tick,
            inInclusiveRange(1 / 1.21 - 2 * tick, 1 / 0.79 + 2 * tick),
            reason: '$light at ${ups[i] * 0.033} s, $flicker',
          );
        }
        paces.add(waves / (ticks * 0.033) / (flicker / 10));
      }
      expect(paces, everyElement(inInclusiveRange(0.9, 1.1)));
      expect(
        paces.reduce((a, b) => a + b) / paces.length,
        closeTo(1, 0.03),
        reason: '$flicker',
      );
    }
  });

  test('flickering: they go on from where they are when it is changed how '
      'quick they are', () {
    final lights = Lights(
      Pulse.flickering,
      reach: (least: 0, most: 100),
      cards: true,
    );
    final times = drawnBy(
      lights,
      60,
      before: (seconds) =>
          lights.flicker = slowestFlicker + (seconds * 5).floor() % 6,
    );
    for (var i = 1; i < times.length; i++) {
      for (var light = 0; light < looseLights; light++) {
        if (goesUpAbout(times, light, i - 1, i)) continue;
        expect(
          (times[i][light] - times[i - 1][light]).abs(),
          lessThan(0.07),
          reason: '$light at ${i * 0.033} s',
        );
      }
    }
  });

  // A test fails if anything is still ticking at its end. None of the lights
  // here are disposed of before that, so they have to have stopped by
  // themselves.

  testWidgets('the lights say when they are to be drawn again, which is far '
      'less often than a screen is, and stand still while nobody listens', (
    tester,
  ) async {
    final lights = Lights(Pulse.together, reach: (least: 80, most: 100));
    addTearDown(lights.dispose);
    final drawn = <double>[];
    void draw() => drawn.add(lights.strengthOf(0));
    Future<void> wait(int seconds) async {
      for (var i = 0; i < seconds * 60; i++) {
        await tester.pump(const Duration(microseconds: 1000000 ~/ 60));
      }
    }

    final first = lights.strengthOf(0);
    await wait(3);
    expect(lights.strengthOf(0), first);

    lights.addListener(draw);
    await wait(10);
    expect(drawn.length, inInclusiveRange(10 * 5, 10 * 12));
    expect(drawn.reduce((a, b) => a < b ? a : b), closeTo(0.8, 0.01));
    expect(drawn.reduce((a, b) => a > b ? a : b), closeTo(1, 0.01));
    for (var i = 1; i < drawn.length; i++) {
      // Every step can be told from the last by a screen, but not by an eye.
      final step = (drawn[i] - drawn[i - 1]).abs() * 255;
      expect(step.round(), inInclusiveRange(3, 5));
    }

    // Nor is anything drawn while nobody can see it.
    lights.resting = true;
    drawn.clear();
    await wait(3);
    expect(drawn, isEmpty);
    lights.resting = false;
    await wait(3);
    expect(drawn, isNotEmpty);

    // They can be set to go further, and go on from where they are.
    lights.reach = (least: 10, most: 60);
    drawn.clear();
    await wait(10);
    expect(drawn.length, inInclusiveRange(10 * 5, 10 * 25));
    expect(drawn.reduce((a, b) => a < b ? a : b), closeTo(0.1, 0.02));
    expect(drawn.reduce((a, b) => a > b ? a : b), closeTo(0.6, 0.02));

    lights.removeListener(draw);
    drawn.clear();
    await wait(3);
    expect(drawn, isEmpty);
  });

  testWidgets('with those on the cards they are drawn 15 times a second at the '
      'most, unless they flicker', (tester) async {
    for (final (pulse, reach, flicker) in [
      for (final pulse in Pulse.values)
        for (final reach in [reachAtFirst, (least: 0, most: 100)])
          (pulse, reach, flickerAtFirst),
      (Pulse.flickering, reachAtFirst, quickestFlicker),
    ]) {
      final lights = Lights(pulse, reach: reach, flicker: flicker, cards: true);
      addTearDown(lights.dispose);
      var drawn = 0;
      void draw() {
        drawn++;
        for (var light = 0; light < looseLights; light++) {
          lights.strengthOf(light);
        }
      }

      lights.addListener(draw);
      draw();
      for (var i = 0; i < 20 * 60; i++) {
        await tester.pump(const Duration(microseconds: 1000000 ~/ 60));
      }
      final (least, most) = pulse == Pulse.flickering ? (28, 31) : (0, 15.2);
      expect(drawn / 20, inInclusiveRange(least, most), reason: pulse.name);
      lights.removeListener(draw);
      await tester.pump(const Duration(seconds: 1));
    }
  });

  test('where the screen takes long to draw they take fewer steps, and leave '
      'most of the time to everything else', () {
    /// How often they are drawn in a minute, and for how many milliseconds, on
    /// a device that takes so many for it.
    (int, int) minuteOn(int slow) {
      late HandTimer timer;
      var drawn = 0;
      var tick = 0;
      runZoned(
        () {
          final lights = Lights(Pulse.oneByOne, reach: (least: 80, most: 100));
          void draw() {
            drawn++;
            for (var kind = 0; kind <= wildKind; kind++) {
              lights.strengthOf(kind);
            }
          }

          lights.addListener(draw);
          draw();
          while (tick * 33 < 60000) {
            // Nothing else is done while the screen is drawn. The timer goes
            // off after that, and says how often it would have by then.
            final before = drawn;
            timer.goOff(++tick);
            if (drawn > before) tick += slow ~/ 33;
          }
          lights.dispose();
        },
        zoneSpecification: ZoneSpecification(
          createPeriodicTimer: (self, parent, zone, period, goesOff) {
            expect(period, const Duration(milliseconds: 33));
            return timer = HandTimer(goesOff);
          },
        ),
      );
      return (drawn, drawn * slow);
    }

    final (often, _) = minuteOn(8);
    expect(often, inInclusiveRange(60 * 9, 60 * 13));
    // A slow phone still has nearly as many.
    final (fewer, _) = minuteOn(40);
    expect(fewer, inInclusiveRange(60 * 6, 60 * 9));
    for (final slow in [100, 200, 400, 1000]) {
      final (drawn, busy) = minuteOn(slow);
      expect(drawn, greaterThan(15), reason: '$slow ms');
      expect(busy, lessThan(60000 * 0.36), reason: '$slow ms');
    }
  });

  testWidgets('steady lights never are', (tester) async {
    final lights = Lights(Pulse.steady);
    addTearDown(lights.dispose);
    var drawn = 0;
    lights.addListener(() => drawn++);
    await tester.pump(const Duration(seconds: 30));
    expect(drawn, 0);
    expect(lights.strengthOf(3), reachAtFirst.most / 100);
    // They are as strong as they are ever to be.
    lights.reach = (least: 20, most: 40);
    expect(drawn, 1);
    expect(lights.strengthOf(3), closeTo(0.4, 0.01));
  });

  testWidgets('where they glow rarely, a token that is away from its pile does '
      'not glow with it', (tester) async {
    final lights = Lights(Pulse.rarely, reach: (least: 20, most: 100));
    addTearDown(lights.dispose);
    final inPiles = <double>{};
    final away = <double>{};
    void draw() {
      for (var kind = 0; kind <= wildKind; kind++) {
        inPiles.add(lights.strengthOf(kind));
        away.add(lights.strengthOf(kind, loose: true));
      }
    }

    lights.addListener(draw);
    draw();
    for (var i = 0; i < 60 * often; i++) {
      await tester.pump(const Duration(milliseconds: 1000 ~/ often));
    }
    expect(inPiles.reduce((a, b) => a > b ? a : b), closeTo(1, 0.02));
    expect(away, {0.2});
    lights.removeListener(draw);
    await tester.pump(const Duration(seconds: 1));

    final others = Lights(Pulse.oneByOne);
    addTearDown(others.dispose);
    for (var kind = 0; kind <= wildKind; kind++) {
      expect(others.strengthOf(kind, loose: true), others.strengthOf(kind));
    }
  });

  testWidgets(
    'the cards in the market have their turns as well where they glow '
    'rarely, as soon as they are to',
    (tester) async {
      final lights = Lights(Pulse.rarely, reach: (least: 50, most: 100));
      addTearDown(lights.dispose);
      final glowed = <int>{};
      final others = <double>{};
      void draw() {
        final now = [
          for (var light = 0; light < looseLights; light++)
            if (lights.strengthOf(light) > 0.9) light,
        ];
        if (now.length > 1) fail('$now glow at once');
        glowed.addAll(now);
        others.add(lights.strengthOf(looseLights));
      }

      lights.addListener(draw);
      draw();
      Future<void> wait(int seconds) async {
        for (var i = 0; i < seconds * often; i++) {
          await tester.pump(const Duration(milliseconds: 1000 ~/ often));
        }
      }

      await wait(120);
      expect(glowed, isNotEmpty);
      expect(glowed.where((light) => light >= marketLights), isEmpty);
      lights.cards = true;
      await wait(300);
      expect(glowed, hasLength(looseLights));
      // No other card ever does.
      expect(others.single, closeTo(0.5, 0.01));
    },
  );

  testWidgets('it only goes by the lights that are on show when they are to be '
      'drawn again', (tester) async {
    final lights = Lights(
      Pulse.nowAndThen,
      reach: (least: 50, most: 100),
      cards: true,
    );
    addTearDown(lights.dispose);
    final drawn = <double>[];
    void draw() => drawn.add(lights.strengthOf(looseLights + 1));

    lights.addListener(draw);
    draw();
    for (var i = 0; i < 60 * often; i++) {
      await tester.pump(const Duration(milliseconds: 1000 ~/ often));
    }
    // One light glows four times or so in a minute, and all the way.
    expect(drawn.reduce(max), closeTo(1, 0.03));
    expect(drawn.length, inInclusiveRange(3 * 20, 5 * 50));
    for (var i = 1; i < drawn.length; i++) {
      final step = (drawn[i] - drawn[i - 1]).abs() * 255;
      expect(step.round(), inInclusiveRange(4, 12));
    }
    lights.removeListener(draw);
    await tester.pump(const Duration(seconds: 1));
  });
}
