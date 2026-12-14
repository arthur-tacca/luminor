import 'resource.dart';

/// Something a player does. `Rules.apply` turns a state and a move into the
/// next state.
sealed class Move {
  const Move();
}

/// Take coloured tokens from the supply: one each of up to three resources,
/// or two of one resource.
class TakeTokens extends Move {
  const TakeTokens(this.tokens);

  final Counts tokens;
}

/// Set aside a face-up card from the market.
class ReserveFromMarket extends Move {
  const ReserveFromMarket(this.tier, this.slot);

  final int tier;
  final int slot;
}

/// Set aside the top card of a deck, unseen.
class ReserveFromDeck extends Move {
  const ReserveFromDeck(this.tier);

  final int tier;
}

/// Buy a face-up card from the market.
class BuyFromMarket extends Move {
  const BuyFromMarket(this.tier, this.slot);

  final int tier;
  final int slot;
}

/// Buy one of the current player's own reserved cards, by its position among
/// them.
class BuyReserved extends Move {
  const BuyReserved(this.index);

  final int index;
}

/// Hand tokens back to the supply to get down to the limit.
class ReturnTokens extends Move {
  const ReturnTokens(this.tokens);

  final Tokens tokens;
}

/// Pick which of several qualifying patrons to receive.
class ChoosePatron extends Move {
  const ChoosePatron(this.patronId);

  final int patronId;
}

/// Skip the turn. Only allowed when no other action is possible.
class Pass extends Move {
  const Pass();
}
