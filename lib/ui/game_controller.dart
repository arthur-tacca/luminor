import 'package:flutter/foundation.dart';

import '../game/game.dart';

/// A card the current player has moved to the staging area.
sealed class StagedCard {
  const StagedCard();
}

/// A face-up card from the market.
class StagedFromMarket extends StagedCard {
  const StagedFromMarket(this.tier, this.slot);

  final int tier;
  final int slot;
}

/// The unseen top card of a deck.
class StagedFromDeck extends StagedCard {
  const StagedFromDeck(this.tier);

  final int tier;
}

/// One of the current player's own reserved cards, by its position.
class StagedFromReserve extends StagedCard {
  const StagedFromReserve(this.index);

  final int index;
}

/// Holds the game being played and what the current player is doing on
/// their turn, and tells the screen when either changes.
///
/// A move is staged before it is made. Tokens picked from the supply, or a
/// card that was tapped, wait in the staging area until the player says what
/// to do with them: take the tokens, or buy or reserve the card. Each of
/// those is a move of its own, there to be made when the rules allow it.
///
/// Whether the player is holding their reserved cards face up is kept here
/// too, because it has to end with the move, like everything else here.
class GameController extends ChangeNotifier {
  GameController(this.rules, GameState state, {this.onMove}) : _state = state;

  final Rules rules;

  /// Called with the new state after every move, so that it can be saved.
  final void Function(GameState state)? onMove;

  GameState _state;
  Counts _picked = Counts.zero;
  StagedCard? _card;
  bool _revealing = false;

  GameState get state => _state;
  PlayerState get player => _state.currentPlayer;

  /// Whether the current player is holding their reserved cards face up.
  bool get revealing => _revealing;

  /// The coloured tokens staged from the supply.
  Counts get picked => _picked;

  /// The card staged, if any. Tokens and a card are never staged together.
  StagedCard? get stagedCard => _card;

  bool get isStageEmpty => _picked.isZero && _card == null;

  /// The id of the staged card.
  int? get stagedCardId => switch (_card) {
    null => null,
    StagedFromMarket(:final tier, :final slot) => _state.market[tier - 1][slot],
    StagedFromDeck(:final tier) => _state.decks[tier - 1].last,
    StagedFromReserve(:final index) => player.reserved[index],
  };

  /// Taking the staged tokens, or null while they are not ones that may be
  /// taken together.
  Move? get takeMove => _card == null ? _ifAllowed(TakeTokens(_picked)) : null;

  /// Buying the staged card, or null if it cannot be bought. The top of a
  /// deck is unseen, and never can.
  Move? get buyMove => _ifAllowed(switch (_card) {
    StagedFromMarket(:final tier, :final slot) => BuyFromMarket(tier, slot),
    StagedFromReserve(:final index) => BuyReserved(index),
    StagedFromDeck() || null => null,
  });

  /// Reserving the staged card, or null if it cannot be reserved. A card
  /// that is reserved already cannot be again.
  Move? get reserveMove => _ifAllowed(switch (_card) {
    StagedFromMarket(:final tier, :final slot) => ReserveFromMarket(tier, slot),
    StagedFromDeck(:final tier) => ReserveFromDeck(tier),
    StagedFromReserve() || null => null,
  });

  Move? _ifAllowed(Move? move) =>
      move != null && rules.whyNot(_state, move) == null ? move : null;

  /// Why nothing can be done with the staged card, for telling the player.
  /// Null when there is no such problem.
  String? get stagedProblem {
    final card = _card;
    if (card == null || buyMove != null || reserveMove != null) return null;
    return switch (card) {
      // Too dear to buy, and three cards are already reserved.
      StagedFromMarket() => 'Cannot buy or reserve',
      StagedFromDeck() => 'No room to reserve',
      StagedFromReserve() => 'Cannot afford',
    };
  }

  /// Picks a token from a pile, or puts it back if it was already picked.
  ///
  /// Tapping the only picked pile a second time picks two from it, when the
  /// pile is big enough; tapping it a third time puts both back.
  void tapPile(Resource resource) {
    if (_state.phase != Phase.action) return;
    _card = null;
    final pile = _state.supply.colours[resource];
    final mine = _picked[resource];
    final others = _picked.total - mine;
    if (mine == 0) {
      final pairPicked = Resource.values.any((r) => _picked[r] == 2);
      if (pile > 0 && !pairPicked && _picked.total < 3) {
        _picked = _picked.plus(resource, 1);
      }
    } else if (mine == 1 && others == 0 && pile >= takeTwoMinimumPile) {
      _picked = _picked.plus(resource, 1);
    } else {
      _picked = _picked.plus(resource, -mine);
    }
    notifyListeners();
  }

  /// Puts one staged token of [resource] back on its pile.
  void putBack(Resource resource) {
    if (_picked[resource] == 0) return;
    _picked = _picked.plus(resource, -1);
    notifyListeners();
  }

  /// Moves a card to the staging area, in place of whatever was there.
  void stage(StagedCard card) {
    if (_state.phase != Phase.action) return;
    final there = switch (card) {
      StagedFromMarket(:final tier, :final slot) =>
        _state.market[tier - 1][slot] != null,
      StagedFromDeck(:final tier) => _state.decks[tier - 1].isNotEmpty,
      StagedFromReserve(:final index) => index < player.reserved.length,
    };
    if (!there) return;
    _picked = Counts.zero;
    _card = card;
    notifyListeners();
  }

  /// Turns the current player's reserved cards face up, or down again.
  ///
  /// They also go down by themselves when a move is made. The screen may
  /// never hear of the finger being lifted after that, and the cards must
  /// not be found face up when the player's next turn comes.
  void reveal(bool faceUp) {
    if (_revealing == faceUp) return;
    _revealing = faceUp;
    notifyListeners();
  }

  /// Empties the staging area: everything goes back where it came from.
  void clearStage() {
    if (isStageEmpty) return;
    _picked = Counts.zero;
    _card = null;
    notifyListeners();
  }

  /// Makes a move. The move must be legal.
  void play(Move move) {
    _state = rules.apply(_state, move);
    _picked = Counts.zero;
    _card = null;
    _revealing = false;
    onMove?.call(_state);
    notifyListeners();
  }
}
