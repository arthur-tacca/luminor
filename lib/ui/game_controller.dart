import 'dart:math';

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
/// to do with them: take the tokens, or buy or reserve the card. For a card
/// that could be either bought or reserved, the player says which it is to
/// be before making the move.
///
/// Whether the player is looking at their reserved cards is kept here too,
/// because it has to end with the move, like everything else here. So is
/// whether what everyone's points are made of is on show. That can be looked
/// at when the game is over as well, and then there are no secrets left: so
/// can anyone's reserved cards, and what is still in the decks.
///
/// A move that would leave the player with too many tokens is not made until
/// they have said which to hand back. Until then it can be given up: the game
/// is as it was, and what was staged is staged still.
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

  /// How the game would stand after the move the player is making, while
  /// that waits for them to hand tokens back.
  GameState? _halfway;
  List<Resource?> _tokens = _noTokens;
  StagedCard? _card;
  bool _wouldReserve = false;

  // What is out to be looked at, of which there is one thing at the most:
  // the reserved cards of a player, by their number, the deck of a tier, or
  // the scores.
  int? _reservedOf;
  int? _deck;
  bool _showingScores = false;

  static final List<Resource?> _noTokens = List.unmodifiable(
    List<Resource?>.filled(takeLimit, null),
  );

  GameState get state => _state;
  PlayerState get player => _state.currentPlayer;

  /// How the game stands with the player to move holding too many tokens, if
  /// they have to hand some back. The move that brings them the tokens is
  /// not made yet, and [state] is still how it stood before that.
  ///
  /// A game kept by an earlier version may have been left in the middle of
  /// this, with the move made already.
  GameState? get handingBack =>
      _halfway ?? (_state.phase == Phase.returnTokens ? _state : null);

  /// Whether that move can still be given up.
  bool get canCancelHandBack => _halfway != null;

  /// Whether anything can be staged now, or the player to move get their
  /// reserved cards out.
  bool get canStage => _state.phase == Phase.action && _halfway == null;

  /// Whose reserved cards are out to be looked at, if anyone's: those of the
  /// player to move, or of any player once the game is over.
  int? get reservedOf => _reservedOf;
  bool get showingReserved => _reservedOf != null;

  /// The tier of the deck that is being looked through, if one is.
  int? get showingDeck => _deck;

  /// How many cards have come off that deck: not a whole number while a
  /// finger holds one on its way. It changes with every movement of the
  /// finger, and has listeners of its own for that: nothing else changes with
  /// it.
  final ValueNotifier<double> offDeck = ValueNotifier(0);

  /// Whether the cards and patrons that score are out of all the hands, to
  /// see what everyone has their points from.
  bool get showingScores => _showingScores;

  /// Whether anything at all is out to be looked at.
  bool get isLooking => showingReserved || _deck != null || _showingScores;

  /// Which of that player's reserved cards are out, by position: all of them
  /// but one that is staged.
  List<int> get shownReserved => switch (_reservedOf) {
    null => const [],
    final player => _unstagedReserved(player),
  };

  List<int> _unstagedReserved(int player) {
    final card = _card;
    final staged = player == _state.current && card is StagedFromReserve
        ? card.index
        : null;
    return [
      for (var i = 0; i < _state.players[player].reserved.length; i++)
        if (i != staged) i,
    ];
  }

  /// The same cards by their ids.
  List<int> get shownCards => [
    if (_reservedOf case final player?)
      for (final i in shownReserved) _state.players[player].reserved[i],
  ];

  /// The coloured tokens staged from the supply, each in the place where it
  /// was put, and null where there is none. A token keeps its place for as
  /// long as it is staged, whatever joins it or leaves.
  List<Resource?> get stagedTokens => _tokens;

  /// How many of each there are.
  Counts get picked => Counts([
    for (final r in Resource.values)
      _tokens.where((token) => token == r).length,
  ]);

  /// The card staged, if any. Tokens and a card are never staged together.
  StagedCard? get stagedCard => _card;

  bool get isStageEmpty => picked.isZero && _card == null;

  /// The id of the staged card.
  int? get stagedCardId => switch (_card) {
    null => null,
    StagedFromMarket(:final tier, :final slot) => _state.market[tier - 1][slot],
    StagedFromDeck(:final tier) => _state.decks[tier - 1].last,
    StagedFromReserve(:final index) => player.reserved[index],
  };

  /// Taking the staged tokens, or null while they are not ones that may be
  /// taken together.
  Move? get takeMove => _card == null ? _ifAllowed(TakeTokens(picked)) : null;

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

  /// Whether the staged card is about to be reserved, rather than bought. It
  /// is when that is all that can be done with it, and otherwise when the
  /// player has said so with [reserveInstead].
  bool get reserving =>
      reserveMove != null && (_wouldReserve || buyMove == null);

  /// Whether the wild token that comes with reserving is staged together
  /// with the card. There may be none left to come with it.
  bool get stagesWild => reserving && _state.supply.wild > 0;

  /// Whether the current player can do nothing on this turn but pass.
  bool get mustPass =>
      _state.phase == Phase.action && !rules.hasAnyAction(_state);

  /// Whether another token can be picked from a pile: a third at the most,
  /// all of them different, or a second of the only one picked if the pile
  /// is high enough for that. A staged card would go back.
  bool canPick(Resource resource) {
    if (!canStage) return false;
    final pile = _state.supply.colours[resource];
    final mine = picked[resource];
    final all = picked.total;
    if (mine > 0) {
      return mine == 1 && all == 1 && pile >= takeTwoMinimumPile;
    }
    final pairPicked = Resource.values.any((r) => picked[r] > 1);
    return pile > 0 && all < takeLimit && !pairPicked;
  }

  /// Picks a token from a pile. It goes to the first place that is free, and
  /// stays there. Does nothing when no more can be picked from that pile.
  void pick(Resource resource) {
    if (!canPick(resource)) return;
    _card = null;
    _wouldReserve = false;
    _setToken(_tokens.indexOf(null), resource);
  }

  /// Puts the token staged in [place] back on its pile.
  void putBack(int place) {
    if (_tokens[place] != null) _setToken(place, null);
  }

  void _setToken(int place, Resource? resource) {
    _tokens = List.unmodifiable([..._tokens]..[place] = resource);
    notifyListeners();
  }

  /// Moves a card to the staging area, in place of whatever was there.
  void stage(StagedCard card) {
    if (!canStage) return;
    final there = switch (card) {
      StagedFromMarket(:final tier, :final slot) =>
        _state.market[tier - 1][slot] != null,
      StagedFromDeck(:final tier) => _state.decks[tier - 1].isNotEmpty,
      StagedFromReserve(:final index) => index < player.reserved.length,
    };
    if (!there) return;
    _empty();
    _card = card;
    notifyListeners();
  }

  /// Says whether the staged card is to be reserved rather than bought,
  /// where it could be either. It is the move that is changed by this: it is
  /// still to be made.
  void reserveInstead(bool reserve) {
    if (_wouldReserve == reserve || buyMove == null || reserveMove == null) {
      return;
    }
    _wouldReserve = reserve;
    notifyListeners();
  }

  /// Whether that player has reserved cards that can be got out now. Only the
  /// player to move can look at theirs, until the game is over.
  bool canShowReserved(int player) =>
      (_state.isOver || (canStage && player == _state.current)) &&
      _unstagedReserved(player).isNotEmpty;

  /// Gets the reserved cards of a player out to be looked at. What is staged
  /// stays there meanwhile. They go away by themselves when one of them is
  /// staged.
  void showReserved(int player) {
    if (canShowReserved(player)) _look(reservedOf: player);
  }

  /// Whether the cards still in the deck of [tier] can be looked at: once the
  /// game is over, if there are any.
  bool canShowDeck(int tier) =>
      _state.isOver && _state.decks[tier - 1].isNotEmpty;

  /// Begins to look through that deck, with that many of its cards off it, or
  /// all of them if there are no more.
  void showDeck(int tier, {required int cards}) {
    if (!canShowDeck(tier)) return;
    offDeck.value = min(cards, _state.decks[tier - 1].length).toDouble();
    _look(deck: tier);
  }

  /// Gets what scores out of all the hands to be looked at. It can be done at
  /// any time but in the middle of a turn, while the player has something to
  /// choose.
  void showScores() {
    if (canStage || _state.isOver) _look(scores: true);
  }

  /// Puts whatever is out to be looked at back where it came from. Nothing of
  /// the game has changed with that, nor what is staged.
  void putAway() {
    if (isLooking) _look();
  }

  void _look({int? reservedOf, int? deck, bool scores = false}) {
    _reservedOf = reservedOf;
    _deck = deck;
    _showingScores = scores;
    notifyListeners();
  }

  /// Empties the staging area: everything goes back where it came from.
  void clearStage() {
    if (isStageEmpty) return;
    _empty();
    notifyListeners();
  }

  void _empty() {
    _tokens = _noTokens;
    _card = null;
    _wouldReserve = false;
    _reservedOf = null;
    _deck = null;
    _showingScores = false;
  }

  /// Whether there is a turn to take back.
  bool get canUndo => _before != null;

  /// Whether it was the last turn that began the final round.
  bool get lastTurnBeganFinalRound =>
      _state.finalRound && _before?.finalRound == false;

  /// Makes a move. The move must be legal.
  ///
  /// One after which tokens have to be handed back is only begun by this. It
  /// is made, all at once, when that has been played as well.
  void play(Move move) {
    final next = rules.apply(_halfway ?? _state, move);
    if (_state.phase == Phase.action && next.phase == Phase.returnTokens) {
      _halfway = next;
      notifyListeners();
      return;
    }
    // An action begins a turn. What the rules then ask for, tokens handed
    // back or a patron chosen, is part of the same turn.
    if (_state.phase == Phase.action) _before = _state;
    _state = next;
    _changed();
  }

  /// Gives up a move that waits for tokens to be handed back. It has not
  /// been made, and everything staged for it still is.
  void cancelHandBack() {
    if (_halfway == null) return;
    _halfway = null;
    notifyListeners();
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

  @override
  void dispose() {
    offDeck.dispose();
    super.dispose();
  }

  /// Clears away what the player was doing, which a move or a turn taken
  /// back puts an end to, and tells whoever keeps the game.
  void _changed() {
    _halfway = null;
    _empty();
    onChange?.call(_state, _before);
    notifyListeners();
  }
}
