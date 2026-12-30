import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/platform/storage.dart';
import 'package:luminor/ui/kept.dart';
import 'package:luminor/ui/pulse.dart';

import '../game/data_test.dart' show shippedData;

void main() {
  final rules = Rules(shippedData());

  /// A game one move in.
  GameState left() => rules.apply(
    rules.newGame(names: ['Ann', 'Bob'], random: Random(3), firstPlayer: 0),
    TakeTokens(Counts([1, 0, 1, 1, 0])),
  );

  test('with nothing kept, a visit starts from nothing', () async {
    final last = await Kept(MemoryStorage(), rules).read();
    expect(last.names, isEmpty);
    expect(last.avatars, isEmpty);
    expect(last.otherNames, isEmpty);
    expect(last.otherAvatars, isEmpty);
    expect(last.game, isNull);
    expect(last.look, isNull);
    expect(last.pulse, isNull);
    expect(last.reach, isNull);
    expect(last.flicker, isNull);
    expect(last.cardLights, isFalse);
  });

  test('what one visit keeps, the next reads back', () async {
    final storage = MemoryStorage();
    final kept = Kept(storage, rules);
    await kept.keepNames(['Ann', 'Bob']);
    await kept.keepAvatars([4, 0]);
    await kept.keepOthers(['', 'Di'], [7, 2]);
    await kept.keepGame(left());
    await kept.keepLook('prototype');
    await kept.keepPulse('rarely');
    await kept.keepReach((least: 35, most: 90));
    await kept.keepFlicker(23);
    await kept.keepCardLights(true);

    final last = await Kept(storage, rules).read();
    expect(last.names, ['Ann', 'Bob']);
    expect(last.avatars, [4, 0]);
    expect(last.otherNames, ['', 'Di']);
    expect(last.otherAvatars, [7, 2]);
    expect(last.look, 'prototype');
    expect(last.pulse, 'rarely');
    expect(last.reach, (least: 35, most: 90));
    expect(last.flicker, 23);
    expect(last.cardLights, isTrue);
    expect(jsonEncode(last.game!.state.toJson()), jsonEncode(left().toJson()));
  });

  test('each is kept under a name of its own, which begins with the name of '
      'the game', () async {
    // What players have on their devices is under these names and in these
    // forms. A change to either loses it for them.
    final storage = MemoryStorage();
    final kept = Kept(storage, rules);
    await kept.keepNames(['Ann', 'Bob']);
    await kept.keepAvatars([4, 0]);
    await kept.keepOthers(['', 'Di'], [7, 2]);
    await kept.keepGame(left());
    await kept.keepLook('prototype');
    await kept.keepPulse('rarely');
    await kept.keepReach((least: 35, most: 90));
    await kept.keepFlicker(23);
    await kept.keepCardLights(true);
    expect(storage.entries, {
      'luminor.names': '["Ann","Bob"]',
      'luminor.avatars': '[4,0]',
      'luminor.otherNames': '["","Di"]',
      'luminor.otherAvatars': '[7,2]',
      'luminor.game': saveGame(rules, left()),
      'luminor.look': 'prototype',
      'luminor.pulse': 'rarely',
      'luminor.reach': '[35,90]',
      'luminor.flicker': '23',
      'luminor.cardLights': 'true',
    });
  });

  test('how far the lights go is forgotten where it makes no sense', () async {
    for (final written in [
      '[90,35]',
      '[-1,50]',
      '[0,101]',
      '[50]',
      'x',
      '[]',
    ]) {
      final storage = MemoryStorage({'luminor.reach': written});
      expect((await Kept(storage, rules).read()).reach, isNull);
    }
  });

  test('so is how quickly they flicker', () async {
    for (final written in ['4', '51', '1.7', '-17', 'x', '']) {
      final storage = MemoryStorage({'luminor.flicker': written});
      expect((await Kept(storage, rules).read()).flicker, isNull);
    }
  });

  test('the ways that the lights can go have the names that they are kept '
      'under', () {
    // As above: one with another name would be forgotten.
    expect(
      [for (final pulse in Pulse.values) pulse.name],
      [
        'steady',
        'rarely',
        'nowAndThen',
        'oneByOne',
        'inTurns',
        'together',
        'drifting',
        'flickering',
      ],
    );
  });

  test('the game is kept with how it stood before its last turn, under the '
      'same name', () async {
    final storage = MemoryStorage();
    final kept = Kept(storage, rules);
    final before = rules.newGame(
      names: ['Ann', 'Bob'],
      random: Random(3),
      firstPlayer: 0,
    );
    await kept.keepGame(left(), before: before);
    expect(storage.entries, {
      'luminor.game': saveGame(rules, left(), before: before),
    });
    final game = (await kept.read()).game!;
    expect(jsonEncode(game.state.toJson()), jsonEncode(left().toJson()));
    expect(jsonEncode(game.before!.toJson()), jsonEncode(before.toJson()));

    await kept.keepGame(before);
    expect((await kept.read()).game!.before, isNull);
  });

  test('a game that is forgotten is no longer kept', () async {
    final storage = MemoryStorage();
    final kept = Kept(storage, rules);
    await kept.keepNames(['Ann', 'Bob']);
    await kept.keepGame(left());
    await kept.forgetGame();
    expect(storage.entries.keys, ['luminor.names']);

    final last = await kept.read();
    expect(last.game, isNull);
    expect(last.names, ['Ann', 'Bob']);
  });

  test('what cannot be read is forgotten, and the rest is read', () async {
    final storage = MemoryStorage({
      'luminor.names': '["Ann","Bob"]',
      'luminor.avatars': 'not a list',
      'luminor.game': 'not a game',
    });
    final last = await Kept(storage, rules).read();
    expect(last.names, ['Ann', 'Bob']);
    expect(last.avatars, isEmpty);
    expect(last.game, isNull);

    storage.entries['luminor.names'] = '{"not": "a list"}';
    expect((await Kept(storage, rules).read()).names, isEmpty);
  });

  test('what lies under a name that does not begin with the name of the game '
      'is not ours: it is not read, and it is left as it is', () async {
    // Another page of the same site may keep things of its own. And what
    // this game kept before its names began as they do is there too.
    final theirs = {
      'names': '["Ann","Bob"]',
      'avatars': '[4,0]',
      'game': saveGame(rules, left()),
      'look': 'prototype',
      'pulse': 'rarely',
    };
    final storage = MemoryStorage({...theirs});
    final kept = Kept(storage, rules);
    final last = await kept.read();
    expect(last.names, isEmpty);
    expect(last.avatars, isEmpty);
    expect(last.game, isNull);
    expect(last.look, isNull);
    expect(last.pulse, isNull);

    await kept.keepNames(['Cy', 'Dee']);
    await kept.keepAvatars([1, 2]);
    await kept.keepGame(left());
    await kept.keepLook('starlight');
    await kept.keepPulse('steady');
    await kept.forgetGame();
    for (final MapEntry(:key, :value) in theirs.entries) {
      expect(storage.entries[key], value);
    }
  });

  test('names that are not words are forgotten, and the avatars are read '
      'all the same', () async {
    final storage = MemoryStorage({
      'luminor.names': '[1, 2]',
      'luminor.avatars': '[4, 0]',
    });
    final last = await Kept(storage, rules).read();
    expect(last.names, isEmpty);
    expect(last.avatars, [4, 0]);
  });

  test('avatars that are not numbers are forgotten, and the names are read '
      'all the same', () async {
    final storage = MemoryStorage({
      'luminor.names': '["Ann","Bob"]',
      'luminor.avatars': '["a", "b"]',
    });
    final last = await Kept(storage, rules).read();
    expect(last.names, ['Ann', 'Bob']);
    expect(last.avatars, isEmpty);
  });

  test('what those had who sat the last game out is read by itself as well: '
      'what cannot be read of it is forgotten, and the rest is read', () async {
    final storage = MemoryStorage({
      'luminor.names': '["Ann","Bob"]',
      'luminor.avatars': '[4,0]',
      'luminor.otherNames': '[3, 4]',
      'luminor.otherAvatars': '[7, 2]',
    });
    var last = await Kept(storage, rules).read();
    expect(last.names, ['Ann', 'Bob']);
    expect(last.avatars, [4, 0]);
    expect(last.otherNames, isEmpty);
    expect(last.otherAvatars, [7, 2]);

    storage.entries['luminor.otherNames'] = '["Cy","Di"]';
    storage.entries['luminor.otherAvatars'] = 'not a list';
    last = await Kept(storage, rules).read();
    expect(last.otherNames, ['Cy', 'Di']);
    expect(last.otherAvatars, isEmpty);
    expect(last.names, ['Ann', 'Bob']);

    // A visit from before any of that was kept left none of it.
    storage.entries
      ..remove('luminor.otherNames')
      ..remove('luminor.otherAvatars');
    last = await Kept(storage, rules).read();
    expect(last.otherNames, isEmpty);
    expect(last.otherAvatars, isEmpty);
    expect(last.names, ['Ann', 'Bob']);
    expect(last.avatars, [4, 0]);
  });
}
