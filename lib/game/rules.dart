import 'dart:math';

import 'data.dart';
import 'moves.dart';
import 'resource.dart';
import 'state.dart';

/// Face-up cards per tier.
const int marketSize = 4;

/// Reaching this many points starts the final round.
const int targetPoints = 15;

/// The most tokens a player may hold at the end of their turn.
const int tokenLimit = 10;

/// The most cards a player may have reserved.
const int reserveLimit = 3;

/// The most coloured tokens a player takes in one turn.
const int takeLimit = 3;

/// Two tokens of one resource may be taken only from a pile of at least this
/// many.
const int takeTwoMinimumPile = 4;

/// The rules of the game: what a player may do, and what each move leads to.
///
/// Nothing here holds state. Every method takes a [GameState] and either
/// answers a question about it or returns the state that follows.
class Rules {
  const Rules(this.data);

  final GameData data;

  // --------------------------------------------------------------- set-up

  /// Deals a new game. The order of [names] is the turn order.
  GameState newGame({
    required List<String> names,
    required Random random,
    int? firstPlayer,
  }) {
    final setup = data.setupFor(names.length);
    final decks = <List<int>>[];
    final market = <List<int?>>[];
    for (var tier = 1; tier <= tierCount; tier++) {
      final deck = [
        for (final card in data.cards)
          if (card.tier == tier) card.id,
      ]..shuffle(random);
      market.add([
        for (var slot = 0; slot < marketSize; slot++)
          deck.isEmpty ? null : deck.removeLast(),
      ]);
      decks.add(deck);
    }
    final patrons = [for (final patron in data.patrons) patron.id]
      ..shuffle(random);
    final first = firstPlayer ?? random.nextInt(names.length);
    return GameState(
      players: [for (final name in names) PlayerState(name: name)],
      firstPlayer: first,
      current: first,
      phase: Phase.action,
      supply: Tokens(Counts.all(setup.tokensPerResource), setup.wildTokens),
      decks: decks,
      market: market,
      patrons: patrons.take(setup.patrons).toList(),
    );
  }

  // ------------------------------------------------------------ questions

  /// The permanent discounts a player has from the cards they have bought.
  Counts bonuses(PlayerState player) {
    final amounts = List.filled(Resource.values.length, 0);
    for (final id in player.cards) {
      amounts[data.card(id).bonus.index]++;
    }
    return Counts(amounts);
  }

  int points(PlayerState player) {
    var total = 0;
    for (final id in player.cards) {
      total += data.card(id).points;
    }
    for (final id in player.patrons) {
      total += data.patron(id).points;
    }
    return total;
  }

  /// The tokens [player] would hand over to buy [card], or null if they
  /// cannot afford it. Coloured tokens are spent first; wild tokens only
  /// cover what is still missing.
  Tokens? payment(PlayerState player, GameCard card) {
    final discount = bonuses(player);
    final colours = List.filled(Resource.values.length, 0);
    var wild = 0;
    for (final r in Resource.values) {
      final owed = max(0, card.cost[r] - discount[r]);
      final paid = min(owed, player.tokens.colours[r]);
      colours[r.index] = paid;
      wild += owed - paid;
    }
    return wild <= player.tokens.wild ? Tokens(Counts(colours), wild) : null;
  }

  /// Whether the current player may take exactly these coloured tokens.
  bool mayTake(GameState state, Counts tokens) {
    final pile = state.supply.colours;
    final picked = tokens.present;
    if (picked.isEmpty || !pile.covers(tokens)) return false;
    if (picked.length == 1 && tokens[picked.single] == 2) {
      return pile[picked.single] >= takeTwoMinimumPile;
    }
    if (picked.any((r) => tokens[r] != 1)) return false;
    // One each of three resources, or of every resource left if fewer than
    // three remain.
    return picked.length == min(takeLimit, pile.present.length);
  }

  /// Every way the current player may take coloured tokens.
  List<Counts> tokenChoices(GameState state) {
    final pile = state.supply.colours;
    final available = pile.present;
    final size = min(takeLimit, available.length);
    return [
      if (size > 0)
        for (final group in _groups(available, size))
          group.fold(Counts.zero, (sum, r) => sum.plus(r, 1)),
      for (final r in available)
        if (pile[r] >= takeTwoMinimumPile) Counts.of(r, 2),
    ];
  }

  /// Whether the current player has room to reserve another card.
  bool hasRoomToReserve(GameState state) =>
      state.currentPlayer.reserved.length < reserveLimit;

  /// The patrons whose requirement the current player's bonuses meet.
  List<int> qualifyingPatrons(GameState state) {
    final have = bonuses(state.currentPlayer);
    return [
      for (final id in state.patrons)
        if (have.covers(data.patron(id).requirement)) id,
    ];
  }

