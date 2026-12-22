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
///
/// The last turn can be taken back, and only the last: the game is then as
/// it was when that turn began, and nothing more can be taken back until a
/// move has been made again. A turn is the player's action, together with
/// the tokens they hand back and the patron they choose because of it.
class GameController extends ChangeNotifier {
  GameController(this.rules, GameState state, {this._before, this.onChange})
    : _state = state;

  final Rules rules;

  /// Called after every move, and after a turn is taken back, with the game
  /// as it now stands and how it stood before the last turn, if that can be
  /// taken back: so that both can be kept.
  final void Function(GameState state, GameState? before)? onChange;

  GameState _state;

  /// How the game stood when the last turn began, while that turn can be
  /// taken back.
  GameState? _before;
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

  /// Whether reserving a card now brings a wild token with it. It does for
  /// as long as any are left.
  bool get reservingBringsWild => _state.supply.wild > 0;

  /// Whether that token is staged together with the card. It is when
  /// reserving is all that can be done with the card, and so what is about
  /// to happen. A card that can be bought as well lies there by itself.
  bool get stagesWild =>
      buyMove == null && reserveMove != null && reservingBringsWild;

  /// Whether the current player can do nothing on this turn but pass.
  bool get mustPass =>
      _state.phase == Phase.action && !rules.hasAnyAction(_state);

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

  /// Whether there is a turn to take back.
  bool get canUndo => _before != null;

  /// Makes a move. The move must be legal.
  void play(Move move) {
    // An action begins a turn. What the rules then ask for, tokens handed
    // back or a patron chosen, is part of the same turn.
    if (_state.phase == Phase.action) _before = _state;
    _state = rules.apply(_state, move);
    _changed();
  }

  /// Takes the last turn back. The game is as it was when that turn began,
  /// and the same player is to move.
  void undo() {
    final before = _before;
    if (before == null) return;
    _state = before;
    _before = null;
    _changed();
  }

  /// Clears away what the player was doing, which a move or a turn taken
  /// back puts an end to, and tells whoever keeps the game.
  void _changed() {
    _picked = Counts.zero;
    _card = null;
    _revealing = false;
    onChange?.call(_state, _before);
    notifyListeners();
  }
}
