import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';

const w = Resource.white;
const b = Resource.blue;
const g = Resource.green;
const r = Resource.red;
const k = Resource.black;

/// A cost or requirement, written as amounts of white, blue, green, red
/// and black.
Counts amounts(int white, int blue, int green, int red, int black) =>
    Counts([white, blue, green, red, black]);

/// A small, hand-made set of cards so that each test can say exactly what is
/// on the table. Tier 1 is ids 1-9, tier 2 ids 21-26 and tier 3 ids 31-36.
final data = GameData(
  cards: [
    GameCard(id: 1, tier: 1, bonus: w, points: 0, cost: amounts(0, 2, 1, 0, 0)),
    GameCard(id: 2, tier: 1, bonus: b, points: 1, cost: amounts(4, 0, 0, 0, 0)),
    GameCard(id: 3, tier: 1, bonus: g, points: 0, cost: amounts(1, 1, 0, 1, 0)),
    GameCard(id: 4, tier: 1, bonus: r, points: 0, cost: amounts(0, 0, 3, 0, 0)),
    GameCard(id: 5, tier: 1, bonus: k, points: 0, cost: amounts(2, 0, 0, 2, 0)),
    GameCard(id: 6, tier: 1, bonus: w, points: 0, cost: amounts(0, 0, 0, 1, 1)),
    GameCard(id: 7, tier: 1, bonus: w, points: 0, cost: amounts(0, 0, 0, 0, 2)),
    GameCard(id: 8, tier: 1, bonus: b, points: 0, cost: amounts(0, 0, 1, 1, 1)),
    GameCard(id: 9, tier: 1, bonus: b, points: 0, cost: amounts(1, 0, 0, 0, 1)),
    GameCard(
      id: 21,
      tier: 2,
      bonus: w,
      points: 2,
      cost: amounts(0, 5, 0, 0, 0),
    ),
    GameCard(
      id: 22,
      tier: 2,
      bonus: b,
      points: 1,
      cost: amounts(2, 0, 2, 2, 0),
    ),
    GameCard(
      id: 23,
      tier: 2,
      bonus: g,
      points: 3,
      cost: amounts(0, 0, 0, 0, 6),
    ),
    GameCard(
      id: 24,
      tier: 2,
      bonus: r,
      points: 2,
      cost: amounts(3, 0, 0, 0, 4),
    ),
    GameCard(
      id: 25,
      tier: 2,
      bonus: k,
      points: 1,
      cost: amounts(0, 3, 2, 0, 1),
    ),
    GameCard(
      id: 26,
      tier: 2,
      bonus: w,
      points: 2,
      cost: amounts(0, 0, 4, 2, 0),
    ),
    GameCard(
      id: 31,
      tier: 3,
      bonus: w,
      points: 5,
      cost: amounts(0, 6, 0, 5, 0),
    ),
    GameCard(
      id: 32,
      tier: 3,
      bonus: b,
      points: 4,
      cost: amounts(5, 0, 5, 0, 0),
    ),
    GameCard(
      id: 33,
      tier: 3,
      bonus: g,
      points: 3,
      cost: amounts(3, 3, 0, 3, 3),
    ),
    GameCard(
      id: 34,
      tier: 3,
      bonus: r,
      points: 4,
      cost: amounts(0, 0, 6, 2, 3),
    ),
    GameCard(
      id: 35,
      tier: 3,
      bonus: k,
      points: 5,
      cost: amounts(6, 5, 0, 0, 0),
    ),
    GameCard(
      id: 36,
      tier: 3,
      bonus: w,
      points: 8,
      cost: amounts(0, 0, 0, 0, 1),
    ),
  ],
  patrons: [
    Patron(id: 1, points: 3, requirement: amounts(2, 0, 0, 0, 0)),
    Patron(id: 2, points: 3, requirement: amounts(1, 1, 0, 0, 0)),
    Patron(id: 3, points: 3, requirement: amounts(0, 0, 0, 0, 3)),
    Patron(id: 4, points: 3, requirement: amounts(0, 0, 2, 2, 0)),
    Patron(id: 5, points: 3, requirement: amounts(0, 3, 0, 0, 0)),
  ],
  setups: const [
    Setup(players: 2, tokensPerResource: 4, wildTokens: 5, patrons: 3),
    Setup(players: 3, tokensPerResource: 5, wildTokens: 5, patrons: 4),
    Setup(players: 4, tokensPerResource: 7, wildTokens: 5, patrons: 5),
  ],
);

