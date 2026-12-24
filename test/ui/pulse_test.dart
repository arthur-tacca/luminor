import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/pulse.dart';

/// How often in a second the lights are looked at here.
const int often = 30;

/// How far up the lights of all kinds are at each of those times, for so many
/// [seconds], or all the [lights] on the table.
List<List<double>> seen(
  Pulse pulse,
  int seconds, {
  int lights = wildKind + 1,
}) => [
  for (var i = 0; i < seconds * often; i++)
    [
      for (var light = 0; light < lights; light++)
        pulse.heightOf(light, i / often, lights: lights),
    ],
];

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

void main() {
  test('unless it is steady, every light goes all the way down and up', () {
    for (final pulse in Pulse.values) {
      final times = seen(pulse, 200);
      for (var kind = 0; kind <= wildKind; kind++) {
        final strengths = [for (final all in times) all[kind]]..sort();
        final reason = '$kind, ${pulse.title}';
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
      final times = seen(pulse, 600);
      for (var i = 1; i < times.length; i++) {
        for (var kind = 0; kind <= wildKind; kind++) {
          expect(
            (times[i][kind] - times[i - 1][kind]).abs(),
            lessThan(0.06),
            reason: '$kind at ${i / often} s, ${pulse.title}',
          );
        }
      }
    }
  });

  for (final (lights, all) in [
    (wildKind + 1, 'the tokens'),
    (wildKind + 1 + tierCount * marketSize, 'the tokens and the cards'),
  ]) {
    test('rarely: no more than one of $all glows, briefly, and the next begins '
        '10 to 20 seconds after it did', () {
      final times = seen(Pulse.rarely, 3600, lights: lights);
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

  test('in turns: every other one is as far up as those between are down', () {
    for (final all in seen(Pulse.inTurns, 20)) {
      expect(all[2], closeTo(all[0], 1e-9));
      expect(all[4], closeTo(all[0], 1e-9));
      for (final other in [1, 3, 5]) {
        expect(all[0] + all[other], closeTo(1, 1e-9));
      }
    }
  });

  test('together: all of them are the same', () {
    for (final all in seen(Pulse.together, 20)) {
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
          final lights = Lights(Pulse.oneByOne, reach: (least: 80, most: 100))
            ..addListener(() => drawn++);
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
    expect(lights.strengthOf(3), 1);
    // They are as strong as they are ever to be.
    lights.reach = (least: 20, most: 40);
    expect(drawn, 1);
    expect(lights.strengthOf(3), closeTo(0.4, 0.01));
  });

  testWidgets('where they glow rarely, a token that is away from its pile does '
      'not glow with it', (tester) async {
    final lights = Lights(Pulse.rarely);
    addTearDown(lights.dispose);
    final inPiles = <double>{};
    final away = <double>{};
    void draw() {
      for (var kind = 0; kind <= wildKind; kind++) {
        inPiles.add(lights.strengthOf(kind, which: kind));
        away.add(lights.strengthOf(kind));
      }
    }

    lights.addListener(draw);
    for (var i = 0; i < 60 * often; i++) {
      await tester.pump(const Duration(milliseconds: 1000 ~/ often));
    }
    expect(inPiles.reduce((a, b) => a > b ? a : b), closeTo(1, 0.02));
    expect(away, {reachAtFirst.least / 100});
    lights.removeListener(draw);
    await tester.pump(const Duration(seconds: 1));

    final others = Lights(Pulse.oneByOne);
    addTearDown(others.dispose);
    for (var kind = 0; kind <= wildKind; kind++) {
      expect(others.strengthOf(kind, which: kind), others.strengthOf(kind));
    }
  });

  testWidgets(
    'the cards in the market have their turns as well where they glow '
    'rarely, as soon as they are to',
    (tester) async {
      final lights = Lights(Pulse.rarely);
      addTearDown(lights.dispose);
      final slots = [
        for (var tier = 1; tier <= tierCount; tier++)
          for (var slot = 0; slot < marketSize; slot++)
            Lights.inMarket(tier, slot),
      ];
      // They come after the piles, and no two are the same.
      expect(slots, [
        for (var i = 0; i < tierCount * marketSize; i++) wildKind + 1 + i,
      ]);
      final glowed = <int>{};
      void draw() {
        final now = [
          for (var i = 0; i <= (lights.cards ? slots.last : wildKind); i++)
            if (lights.strengthOf(0, which: i) > 0.9) i,
        ];
        if (now.length > 1) fail('$now glow at once');
        glowed.addAll(now);
      }

      lights.addListener(draw);
      Future<void> wait(int seconds) async {
        for (var i = 0; i < seconds * often; i++) {
          await tester.pump(const Duration(milliseconds: 1000 ~/ often));
        }
      }

      await wait(120);
      expect(glowed, isNotEmpty);
      expect(glowed.intersection(slots.toSet()), isEmpty);
      lights.cards = true;
      await wait(300);
      expect(glowed, containsAll(slots));
    },
  );
}
