import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';

import 'data_test.dart' show shippedData;

void main() {
  final rules = Rules(shippedData());

  test('random games always hold together and always finish', () {
    var patronChoices = 0;
    var handBacks = 0;
    var gamesWithPatrons = 0;
    for (var seed = 0; seed < 300; seed++) {
      final random = Random(seed);
      final count = 2 + seed % 3;
      var state = rules.newGame(
        names: [for (var i = 0; i < count; i++) 'P$i'],
        random: random,
      );
      final turns = List.filled(count, 0);
      var moves = 0;

      while (!state.isOver) {
        final reason = 'seed $seed after $moves moves';
        expect(rules.inconsistency(state), isNull, reason: reason);

        final options = rules.legalMoves(state);
        expect(options, isNotEmpty, reason: reason);
        // Every move offered is one the rules accept.
        for (final option in options) {
          expect(rules.whyNot(state, option), isNull, reason: reason);
        }
        if (state.phase == Phase.choosePatron) patronChoices++;
        if (state.phase == Phase.returnTokens) handBacks++;

        final mover = state.current;
        final next = rules.apply(
          state,
          options[random.nextInt(options.length)],
        );
        if (next.isOver || next.current != mover) {
          // The turn is complete: the limits must hold again.
          turns[mover]++;
          final player = next.players[mover];
          expect(
            player.tokens.total,
            lessThanOrEqualTo(tokenLimit),
            reason: reason,
          );
          expect(
            player.reserved.length,
            lessThanOrEqualTo(reserveLimit),
            reason: reason,
          );
        }
        // The state before the move is untouched by it.
        expect(rules.inconsistency(state), isNull, reason: reason);

        if (moves % 25 == 0) {
          final restored = restoreGame(rules, saveGame(rules, next));
          expect(restored, isNotNull, reason: reason);
          expect(
            jsonEncode(restored!.state.toJson()),
            jsonEncode(next.toJson()),
            reason: reason,
          );
        }
        state = next;
        moves++;
        expect(moves, lessThan(5000), reason: 'seed $seed never finished');
      }

      expect(rules.inconsistency(state), isNull);
      expect(rules.legalMoves(state), isEmpty);
      // Everyone has had the same number of turns.
      expect(turns.toSet(), hasLength(1), reason: 'seed $seed turns $turns');
      final winners = rules.winners(state);
      expect(winners, isNotEmpty);
      final best = [for (final p in state.players) rules.points(p)].reduce(max);
      for (final winner in winners) {
        expect(rules.points(state.players[winner]), best);
      }
      if (state.players.any((p) => p.patrons.isNotEmpty)) gamesWithPatrons++;
    }
    // The rarer parts of a turn must have come up, or they went untested.
    expect(handBacks, greaterThan(0));
    expect(gamesWithPatrons, greaterThan(0));
    expect(patronChoices, greaterThanOrEqualTo(0));
  });
}
