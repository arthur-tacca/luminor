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
/// card that was tapped, wait in the staging area until the player confirms.
/// What a staged card will do is decided for the player: it is bought if
/// they can afford it, and reserved if they cannot.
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

  /// The move that confirming would make, or null while what is staged is
  /// not a complete, legal move.
  Move? get stagedMove {
    if (_state.phase != Phase.action) return null;
    final id = stagedCardId;
    final affordable =
        id != null && rules.payment(player, rules.data.card(id)) != null;
    final room = rules.hasRoomToReserve(_state);
    return switch (_card) {
      null => rules.mayTake(_state, _picked) ? TakeTokens(_picked) : null,
      StagedFromMarket(:final tier, :final slot) =>
        affordable
            ? BuyFromMarket(tier, slot)
            : (room ? ReserveFromMarket(tier, slot) : null),
      StagedFromDeck(:final tier) => room ? ReserveFromDeck(tier) : null,
      StagedFromReserve(:final index) => affordable ? BuyReserved(index) : null,
    };
  }

  /// Why the staged card can be neither bought nor reserved, for telling the
  /// player. Null when there is no such problem.
  String? get stagedProblem {
    final card = _card;
    if (card == null || stagedMove != null) return null;
    return switch (card) {
      // Too dear to buy, and three cards are already reserved.
      StagedFromMarket() => 'Cannot buy or reserve',
      StagedFromDeck() => 'No room to reserve',
      StagedFromReserve() => 'Cannot afford',
    };
  }

  /// The tokens that go with the staged move: those picked, the wild token
  /// that comes with reserving, or the price of the card being bought.
  Tokens get stagedTokens => switch (stagedMove) {
    TakeTokens() || null => Tokens(_picked),
    ReserveFromMarket() ||
    ReserveFromDeck() => Tokens(Counts.zero, _state.supply.wild > 0 ? 1 : 0),
    BuyFromMarket() ||
    BuyReserved() => rules.payment(player, rules.data.card(stagedCardId!))!,
    _ => Tokens.none,
  };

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

  /// Makes the staged move, if there is a complete one.
  void confirmStage() {
    final move = stagedMove;
    if (move != null) play(move);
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