final rules = Rules(data);

/// A state laid out by hand. By default it is Ann's turn in a two-player
/// game with a full supply, tier 1 showing cards 1-4 and nothing else out.
GameState table({
  List<PlayerState>? players,
  int current = 0,
  int firstPlayer = 0,
  Tokens? supply,
  List<List<int>>? decks,
  List<List<int?>>? market,
  List<int> patrons = const [],
  bool finalRound = false,
  int passesInARow = 0,
}) => GameState(
  players: players ?? [PlayerState(name: 'Ann'), PlayerState(name: 'Bob')],
  firstPlayer: firstPlayer,
  current: current,
  phase: Phase.action,
  supply: supply ?? Tokens(Counts.all(4), 5),
  decks:
      decks ??
      [
        [5, 6],
        [],
        [],
      ],
  market:
      market ??
      [
        [1, 2, 3, 4],
        [21, 22, null, null],
        [31, null, null, null],
      ],
  patrons: patrons,
  finalRound: finalRound,
  passesInARow: passesInARow,
);

PlayerState player(
  String name, {
  Counts? tokens,
  int wild = 0,
  List<int> cards = const [],
  List<int> reserved = const [],
  List<int> patrons = const [],
}) => PlayerState(
  name: name,
  tokens: Tokens(tokens ?? Counts.zero, wild),
  cards: cards,
  reserved: reserved,
  patrons: patrons,
);