  /// Whether the current player can do anything other than pass.
  bool hasAnyAction(GameState state) {
    if (!state.supply.colours.isZero) return true;
    final player = state.currentPlayer;
    final faceUp = [
      for (final row in state.market)
        for (final id in row) ?id,
    ];
    if (hasRoomToReserve(state) &&
        (faceUp.isNotEmpty || state.decks.any((deck) => deck.isNotEmpty))) {
      return true;
    }
    return [
      ...faceUp,
      ...player.reserved,
    ].any((id) => payment(player, data.card(id)) != null);
  }

  /// How many tokens the current player still has to hand back.
  int excessTokens(GameState state) =>
      max(0, state.currentPlayer.tokens.total - tokenLimit);

  /// The place each player is in, in the order of the players: 1 for the
  /// first. The most points come first, then the fewest cards bought. Players
  /// still level after that share a place, and the next one is left out.
  List<int> places(GameState state) {
    bool isAhead(PlayerState a, PlayerState b) {
      final lead = points(a) - points(b);
      return lead > 0 || lead == 0 && a.cards.length < b.cards.length;
    }

    return [
      for (final player in state.players)
        1 + state.players.where((other) => isAhead(other, player)).length,
    ];
  }

  /// The indexes of the winning players: more than one if they share the
  /// first place.
  List<int> winners(GameState state) => [
    for (final (index, place) in places(state).indexed)
      if (place == 1) index,
  ];

  /// Why [move] is not allowed in [state], or null if it is allowed.
  String? whyNot(GameState state, Move move) {
    final player = state.currentPlayer;
    final wanted = switch (move) {
      ReturnTokens() => Phase.returnTokens,
      ChoosePatron() => Phase.choosePatron,
      _ => Phase.action,
    };
    if (state.phase != wanted) return 'the game is waiting for something else';

    switch (move) {
      case TakeTokens(:final tokens):
        if (!mayTake(state, tokens)) return 'those tokens cannot be taken';
      case ReserveFromMarket(:final tier, :final slot):
        if (!hasRoomToReserve(state)) return 'three cards are already reserved';
        if (_marketCard(state, tier, slot) == null) return 'no card there';
      case ReserveFromDeck(:final tier):
        if (!hasRoomToReserve(state)) return 'three cards are already reserved';
        if (tier < 1 || tier > tierCount || state.decks[tier - 1].isEmpty) {
          return 'that deck is empty';
        }
      case BuyFromMarket(:final tier, :final slot):
        final id = _marketCard(state, tier, slot);
        if (id == null) return 'no card there';
        if (payment(player, data.card(id)) == null) return 'cannot afford it';
      case BuyReserved(:final index):
        if (index < 0 || index >= player.reserved.length) {
          return 'no card there';
        }
        final card = data.card(player.reserved[index]);
        if (payment(player, card) == null) return 'cannot afford it';
      case ReturnTokens(:final tokens):
        if (tokens.wild < 0 ||
            Resource.values.any((r) => tokens.colours[r] < 0)) {
          return 'a negative number of tokens';
        }
        if (!player.tokens.covers(tokens)) return 'more than the player holds';
        if (tokens.total != excessTokens(state)) {
          return 'exactly ${excessTokens(state)} must be returned';
        }
      case ChoosePatron(:final patronId):
        if (!qualifyingPatrons(state).contains(patronId)) {
          return 'that patron does not qualify';
        }
      case Pass():
        if (hasAnyAction(state)) return 'an action is possible';
    }
    return null;
  }

  /// Every move allowed in [state]. Empty once the game is over.
  List<Move> legalMoves(GameState state) {
    final player = state.currentPlayer;
    switch (state.phase) {
      case Phase.gameOver:
        return const [];
      case Phase.choosePatron:
        return [for (final id in qualifyingPatrons(state)) ChoosePatron(id)];
      case Phase.returnTokens:
        return [
          for (final tokens in _handBacks(player.tokens, excessTokens(state)))
            ReturnTokens(tokens),
        ];
      case Phase.action:
        final moves = <Move>[
          for (final tokens in tokenChoices(state)) TakeTokens(tokens),
          for (var tier = 1; tier <= tierCount; tier++) ...[
            for (var slot = 0; slot < marketSize; slot++)
              if (_marketCard(state, tier, slot) case final id?) ...[
                if (payment(player, data.card(id)) != null)
                  BuyFromMarket(tier, slot),
                if (hasRoomToReserve(state)) ReserveFromMarket(tier, slot),
              ],
            if (hasRoomToReserve(state) && state.decks[tier - 1].isNotEmpty)
              ReserveFromDeck(tier),
          ],
          for (var i = 0; i < player.reserved.length; i++)
            if (payment(player, data.card(player.reserved[i])) != null)
              BuyReserved(i),
        ];
        return moves.isEmpty ? const [Pass()] : moves;
    }
  }

