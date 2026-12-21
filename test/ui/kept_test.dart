import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/platform/storage.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/kept.dart';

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
    expect(last.game, isNull);
    expect(last.staging, StagingStyle.beside);
  });

  test('what one visit keeps, the next reads back', () async {
    final storage = MemoryStorage();
    final kept = Kept(storage, rules);
    await kept.keepNames(['Ann', 'Bob']);
    await kept.keepAvatars([4, 0]);
    await kept.keepGame(left());
    await kept.keepStaging(StagingStyle.tray);

    final last = await Kept(storage, rules).read();
    expect(last.names, ['Ann', 'Bob']);
    expect(last.avatars, [4, 0]);
    expect(jsonEncode(last.game!.state.toJson()), jsonEncode(left().toJson()));
    expect(last.staging, StagingStyle.tray);
  });

  test('each is kept under a name of its own, which begins with the name of '
      'the game', () async {
    // What players have on their devices is under these names and in these
    // forms. A change to either loses it for them.
    final storage = MemoryStorage();
    final kept = Kept(storage, rules);
    await kept.keepNames(['Ann', 'Bob']);
    await kept.keepAvatars([4, 0]);
    await kept.keepGame(left());
    await kept.keepStaging(StagingStyle.over);
    expect(storage.entries, {
      'luminor.names': '["Ann","Bob"]',
      'luminor.avatars': '[4,0]',
      'luminor.game': saveGame(rules, left()),
      'luminor.staging': 'over',
    });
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
      'luminor.staging': 'elsewhere',
    });
    final last = await Kept(storage, rules).read();
    expect(last.names, ['Ann', 'Bob']);
    expect(last.avatars, isEmpty);
    expect(last.game, isNull);
    expect(last.staging, StagingStyle.beside);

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
      'staging': 'tray',
    };
    final storage = MemoryStorage({...theirs});
    final kept = Kept(storage, rules);
    final last = await kept.read();
    expect(last.names, isEmpty);
    expect(last.avatars, isEmpty);
    expect(last.game, isNull);
    expect(last.staging, StagingStyle.beside);

    await kept.keepNames(['Cy', 'Dee']);
    await kept.keepAvatars([1, 2]);
    await kept.keepGame(left());
    await kept.keepStaging(StagingStyle.over);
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
}