void main() {
  group('dealing a new game', () {
    test('lays out the market, decks, tokens and patrons', () {
      for (final (count, tokens, patrons) in [
        (2, 4, 3),
        (3, 5, 4),
        (4, 7, 5),
      ]) {
        final state = rules.newGame(
          names: [for (var i = 0; i < count; i++) 'P$i'],
          random: Random(count),
        );
        expect(state.players, hasLength(count));
        expect(state.supply, Tokens(Counts.all(tokens), 5));
        expect(state.patrons, hasLength(patrons));
        expect(state.market[0].nonNulls, hasLength(4));
        expect(state.decks[0], hasLength(9 - 4));
        expect(state.decks[1], hasLength(6 - 4));
        expect(state.decks[2], hasLength(6 - 4));
        expect(state.current, state.firstPlayer);
        expect(state.phase, Phase.action);
        expect(rules.inconsistency(state), isNull);
        for (final p in state.players) {
          expect(p.tokens, Tokens.none);
          expect(p.cards, isEmpty);
          expect(p.reserved, isEmpty);
        }
      }
    });

    test('is the same for the same seed and differs between seeds', () {
      String deal(int seed) => rules
          .newGame(names: ['a', 'b'], random: Random(seed))
          .toJson()
          .toString();
      expect(deal(7), deal(7));
      expect(deal(7), isNot(deal(8)));
    });

    test('can be told who goes first', () {
      final state = rules.newGame(
        names: ['a', 'b', 'c'],
        random: Random(1),
        firstPlayer: 2,
      );
      expect(state.firstPlayer, 2);
      expect(state.current, 2);
    });
  });

  group('taking tokens', () {
    test('three different resources', () {
      final next = rules.apply(table(), TakeTokens(amounts(1, 1, 0, 1, 0)));
      expect(next.players[0].tokens.colours, amounts(1, 1, 0, 1, 0));
      expect(next.supply.colours, amounts(3, 3, 4, 3, 4));
      expect(next.supply.wild, 5);
      expect(next.current, 1);
    });

    test('fewer than three is refused while three resources are left', () {
      expect(rules.mayTake(table(), amounts(1, 1, 0, 0, 0)), isFalse);
      expect(rules.mayTake(table(), amounts(1, 0, 0, 0, 0)), isFalse);
      expect(
        () => rules.apply(table(), TakeTokens(amounts(1, 1, 0, 0, 0))),
        throwsStateError,
      );
    });

    test('when only two resources are left, one of each is taken', () {
      final state = table(supply: Tokens(amounts(0, 2, 0, 0, 1), 5));
      expect(rules.mayTake(state, amounts(0, 1, 0, 0, 1)), isTrue);
      expect(rules.mayTake(state, amounts(0, 1, 0, 0, 0)), isFalse);
      expect(rules.tokenChoices(state), [amounts(0, 1, 0, 0, 1)]);
    });

    test('when only one resource is left, a single token is taken', () {
      final state = table(supply: Tokens(amounts(0, 0, 3, 0, 0), 5));
      expect(rules.tokenChoices(state), [amounts(0, 0, 1, 0, 0)]);
    });

    test('two of one resource needs a pile of at least four', () {
      expect(rules.mayTake(table(), amounts(0, 2, 0, 0, 0)), isTrue);
      final low = table(supply: Tokens(amounts(4, 3, 4, 4, 4), 5));
      expect(rules.mayTake(low, amounts(0, 2, 0, 0, 0)), isFalse);
      expect(rules.mayTake(low, amounts(2, 0, 0, 0, 0)), isTrue);
    });

    test('other shapes are refused', () {
      final state = table(supply: Tokens(Counts.all(7), 5));
      expect(rules.mayTake(state, amounts(2, 1, 0, 0, 0)), isFalse);
      expect(rules.mayTake(state, amounts(3, 0, 0, 0, 0)), isFalse);
      expect(rules.mayTake(state, amounts(1, 1, 1, 1, 0)), isFalse);
      expect(rules.mayTake(state, Counts.zero), isFalse);
    });

    test('a token that is not in the supply cannot be taken', () {
      final state = table(supply: Tokens(amounts(0, 4, 4, 4, 4), 5));
      expect(rules.mayTake(state, amounts(1, 1, 1, 0, 0)), isFalse);
    });

    test('a pile can be emptied one token at a time', () {
      final state = table(supply: Tokens(amounts(1, 1, 1, 0, 0), 5));
      final next = rules.apply(state, TakeTokens(amounts(1, 1, 1, 0, 0)));
      expect(next.supply.colours, Counts.zero);
    });

    test(
      'every choice offered is allowed, and there are 10 + 5 at the start',
      () {
        final choices = rules.tokenChoices(table());
        expect(choices, hasLength(15));
        expect(choices.every((t) => rules.mayTake(table(), t)), isTrue);
      },
    );
  });

  group('reserving', () {
    test('a market card comes with a wild token and is replaced', () {
      final next = rules.apply(table(), const ReserveFromMarket(1, 1));
      final ann = next.players[0];
      expect(ann.reserved.single, 2);
      expect(ann.tokens.wild, 1);
      expect(next.supply.wild, 4);
      expect(next.market[0], [1, 6, 3, 4]);
      expect(next.decks[0], [5]);
    });

    test('the top card of a deck is taken unseen', () {
      final next = rules.apply(table(), const ReserveFromDeck(1));
      final ann = next.players[0];
      expect(ann.reserved.single, 6);
      expect(next.decks[0], [5]);
      expect(next.market[0], [1, 2, 3, 4]);
    });

    test('still works when no wild token is left', () {
      final state = table(supply: Tokens(Counts.all(4), 0));
      final next = rules.apply(state, const ReserveFromMarket(1, 0));
      expect(next.players[0].reserved, hasLength(1));
      expect(next.players[0].tokens.wild, 0);
    });

    test('is refused with three cards already reserved', () {
      final state = table(
        players: [
          player('Ann', reserved: const [7, 8, 9]),
          player('Bob'),
        ],
      );
      expect(rules.whyNot(state, const ReserveFromMarket(1, 0)), isNotNull);
      expect(rules.whyNot(state, const ReserveFromDeck(1)), isNotNull);
    });

    test('is refused from an empty deck or an empty slot', () {
      expect(rules.whyNot(table(), const ReserveFromDeck(2)), isNotNull);
      expect(rules.whyNot(table(), const ReserveFromMarket(2, 2)), isNotNull);
      expect(rules.whyNot(table(), const ReserveFromMarket(4, 0)), isNotNull);
    });

    test('a slot stays empty once its deck has run out', () {
      final next = rules.apply(table(), const ReserveFromMarket(2, 0));
      expect(next.market[1], [null, 22, null, null]);
    });

    test('a card the player could afford may still be reserved', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(0, 2, 1, 0, 0)),
          player('Bob'),
        ],
      );
      expect(rules.whyNot(state, const BuyFromMarket(1, 0)), isNull);
      expect(rules.whyNot(state, const ReserveFromMarket(1, 0)), isNull);
    });
  });

  group('buying', () {
    test('pays the cost and moves the card to the player', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(1, 2, 1, 0, 0)),
          player('Bob'),
        ],
        supply: Tokens(amounts(3, 2, 3, 4, 4), 5),
      );
      final next = rules.apply(state, const BuyFromMarket(1, 0));
      final ann = next.players[0];
      expect(ann.cards, [1]);
      expect(ann.tokens.colours, amounts(1, 0, 0, 0, 0));
      expect(next.supply.colours, amounts(3, 4, 4, 4, 4));
      expect(next.market[0], [6, 2, 3, 4]);
      expect(rules.bonuses(ann), amounts(1, 0, 0, 0, 0));
    });

    test('bonuses reduce the cost', () {
      // Card 21 costs five blue. Two blue bonuses leave three to pay.
      final ann = player('Ann', tokens: amounts(0, 3, 0, 0, 0), cards: [8, 9]);
      expect(rules.payment(ann, data.card(21)), Tokens(amounts(0, 3, 0, 0, 0)));
    });

    test('with enough bonuses a card is free', () {
      final ann = player('Ann', cards: [8, 9]); // two blue bonuses
      final state = table(
        players: [ann, player('Bob')],
        market: [
          [1, null, null, null],
          [null, null, null, null],
          [null, null, null, null],
        ],
      );
      // Card 1 costs two blue and one green: the green is still owed.
      expect(rules.payment(ann, data.card(1)), isNull);
      final withGreen = player('Ann', cards: [8, 9, 3]);
      expect(rules.payment(withGreen, data.card(1)), Tokens.none);
      final next = rules.apply(
        state.withCurrentPlayer(withGreen),
        const BuyFromMarket(1, 0),
      );
      expect(next.players[0].cards, [8, 9, 3, 1]);
    });

    test('wild tokens cover only what coloured tokens cannot', () {
      // Card 5 costs two white and two red.
      final ann = player('Ann', tokens: amounts(2, 0, 0, 1, 0), wild: 3);
      expect(
        rules.payment(ann, data.card(5)),
        Tokens(amounts(2, 0, 0, 1, 0), 1),
      );
    });

    test('paid tokens, wild ones included, go back to the supply', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(0, 1, 0, 0, 0), wild: 2),
          player('Bob'),
        ],
        supply: Tokens(amounts(4, 3, 4, 4, 4), 3),
      );
      final next = rules.apply(state, const BuyFromMarket(1, 0));
      expect(next.players[0].tokens, Tokens.none);
      expect(next.supply, Tokens(Counts.all(4), 5));
    });

    test('is refused when the player cannot pay', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(0, 1, 1, 0, 0)),
          player('Bob'),
        ],
      );
      expect(rules.whyNot(state, const BuyFromMarket(1, 0)), isNotNull);
      expect(
        () => rules.apply(state, const BuyFromMarket(1, 0)),
        throwsStateError,
      );
    });

    test('a reserved card can be bought, and no slot is refilled', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(0, 0, 0, 0, 2), reserved: const [9, 7]),
          player('Bob'),
        ],
      );
      expect(rules.whyNot(state, const BuyReserved(0)), isNotNull);
      final next = rules.apply(state, const BuyReserved(1));
      expect(next.players[0].cards, [7]);
      expect(next.players[0].reserved.single, 9);
      expect(next.market, state.market);
      expect(next.decks, state.decks);
    });

    test("another player's reserved card cannot be bought", () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(0, 0, 0, 0, 2)),
          player('Bob', reserved: const [7]),
        ],
      );
      expect(rules.whyNot(state, const BuyReserved(0)), isNotNull);
    });

    test('points come from cards and patrons', () {
      final ann = player('Ann', cards: [2, 21, 31], patrons: [1]);
      expect(rules.points(ann), 1 + 2 + 5 + 3);
    });
  });

  group('the token limit', () {
    final ann = player('Ann', tokens: amounts(2, 2, 2, 2, 0), wild: 1);

    test('going over ten means handing tokens back', () {
      final state = table(
        players: [ann, player('Bob')],
        supply: Tokens(amounts(2, 2, 2, 2, 4), 4),
      );
      final over = rules.apply(state, TakeTokens(amounts(1, 1, 0, 0, 1)));
      expect(over.phase, Phase.returnTokens);
      expect(over.current, 0);
      expect(rules.excessTokens(over), 2);

      // Too few, too many, or tokens the player does not have are refused.
      expect(
        rules.whyNot(over, ReturnTokens(Tokens(amounts(1, 0, 0, 0, 0)))),
        isNotNull,
      );
      expect(
        rules.whyNot(over, ReturnTokens(Tokens(amounts(1, 1, 1, 0, 0)))),
        isNotNull,
      );
      expect(
        rules.whyNot(over, ReturnTokens(Tokens(amounts(0, 0, 0, 0, 2)))),
        isNotNull,
      );

      // A token just taken, or a wild one, may be handed back.
      final done = rules.apply(
        over,
        ReturnTokens(Tokens(amounts(0, 0, 0, 0, 1), 1)),
      );
      expect(done.players[0].tokens, Tokens(amounts(3, 3, 2, 2, 0)));
      expect(done.players[0].tokens.total, 10);
      expect(done.supply, Tokens(amounts(1, 1, 2, 2, 4), 5));
      expect(done.current, 1);
      expect(done.phase, Phase.action);
    });

    test('exactly ten is fine', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(2, 2, 2, 1, 0)),
          player('Bob'),
        ],
      );
      final next = rules.apply(state, TakeTokens(amounts(1, 1, 1, 0, 0)));
      expect(next.phase, Phase.action);
      expect(next.current, 1);
    });

    test('tokens cannot be handed back otherwise', () {
      expect(
        rules.whyNot(
          table(players: [ann, player('Bob')]),
          ReturnTokens(Tokens(amounts(1, 0, 0, 0, 0))),
        ),
        isNotNull,
      );
    });

    test('a wild token from reserving can push a player over', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(2, 2, 2, 2, 2)),
          player('Bob'),
        ],
      );
      final over = rules.apply(state, const ReserveFromMarket(1, 0));
      expect(over.phase, Phase.returnTokens);
      expect(rules.excessTokens(over), 1);
    });

    test('every way of handing back is offered once', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(4, 4, 1, 0, 0), wild: 1),
          player('Bob'),
        ],
        supply: Tokens(amounts(0, 0, 3, 4, 4), 4),
      );
      final over = rules.apply(state, TakeTokens(amounts(0, 0, 1, 1, 1)));
      expect(rules.excessTokens(over), 3);
      final moves = rules.legalMoves(over).cast<ReturnTokens>();
      expect({for (final m in moves) m.tokens}, hasLength(moves.length));
      expect(moves.every((m) => rules.whyNot(over, m) == null), isTrue);
      expect(moves.every((m) => m.tokens.total == 3), isTrue);
    });
  });

  group('patrons', () {
    test('one arrives at the end of the turn once its requirement is met', () {
      // Patron 1 needs two white bonuses. Ann has one and buys another.
      final state = table(
        players: [
          player('Ann', tokens: amounts(0, 2, 1, 0, 0), cards: [6]),
          player('Bob'),
        ],
        patrons: [1, 3],
      );
      final next = rules.apply(state, const BuyFromMarket(1, 0));
      expect(next.players[0].patrons, [1]);
      expect(next.patrons, [3]);
      expect(rules.points(next.players[0]), 3);
      expect(next.current, 1);
    });

    test('tokens and reserved cards do not count towards one', () {
      final state = table(
        players: [
          player(
            'Ann',
            tokens: amounts(4, 0, 0, 0, 0),
            cards: [6],
            reserved: const [7],
          ),
          player('Bob'),
        ],
        patrons: [1],
      );
      final next = rules.apply(state, TakeTokens(amounts(0, 1, 1, 1, 0)));
      expect(next.players[0].patrons, isEmpty);
    });

    test('one arrives whatever the action was', () {
      final state = table(
        players: [
          player('Ann', cards: [6, 7]),
          player('Bob'),
        ],
        patrons: [1],
      );
      final next = rules.apply(state, TakeTokens(amounts(0, 1, 1, 1, 0)));
      expect(next.players[0].patrons, [1]);
    });

    test('with several qualifying, the player picks one and gets only one', () {
      // Two white and one blue bonus meet patrons 1 and 2.
      final state = table(
        players: [
          player('Ann', cards: [6, 7, 8]),
          player('Bob'),
        ],
        patrons: [1, 2, 3],
      );
      final waiting = rules.apply(state, TakeTokens(amounts(0, 1, 1, 1, 0)));
      expect(waiting.phase, Phase.choosePatron);
      expect(waiting.current, 0);
      expect(rules.qualifyingPatrons(waiting), [1, 2]);
      expect(rules.whyNot(waiting, const ChoosePatron(3)), isNotNull);

      final chosen = rules.apply(waiting, const ChoosePatron(2));
      expect(chosen.players[0].patrons, [2]);
      expect(chosen.patrons, [1, 3]);
      expect(chosen.current, 1);

      // The other one arrives at the end of a later turn.
      final bobMoved = rules.apply(chosen, TakeTokens(amounts(0, 1, 1, 1, 0)));
      final later = rules.apply(bobMoved, TakeTokens(amounts(1, 0, 1, 0, 1)));
      expect(later.players[0].patrons, [2, 1]);
    });

    test('the token limit is settled before the patron arrives', () {
      final state = table(
        players: [
          player('Ann', tokens: amounts(2, 2, 2, 2, 2), cards: [6, 7]),
          player('Bob'),
        ],
        supply: Tokens(amounts(2, 2, 2, 2, 2), 5),
        patrons: [1],
      );
      final over = rules.apply(state, TakeTokens(amounts(1, 1, 1, 0, 0)));
      expect(over.phase, Phase.returnTokens);
      expect(over.players[0].patrons, isEmpty);
      final done = rules.apply(
        over,
        ReturnTokens(Tokens(amounts(1, 1, 1, 0, 0))),
      );
      expect(done.players[0].patrons, [1]);
    });
  });

  group('the end of the game', () {
    /// Ann is one cheap purchase (card 36, eight points) from the target.
    GameState nearTheEnd({
      required int current,
      int firstPlayer = 0,
      List<int> bobCards = const [],
    }) => table(
      players: [
        player('Ann', tokens: amounts(0, 0, 0, 0, 1), cards: [31, 2, 21]),
        player('Bob', tokens: amounts(0, 0, 0, 0, 1), cards: bobCards),
        player('Cat'),
      ],
      current: current,
      firstPlayer: firstPlayer,
      supply: Tokens(Counts.all(5), 5),
      market: [
        [1, 2, 3, 4],
        [22, null, null, null],
        [36, null, null, null],
      ],
    );

    test('reaching the target starts the final round, which is played out', () {
      var state = nearTheEnd(current: 0);
      expect(rules.points(state.players[0]), 8);
      state = rules.apply(state, const BuyFromMarket(3, 0));
      expect(rules.points(state.players[0]), 16);
      expect(state.finalRound, isTrue);
      expect(state.phase, Phase.action);
      expect(state.current, 1);

      state = rules.apply(state, TakeTokens(amounts(1, 1, 1, 0, 0)));
      expect(state.isOver, isFalse);
      state = rules.apply(state, TakeTokens(amounts(1, 1, 1, 0, 0)));
      expect(state.isOver, isTrue);
      expect(rules.legalMoves(state), isEmpty);
      expect(rules.winners(state), [0]);
    });

    test('in the final round, those who have had their last turn are known', () {
      List<int> finished(GameState state) => [
        for (var i = 0; i < state.players.length; i++)
          if (state.hasFinished(i)) i,
      ];
      // Cat went first, so Ann is second and Bob last.
      var state = nearTheEnd(current: 2, firstPlayer: 2);
      final take = TakeTokens(amounts(1, 1, 1, 0, 0));
      expect(finished(state), isEmpty);
      state = rules.apply(state, take);
      // Cat has had a turn in this round, but it was not known to be the last.
      expect(finished(state), isEmpty);
      state = rules.apply(state, const BuyFromMarket(3, 0));
      expect(state.finalRound, isTrue);
      expect(state.current, 1);
      expect(finished(state), [0, 2]);
      state = rules.apply(state, take);
      expect(state.isOver, isTrue);
      expect(finished(state), [0, 1, 2]);
    });

    test(
      'ends at once when the last player in the round reaches the target',
      () {
        // Bob went first, so Ann is last in the round.
        var state = nearTheEnd(current: 0, firstPlayer: 1);
        state = rules.apply(state, const BuyFromMarket(3, 0));
        expect(state.isOver, isTrue);
      },
    );

    test('a patron can carry a player over the target', () {
      final state = table(
        players: [
          // One white bonus so far; patron 1 needs two.
          player('Ann', tokens: amounts(0, 2, 1, 0, 0), cards: [31, 32, 34]),
          player('Bob'),
        ],
        firstPlayer: 1,
        patrons: [1],
      );
      expect(rules.points(state.players[0]), 13);
      final next = rules.apply(state, const BuyFromMarket(1, 0));
      expect(rules.points(next.players[0]), 16);
      expect(next.isOver, isTrue);
    });

    test('no move is accepted once the game is over', () {
      var state = nearTheEnd(current: 0, firstPlayer: 1);
      state = rules.apply(state, const BuyFromMarket(3, 0));
      expect(
        rules.whyNot(state, TakeTokens(amounts(1, 1, 1, 0, 0))),
        isNotNull,
      );
    });

    test('the most points wins, and scores can pass the target', () {
      final state = table(
        players: [
          player('Ann', cards: [31, 32, 35, 2]), // 15
          player('Bob', cards: [31, 32, 35, 36]), // 22
        ],
      );
      expect(rules.winners(state), [1]);
    });

    test('on equal points the player with fewer cards wins', () {
      final state = table(
        players: [
          player('Ann', cards: [31, 32, 35, 2]), // 15 with four cards
          player('Bob', cards: [36, 31, 21]), // 15 with three cards
          player('Cat', cards: [31, 32, 35]), // 14
        ],
      );
      expect(rules.winners(state), [1]);
    });

    test('players level on points and cards share the win', () {
      final state = table(
        players: [
          player('Ann', cards: [31, 32, 35, 2]),
          player('Bob', cards: [35, 32, 31, 2]),
          player('Cat', cards: [36]),
        ],
      );
      expect(rules.winners(state), [0, 1]);
    });

    test('everyone has a place, by the same rule, and players who share one '
        'leave out the next', () {
      final state = table(
        players: [
          player('Ann', cards: [36]),
          player('Bob', cards: [31, 32, 35, 2]), // 15 with four cards
          player('Cat', cards: [36, 31, 21]), // 15 with three cards
          player('Dan', cards: [35, 32, 31, 2]), // the same as Bob
        ],
      );
      expect(rules.places(state), [4, 2, 1, 2]);
      expect(rules.winners(state), [2]);
    });
  });

  group('having no legal action', () {
    /// Nothing to take, nothing affordable, and no room to reserve.
    GameState stuck() => table(
      players: [
        player('Ann', reserved: const [7, 8, 9]),
        player('Bob', tokens: amounts(4, 4, 4, 4, 4)),
      ],
      supply: const Tokens(Counts.zero, 5),
    );

    test('the turn is passed, and passing is not allowed otherwise', () {
      expect(rules.hasAnyAction(stuck()), isFalse);
      expect(rules.legalMoves(stuck()), hasLength(1));
      expect(rules.legalMoves(stuck()).single, isA<Pass>());
      final next = rules.apply(stuck(), const Pass());
      expect(next.current, 1);
      expect(next.passesInARow, 1);

      expect(rules.whyNot(table(), const Pass()), isNotNull);
    });

    test('room to reserve counts as an action', () {
      final state = table(supply: const Tokens(Counts.zero, 0));
      expect(rules.hasAnyAction(state), isTrue);
    });

    test('an affordable reserved card counts as an action', () {
      final state = stuck().withCurrentPlayer(
        player('Ann', wild: 2, reserved: const [7, 8, 9]),
      );
      expect(rules.hasAnyAction(state), isTrue);
      expect(rules.legalMoves(state).whereType<BuyReserved>(), hasLength(2));
    });

    test('a whole round of passes ends the game', () {
      final state = stuck().copyWith(passesInARow: 1);
      final next = rules.apply(state, const Pass());
      expect(next.isOver, isTrue);
    });

    test('an action resets the count of passes', () {
      final state = table(passesInARow: 1);
      final next = rules.apply(state, TakeTokens(amounts(1, 1, 1, 0, 0)));
      expect(next.passesInARow, 0);
    });

    /// Ann can do nothing, as in [stuck], and nothing is on the table but the
    /// [patrons]. She has bought [cards]: the bonuses of those meet a patron
    /// that did not come at the end of an earlier turn, as she chose another
    /// one over it then.
    GameState owed({
      required List<int> cards,
      required List<int> patrons,
      int passesInARow = 0,
    }) => table(
      players: [
        player('Ann', cards: cards, reserved: const [7, 9, 5]),
        player('Bob', tokens: amounts(4, 4, 4, 4, 4)),
      ],
      supply: const Tokens(Counts.zero, 5),
      market: const [
        [null, null, null, null],
        [null, null, null, null],
        [null, null, null, null],
      ],
      decks: const [[], [], []],
      patrons: patrons,
      passesInARow: passesInARow,
    );

    test('a patron that is due comes at the end of a turn that is passed as '
        'well', () {
      // Two white bonuses meet patron 1.
      final state = owed(cards: [6, 1], patrons: [1, 3]);
      expect(rules.legalMoves(state).single, isA<Pass>());
      final next = rules.apply(state, const Pass());
      expect(next.players[0].patrons, [1]);
      expect(next.patrons, [3]);
      expect(rules.points(next.players[0]), 3);
      // The turn has been passed all the same.
      expect(next.current, 1);
      expect(next.passesInARow, 1);
    });

    test('with several due the player picks one then too, and gets only '
        'one', () {
      // Two white and one blue bonus meet patrons 1 and 2.
      final state = owed(cards: [6, 1, 8], patrons: [1, 2, 3]);
      expect(rules.legalMoves(state).single, isA<Pass>());
      final waiting = rules.apply(state, const Pass());
      expect(waiting.phase, Phase.choosePatron);
      expect(waiting.current, 0);
      expect(rules.legalMoves(waiting), hasLength(2));

      final chosen = rules.apply(waiting, const ChoosePatron(2));
      expect(chosen.players[0].patrons, [2]);
      expect(chosen.patrons, [1, 3]);
      expect(chosen.current, 1);
      expect(chosen.passesInARow, 1);
    });

    test('a whole round of passes ends the game, also when a patron came at '
        'the end of one of them', () {
      // Bob had to pass before her.
      final one = owed(cards: [6, 1], patrons: [1, 3], passesInARow: 1);
      final end = rules.apply(one, const Pass());
      expect(end.isOver, isTrue);
      expect(end.players[0].patrons, [1]);
      expect(rules.points(end.players[0]), 3);

      // So it is when she had to choose one.
      final several = owed(
        cards: [6, 1, 8],
        patrons: [1, 2, 3],
        passesInARow: 1,
      );
      final waiting = rules.apply(several, const Pass());
      expect(waiting.isOver, isFalse);
      final chosen = rules.apply(waiting, const ChoosePatron(1));
      expect(chosen.isOver, isTrue);
      expect(chosen.players[0].patrons, [1]);
    });

    test('whoever has done something has not passed, whatever follows the '
        'action', () {
      // Bob had to pass before her. Ann takes tokens, has to hand some
      // back, and then chooses between two patrons.
      final state = table(
        players: [
          player('Ann', tokens: amounts(2, 2, 2, 2, 2), cards: [6, 1, 8]),
          player('Bob'),
        ],
        supply: Tokens(amounts(2, 2, 2, 2, 2), 5),
        patrons: [1, 2, 3],
        passesInARow: 1,
      );
      final over = rules.apply(state, TakeTokens(amounts(1, 1, 1, 0, 0)));
      expect(over.phase, Phase.returnTokens);
      final waiting = rules.apply(
        over,
        ReturnTokens(Tokens(amounts(1, 1, 1, 0, 0))),
      );
      expect(waiting.phase, Phase.choosePatron);
      final chosen = rules.apply(waiting, const ChoosePatron(1));
      expect(chosen.current, 1);
      expect(chosen.passesInARow, 0);
      expect(chosen.isOver, isFalse);
    });
  });

  test('turns go round in order from the first player', () {
    var state = table(
      players: [player('Ann'), player('Bob'), player('Cat')],
      current: 1,
      firstPlayer: 1,
      supply: Tokens(Counts.all(5), 5),
    );
    final order = <int>[];
    for (var i = 0; i < 5; i++) {
      order.add(state.current);
      state = rules.apply(state, TakeTokens(rules.tokenChoices(state).first));
    }
    expect(order, [1, 2, 0, 1, 2]);
  });
}