  // ---------------------------------------------------------------- moves

  /// The state that follows [move]. Throws if the move is not allowed.
  GameState apply(GameState state, Move move) {
    final problem = whyNot(state, move);
    if (problem != null) throw StateError('Move not allowed: $problem');
    final player = state.currentPlayer;

    switch (move) {
      case TakeTokens(:final tokens):
        final taken = Tokens(tokens);
        return _afterAction(
          state
              .copyWith(supply: state.supply - taken)
              .withCurrentPlayer(
                player.copyWith(tokens: player.tokens + taken),
              ),
        );

      case ReserveFromMarket(:final tier, :final slot):
        final id = _marketCard(state, tier, slot)!;
        return _afterAction(_reserve(_refill(state, tier, slot), id));

      case ReserveFromDeck(:final tier):
        final deck = [...state.decks[tier - 1]];
        final id = deck.removeLast();
        return _afterAction(_reserve(_withDeck(state, tier, deck), id));

      case BuyFromMarket(:final tier, :final slot):
        final id = _marketCard(state, tier, slot)!;
        return _afterAction(_buy(_refill(state, tier, slot), id));

      case BuyReserved(:final index):
        final id = player.reserved[index];
        final remaining = [...player.reserved]..removeAt(index);
        return _afterAction(
          _buy(
            state.withCurrentPlayer(player.copyWith(reserved: remaining)),
            id,
          ),
        );

      case ReturnTokens(:final tokens):
        return _patronStep(
          state
              .copyWith(supply: state.supply + tokens)
              .withCurrentPlayer(
                player.copyWith(tokens: player.tokens - tokens),
              ),
        );

      case ChoosePatron(:final patronId):
        return _finishTurn(_award(state, patronId));

      case Pass():
        // Nothing is done, but the turn ends like any other: a patron may
        // come, which the player chose another one over before.
        return _patronStep(
          state.copyWith(passesInARow: state.passesInARow + 1),
        );
    }
  }

  /// Gives the current player a card to hold, with a wild token if any is
  /// left.
  GameState _reserve(GameState state, int cardId) {
    final player = state.currentPlayer;
    final gained = Tokens(Counts.zero, state.supply.wild > 0 ? 1 : 0);
    return state
        .copyWith(supply: state.supply - gained)
        .withCurrentPlayer(
          player.copyWith(
            tokens: player.tokens + gained,
            reserved: [...player.reserved, cardId],
          ),
        );
  }

  GameState _buy(GameState state, int cardId) {
    final player = state.currentPlayer;
    final price = payment(player, data.card(cardId))!;
    return state
        .copyWith(supply: state.supply + price)
        .withCurrentPlayer(
          player.copyWith(
            tokens: player.tokens - price,
            cards: [...player.cards, cardId],
          ),
        );
  }

  /// Takes the card out of a market slot and fills the slot from its deck.
  GameState _refill(GameState state, int tier, int slot) {
    final deck = [...state.decks[tier - 1]];
    final row = [...state.market[tier - 1]];
    row[slot] = deck.isEmpty ? null : deck.removeLast();
    return _withDeck(state, tier, deck).copyWith(
      market: [
        for (var t = 1; t <= tierCount; t++)
          t == tier ? row : state.market[t - 1],
      ],
    );
  }

  GameState _withDeck(GameState state, int tier, List<int> deck) =>
      state.copyWith(
        decks: [
          for (var t = 1; t <= tierCount; t++)
            t == tier ? deck : state.decks[t - 1],
        ],
      );

  // ----------------------------------------------------------- end of turn

  /// After the action itself: first the token limit, then patrons. Whoever
  /// has done something has not skipped the turn.
  GameState _afterAction(GameState state) {
    final acted = state.copyWith(passesInARow: 0);
    return excessTokens(acted) > 0
        ? acted.copyWith(phase: Phase.returnTokens)
        : _patronStep(acted);
  }

  GameState _patronStep(GameState state) {
    final qualifying = qualifyingPatrons(state);
    return switch (qualifying.length) {
      0 => _finishTurn(state),
      1 => _finishTurn(_award(state, qualifying.single)),
      _ => state.copyWith(phase: Phase.choosePatron),
    };
  }

  GameState _award(GameState state, int patronId) {
    final player = state.currentPlayer;
    return state
        .copyWith(
          patrons: [
            for (final id in state.patrons)
              if (id != patronId) id,
          ],
        )
        .withCurrentPlayer(
          player.copyWith(patrons: [...player.patrons, patronId]),
        );
  }

