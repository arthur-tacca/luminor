import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';

import 'data_test.dart' show shippedData;

void main() {
  final rules = Rules(shippedData());

  /// A game a few dozen random moves in, so that every part of the state is
  /// in use.
  GameState midGame(int seed) {
    final random = Random(seed);
    var state = rules.newGame(names: ['Ann', 'Bob', 'Cat'], random: random);
    for (var i = 0; i < 40 && !state.isOver; i++) {
      final moves = rules.legalMoves(state);
      state = rules.apply(state, moves[random.nextInt(moves.length)]);
    }
    return state;
  }

  test('a saved game comes back exactly as it was', () {
    for (var seed = 0; seed < 20; seed++) {
      final state = midGame(seed);
      final restored = restoreGame(rules, saveGame(rules, state));
      expect(restored, isNotNull);
      expect(jsonEncode(restored!.toJson()), jsonEncode(state.toJson()));
    }
  });

  test('nothing saved gives nothing back', () {
    expect(restoreGame(rules, null), isNull);
  });

  test('a damaged save is dropped', () {
    final text = saveGame(rules, midGame(1));
    expect(restoreGame(rules, 'not a save'), isNull);
    expect(restoreGame(rules, text.substring(0, text.length ~/ 2)), isNull);
    expect(restoreGame(rules, '{"version":1}'), isNull);
    expect(restoreGame(rules, '[]'), isNull);
  });

  test('a save from another version or other card data is dropped', () {
    final save =
        jsonDecode(saveGame(rules, midGame(2))) as Map<String, dynamic>;
    expect(restoreGame(rules, jsonEncode({...save, 'version': 0})), isNull);
    expect(restoreGame(rules, jsonEncode({...save, 'data': 'other'})), isNull);
    expect(restoreGame(rules, jsonEncode(save)), isNotNull);
  });

  test('a save that does not hold together is dropped', () {
    final save =
        jsonDecode(saveGame(rules, midGame(3))) as Map<String, dynamic>;
    Map<String, dynamic> changed(void Function(Map<String, dynamic>) change) {
      final copy = jsonDecode(jsonEncode(save)) as Map<String, dynamic>;
      change(copy['state'] as Map<String, dynamic>);
      return copy;
    }

    final broken = [
      // A token appears from nowhere.
      changed((s) => (s['supply'] as Map)['wild'] = 9),
      // A card is in two places.
      changed((s) => ((s['decks'] as List)[0] as List).add(1)),
      // A card has vanished.
      changed((s) => ((s['decks'] as List)[2] as List).removeLast()),
      // The turn belongs to nobody.
      changed((s) => s['current'] = 7),
      // A player has been lost.
      changed((s) => (s['players'] as List).removeLast()),
    ];
    for (final save in broken) {
      expect(restoreGame(rules, jsonEncode(save)), isNull);
    }
  });
}
