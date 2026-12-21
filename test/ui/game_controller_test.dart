import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/game_controller.dart';

import '../game/data_test.dart' show shippedData;

final rules = Rules(shippedData());

GameState newGame([int seed = 9]) => rules.newGame(
  names: ['Ann', 'Bob', 'Cat'],
  random: Random(seed),
  firstPlayer: 0,
);

String written(GameState? state) => jsonEncode(state?.toJson());

/// Plays one whole turn at random: an action, and whatever the rules then
/// ask for.
void playTurn(GameController game, Random random) {
  do {
    final moves = rules.legalMoves(game.state);
    game.play(moves[random.nextInt(moves.length)]);
  } while (game.state.phase != Phase.action && !game.state.isOver);
}

void main() {
  test('a new game has no turn to take back', () {
    final game = GameController(rules, newGame());
    expect(game.canUndo, isFalse);
    final start = written(game.state);
    game.undo();
    expect(written(game.state), start);
  });

  test('the last turn can be taken back: the game is as it was before it, '
      'with the same player to move', () {
    final game = GameController(rules, newGame());
    final start = game.state;
    game.play(TakeTokens(Counts([1, 1, 1, 0, 0])));
    expect(game.state.current, 1);
    expect(game.canUndo, isTrue);

    game.undo();
    expect(identical(game.state, start), isTrue);
    expect(game.state.current, 0);
  });

  test('only the last turn can be taken back, and then nothing more until a '
      'move is made again', () {
    final game = GameController(rules, newGame());
    game.play(TakeTokens(Counts([1, 1, 1, 0, 0])));
    final second = game.state;
    game.play(TakeTokens(Counts([0, 0, 1, 1, 1])));

    game.undo();
    expect(identical(game.state, second), isTrue);
    expect(game.canUndo, isFalse);
    game.undo();
    expect(identical(game.state, second), isTrue);

    game.play(const ReserveFromDeck(1));
    expect(game.canUndo, isTrue);
    game.undo();
    expect(identical(game.state, second), isTrue);
  });

  test('a turn is taken back whole: with the tokens handed back and the '
      'patron chosen in it', () {
    final random = Random(1);
    var handBacks = 0;
    var patronChoices = 0;
    for (var seed = 0; seed < 30; seed++) {
      final game = GameController(rules, newGame(seed));
      while (!game.state.isOver) {
        final start = game.state;
        final moves = <Move>[];
        do {
          final legal = rules.legalMoves(game.state);
          final move = legal[random.nextInt(legal.length)];
          moves.add(move);
          game.play(move);
        } while (game.state.phase != Phase.action && !game.state.isOver);
        if (moves.length > 1) {
          if (moves.any((move) => move is ReturnTokens)) handBacks++;
          if (moves.any((move) => move is ChoosePatron)) patronChoices++;
          final after = game.state;
          game.undo();
          expect(identical(game.state, start), isTrue);
          // And played again the same way, to go on with the game.
          for (final move in moves) {
            game.play(move);
          }
          expect(written(game.state), written(after));
        }
      }
    }
    expect(handBacks, greaterThan(0));
    expect(patronChoices, greaterThan(0));
  });

  test('taking a turn back clears what was staged and puts reserved cards '
      'face down', () {
    final game = GameController(rules, newGame());
    game.play(const ReserveFromDeck(1));
    game.play(TakeTokens(Counts([1, 1, 1, 0, 0])));
    game.tapPile(Resource.red);
    game.reveal(true);

    game.undo();
    expect(game.isStageEmpty, isTrue);
    expect(game.revealing, isFalse);
    game.stage(const StagedFromMarket(2, 1));
    game.undo();
    expect(game.isStageEmpty, isFalse);
  });

  test('whoever keeps the game is told of every move and of every turn '
      'taken back, with how it stood before the last turn', () {
    final told = <(String, String)>[];
    final game = GameController(
      rules,
      newGame(),
      onChange: (state, before) => told.add((written(state), written(before))),
    );
    final start = game.state;
    game.play(TakeTokens(Counts([1, 1, 1, 0, 0])));
    final second = game.state;
    game.undo();
    expect(told, [
      (written(second), written(start)),
      (written(start), written(null)),
    ]);
  });

  test('a game come back to brings its turn to take back with it', () {
    final random = Random(2);
    final first = GameController(rules, newGame());
    playTurn(first, random);
    final before = first.state;
    playTurn(first, random);

    final game = GameController(rules, first.state, before: before);
    expect(game.canUndo, isTrue);
    game.undo();
    expect(identical(game.state, before), isTrue);
  });
}