  /// Checks for the end of the game and hands the turn to the next player.
  /// Whether the turn was skipped has been counted by then, as a patron may
  /// have been chosen since.
  GameState _finishTurn(GameState state) {
    final finalRound =
        state.finalRound || points(state.currentPlayer) >= targetPoints;
    final next = (state.current + 1) % state.players.length;
    // The game ends when the round in which someone reached the target is
    // complete, so that everyone has had the same number of turns. It also
    // ends if a whole round goes by with nobody able to act.
    final over =
        (finalRound && next == state.firstPlayer) ||
        state.passesInARow >= state.players.length;
    return state.copyWith(
      finalRound: finalRound,
      current: over ? state.current : next,
      phase: over ? Phase.gameOver : Phase.action,
    );
  }

  int? _marketCard(GameState state, int tier, int slot) {
    if (tier < 1 || tier > tierCount || slot < 0 || slot >= marketSize) {
      return null;
    }
    return state.market[tier - 1][slot];
  }

  // -------------------------------------------------------------- checking

  /// Describes what is wrong with [state] if it could not have come from a
  /// real game with this data, or returns null if it holds together. Used on
  /// saved games and in tests.
  String? inconsistency(GameState state) {
    final count = state.players.length;
    if (!data.playerCounts.contains(count)) return 'bad number of players';
    if (state.current < 0 || state.current >= count) {
      return 'bad current player';
    }
    if (state.firstPlayer < 0 || state.firstPlayer >= count) {
      return 'bad first player';
    }
    if (state.decks.length != tierCount || state.market.length != tierCount) {
      return 'wrong number of tiers';
    }

    // Every card is in exactly one place, and in a place of its own tier.
    final seen = <int>{};
    bool place(int id, {int? tier}) =>
        data.hasCard(id) &&
        (tier == null || data.card(id).tier == tier) &&
        seen.add(id);
    for (var tier = 1; tier <= tierCount; tier++) {
      if (state.market[tier - 1].length != marketSize) return 'bad market row';
      for (final id in state.decks[tier - 1]) {
        if (!place(id, tier: tier)) return 'card $id misplaced in a deck';
      }
      for (final id in state.market[tier - 1]) {
        if (id != null && !place(id, tier: tier)) {
          return 'card $id misplaced in the market';
        }
      }
    }
    var held = Tokens.none;
    for (final player in state.players) {
      if (player.reserved.length > reserveLimit) return 'too many reserved';
      for (final id in [...player.cards, ...player.reserved]) {
        if (!place(id)) return 'card $id misplaced with a player';
      }
      if (player.tokens.wild < 0 ||
          Resource.values.any((r) => player.tokens.colours[r] < 0)) {
        return 'a player holds a negative number of tokens';
      }
      held += player.tokens;
    }
    if (seen.length != data.cards.length) return 'cards are missing';

    // Tokens are only ever moved, never made or lost.
    final setup = data.setupFor(count);
    if (state.supply.wild < 0 ||
        Resource.values.any((r) => state.supply.colours[r] < 0)) {
      return 'the supply holds a negative number of tokens';
    }
    final all = held + state.supply;
    if (all != Tokens(Counts.all(setup.tokensPerResource), setup.wildTokens)) {
      return 'tokens are missing or duplicated';
    }

    // Patrons are on the table or with a player, never both.
    final patrons = <int>{};
    for (final id in [
      ...state.patrons,
      for (final player in state.players) ...player.patrons,
    ]) {
      if (!data.hasPatron(id) || !patrons.add(id)) {
        return 'patron $id misplaced';
      }
    }
    if (patrons.length != setup.patrons) return 'wrong number of patrons';

    if (state.phase == Phase.returnTokens && excessTokens(state) == 0) {
      return 'nothing to hand back';
    }
    if (state.phase == Phase.choosePatron &&
        qualifyingPatrons(state).length < 2) {
      return 'no choice of patron to make';
    }
    return null;
  }
}

/// Every way of choosing [size] items from [items], keeping their order.
Iterable<List<T>> _groups<T>(List<T> items, int size) sync* {
  if (size == 0) {
    yield [];
    return;
  }
  for (var i = 0; i <= items.length - size; i++) {
    for (final rest in _groups(items.sublist(i + 1), size - 1)) {
      yield [items[i], ...rest];
    }
  }
}

/// Every way of handing back [count] tokens out of [held].
Iterable<Tokens> _handBacks(Tokens held, int count) sync* {
  // Kinds 0 to 4 are the resources; kind 5 is the wild token.
  Iterable<List<int>> split(int kind, int left) sync* {
    final has = kind < Resource.values.length
        ? held.colours[Resource.values[kind]]
        : held.wild;
    if (kind == Resource.values.length) {
      if (left <= has) yield [left];
      return;
    }
    for (var n = 0; n <= min(has, left); n++) {
      for (final rest in split(kind + 1, left - n)) {
        yield [n, ...rest];
      }
    }
  }

  for (final amounts in split(0, count)) {
    yield Tokens(
      Counts(amounts.sublist(0, Resource.values.length)),
      amounts.last,
    );
  }
}
