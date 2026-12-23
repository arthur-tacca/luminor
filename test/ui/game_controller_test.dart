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
/// ask for. Returns the moves it was made up of.
List<Move> playTurn(GameController game, Random random) {
  final made = <Move>[];
  do {
    final moves = rules.legalMoves(game.handingBack ?? game.state);
    made.add(moves[random.nextInt(moves.length)]);
    game.play(made.last);
  } while (game.handingBack != null || game.state.phase == Phase.choosePatron);
  return made;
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
        final moves = playTurn(game, random);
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

  test('a token is picked only while another can be, and never put back by '
      'its pile', () {
    final game = GameController(rules, newGame());
    List<String?> staged() => [for (final r in game.stagedTokens) r?.name];
    expect(staged(), [null, null, null]);

    // Two of one, from a pile of five, and then no more of anything.
    game.pick(Resource.white);
    game.pick(Resource.white);
    expect(staged(), ['white', 'white', null]);
    for (final r in Resource.values) {
      expect(game.canPick(r), isFalse);
      game.pick(r);
    }
    expect(staged(), ['white', 'white', null]);

    // One of each of three. None of them can be a second, nor another a
    // fourth.
    game.clearStage();
    game.pick(Resource.red);
    game.pick(Resource.white);
    game.pick(Resource.red);
    game.pick(Resource.white);
    expect(staged(), ['red', 'white', null]);
    game.pick(Resource.green);
    game.pick(Resource.black);
    game.pick(Resource.green);
    expect(staged(), ['red', 'white', 'green']);

    // One put back leaves a gap for the next.
    game.putBack(1);
    expect(staged(), ['red', null, 'green']);
    game.pick(Resource.black);
    expect(staged(), ['red', 'black', 'green']);
    expect(game.picked, Counts([0, 0, 1, 1, 1]));
  });

  test('a second token is not picked from a low pile, nor any from an '
      'empty one, which leaves a staged card where it is', () {
    final start = newGame();
    final game = GameController(
      rules,
      start.copyWith(
        supply: Tokens(Counts([3, 0, 4, 4, 4]), start.supply.wild),
      ),
    );
    game.pick(Resource.white);
    game.pick(Resource.white);
    expect(game.picked.total, 1);
    game.stage(const StagedFromMarket(3, 0));
    game.pick(Resource.blue);
    expect(game.stagedCard, isNotNull);
    game.pick(Resource.green);
    expect(game.stagedCard, isNull);
    expect(game.picked, Counts([0, 0, 1, 0, 0]));
  });

  test('whether a card is to be reserved is asked afresh of every card, and '
      'only where it could be bought as well', () {
    final dealt = newGame();
    final cheap = rules.data.card(dealt.market[0][0]!);
    final game = GameController(
      rules,
      dealt.withCurrentPlayer(
        dealt.currentPlayer.copyWith(tokens: Tokens(cheap.cost)),
      ),
    );
    game.stage(const StagedFromMarket(1, 0));
    expect(game.reserving, isFalse);
    game.reserveInstead(true);
    expect(game.reserving, isTrue);
    // Too dear to buy: reserving is all there is, and cannot be left.
    game.stage(const StagedFromMarket(3, 0));
    expect(game.buyMove, isNull);
    expect(game.reserving, isTrue);
    game.reserveInstead(false);
    expect(game.reserving, isTrue);
    game.stage(const StagedFromMarket(1, 0));
    expect(game.reserving, isFalse);
  });

  test('reserved cards are out for as long as their holder looks at them, '
      'and what is staged stays staged', () {
    final game = GameController(rules, newGame());
    // Nobody has any yet.
    game.showReserved(game.state.current);
    expect(game.showingReserved, isFalse);
    game.play(const ReserveFromDeck(1));
    game.play(TakeTokens(Counts([1, 1, 1, 0, 0])));
    game.play(TakeTokens(Counts([1, 1, 1, 0, 0])));

    game.pick(Resource.red);
    game.showReserved(game.state.current);
    expect(game.shownReserved, [0]);
    expect(game.picked.total, 1);
    game.putAway();
    expect(game.shownReserved, isEmpty);
    expect(game.picked.total, 1);

    // Staging the only one puts the token back, and leaves none to look at.
    game.showReserved(game.state.current);
    game.stage(const StagedFromReserve(0));
    expect(game.showingReserved, isFalse);
    expect(game.picked.total, 0);
    game.showReserved(game.state.current);
    expect(game.showingReserved, isFalse);
  });

  test('the scores can be shown at any time, when the game is over too, but '
      'not while there is something to choose', () {
    final game = GameController(rules, newGame());
    game.pick(Resource.white);
    game.showScores();
    expect(game.showingScores, isTrue);
    // What is staged stays as it is meanwhile, and nothing is kept of it.
    expect(game.picked.total, 1);
    expect(game.canUndo, isFalse);
    game.putAway();
    expect(game.showingScores, isFalse);
    expect(game.picked.total, 1);

    // They go away by themselves with a move, and when something is staged.
    game.showScores();
    game.stage(const StagedFromDeck(1));
    expect(game.showingScores, isFalse);
    game.showScores();
    game.play(const ReserveFromDeck(1));
    expect(game.showingScores, isFalse);

    // They and the reserved cards are never out together.
    game.play(const ReserveFromDeck(1));
    game.play(const ReserveFromDeck(1));
    game.showReserved(game.state.current);
    game.showScores();
    expect((game.showingReserved, game.showingScores), (false, true));
    game.showReserved(game.state.current);
    expect((game.showingReserved, game.showingScores), (true, false));

    final over = GameController(
      rules,
      newGame().copyWith(phase: Phase.gameOver),
    );
    over.showScores();
    expect(over.showingScores, isTrue);
    // Nothing can be staged in a game that is over.
    over.pick(Resource.white);
    over.stage(const StagedFromDeck(1));
    over.showReserved(over.state.current);
    expect(over.isStageEmpty, isTrue);
    expect((over.showingReserved, over.showingScores), (false, true));

    for (final phase in [Phase.choosePatron, Phase.returnTokens]) {
      final asking = GameController(rules, newGame().copyWith(phase: phase));
      asking.showScores();
      expect(asking.showingScores, isFalse, reason: '$phase');
    }
  });

  test('nobody can look at the reserved cards of another player, or into a '
      'deck, until the game is over, and then everybody can', () {
    final start = newGame();
    final first = start.decks[0].last;
    final second = start.decks[0][0];
    final third = start.decks[0][1];
    final state = start.copyWith(
      decks: [start.decks[0].sublist(2)..removeLast(), ...start.decks.skip(1)],
      players: [
        start.players[0].copyWith(reserved: [first]),
        start.players[1].copyWith(reserved: [second, third]),
        ...start.players.skip(2),
      ],
    );
    final other = 1 - state.current;

    final playing = GameController(rules, state);
    expect(playing.canShowReserved(state.current), isTrue);
    expect(playing.canShowReserved(other), isFalse);
    playing.showReserved(other);
    for (var tier = 1; tier <= tierCount; tier++) {
      expect(playing.canShowDeck(tier), isFalse);
      playing.showDeck(tier, cards: 5);
    }
    expect(playing.isLooking, isFalse);
    expect(playing.shownCards, isEmpty);

    final over = GameController(
      rules,
      state.copyWith(
        phase: Phase.gameOver,
        decks: [state.decks[0], state.decks[1], const []],
      ),
      before: state,
    );
    over.showReserved(0);
    expect(over.reservedOf, 0);
    expect(over.shownCards, [first]);
    // One thing takes the place of another.
    over.showReserved(1);
    expect(over.reservedOf, 1);
    expect(over.shownCards, [second, third]);
    over.showDeck(2, cards: 5);
    expect((over.reservedOf, over.showingDeck), (null, 2));
    expect(over.shownCards, isEmpty);
    expect(over.offDeck.value, 5);
    over.offDeck.value = 8.5;
    over.showScores();
    expect((over.showingDeck, over.showingScores), (null, true));
    over.showDeck(1, cards: 5);
    expect((over.showingDeck, over.showingScores), (1, false));
    expect(over.offDeck.value, 5);
    // There can be fewer cards in it than there is room for.
    over.showDeck(2, cards: 99);
    expect(over.offDeck.value, state.decks[1].length);
    over.putAway();
    expect(over.isLooking, isFalse);
    // Where there is nothing, nothing can be got out.
    expect(over.canShowDeck(3), isFalse);
    over.showDeck(3, cards: 5);
    expect(over.isLooking, isFalse);
    // Looking changes nothing, and going on with the game ends it.
    expect(over.canUndo, isTrue);
    over.showDeck(1, cards: 5);
    over.undo();
    expect(over.isLooking, isFalse);
    expect(over.canShowReserved(other), isFalse);
    expect(over.canShowDeck(1), isFalse);
  });

  test('a move that means handing tokens back is not made until they are '
      'chosen, and can be given up until then', () {
    final told = <GameState>[];
    final start = newGame();
    final full = Tokens(Counts([2, 2, 2, 2, 1]));
    final game = GameController(
      rules,
      start.withCurrentPlayer(start.currentPlayer.copyWith(tokens: full)),
      before: start,
      onChange: (state, before) => told.add(state),
    );
    final before = game.state;
    for (final r in [Resource.white, Resource.blue, Resource.green]) {
      game.pick(r);
    }
    game.play(game.takeMove!);

    // Nothing has changed yet but that she is asked for two tokens.
    expect(identical(game.state, before), isTrue);
    expect(told, isEmpty);
    expect(game.picked.total, 3);
    final asked = game.handingBack!;
    expect(asked.currentPlayer.tokens.total, 12);
    expect(rules.excessTokens(asked), 2);
    // She can do nothing else meanwhile.
    expect(game.canPick(Resource.red), isFalse);
    game.stage(const StagedFromMarket(1, 0));
    expect(game.stagedCard, isNull);

    // Given up, the move is still staged, and the turn that could be taken
    // back before still can.
    game.cancelHandBack();
    expect(game.handingBack, isNull);
    expect(identical(game.state, before), isTrue);
    expect(game.picked.total, 3);
    expect(told, isEmpty);
    game.undo();
    expect(identical(game.state, start), isTrue);
  });

  test('once the tokens to hand back are chosen the whole turn is made at '
      'once, and is what can be taken back', () {
    final told = <GameState>[];
    final start = newGame();
    final game = GameController(
      rules,
      start.withCurrentPlayer(
        start.currentPlayer.copyWith(tokens: Tokens(Counts([2, 2, 2, 2, 1]))),
      ),
      before: start,
      onChange: (state, before) => told.add(state),
    );
    final before = game.state;
    game.play(TakeTokens(Counts([1, 1, 1, 0, 0])));
    game.play(ReturnTokens(Tokens(Counts([0, 0, 0, 2, 0]))));
    expect(game.handingBack, isNull);
    expect(told, hasLength(1));
    expect(game.state.current, 1);
    expect(game.state.players[0].tokens, Tokens(Counts([3, 3, 3, 0, 1])));
    game.undo();
    expect(identical(game.state, before), isTrue);
  });

  test('taking a turn back clears what was staged and puts reserved cards '
      'away', () {
    final game = GameController(rules, newGame());
    game.play(const ReserveFromDeck(1));
    game.play(const ReserveFromDeck(1));
    game.play(TakeTokens(Counts([1, 1, 1, 0, 0])));
    game.pick(Resource.white);
    game.showReserved(game.state.current);
    expect(game.showingReserved, isTrue);

    game.undo();
    expect(game.isStageEmpty, isTrue);
    expect(game.showingReserved, isFalse);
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
