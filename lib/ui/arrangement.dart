import '../game/game.dart';
import 'game_controller.dart';

/// The kinds of token: the five resources in their order, then the wild.
const int tokenKinds = 6;
const int wildKind = 5;

/// How many tokens of one kind there are among [tokens].
int tokensOfKind(Tokens tokens, int kind) =>
    kind == wildKind ? tokens.wild : tokens.colours[Resource.values[kind]];

/// The kinds of loose piece.
enum PieceType { card, token, patron }

/// Somewhere a piece can be. Two places are equal when a piece in one would
/// be drawn exactly like a piece in the other.
sealed class Place {
  const Place();

  /// What tells this place from the others of its kind.
  List<Object?> get parts;

  @override
  bool operator ==(Object other) {
    if (other is! Place || other.runtimeType != runtimeType) return false;
    final mine = parts;
    final theirs = other.parts;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(runtimeType, Object.hashAll(parts));

  @override
  String toString() => '$runtimeType(${parts.join(', ')})';
}

/// A card on top of the deck of [tier], which is [height] cards high with it.
class OnDeck extends Place {
  const OnDeck(this.tier, this.height);

  final int tier;
  final int height;

  @override
  List<Object?> get parts => [tier, height];
}

/// A card face up in the market.
class InMarket extends Place {
  const InMarket(this.tier, this.slot);

  final int tier;
  final int slot;

  @override
  List<Object?> get parts => [tier, slot];
}

/// The card in the staging area.
class OnMat extends Place {
  const OnMat({required this.faceUp});

  final bool faceUp;

  @override
  List<Object?> get parts => [faceUp];
}

/// A patron tile in the row of patrons.
class InRow extends Place {
  const InRow(this.index);

  final int index;

  @override
  List<Object?> get parts => [index];
}

/// A token in a supply pile. Level 0 lies on the table.
class InPile extends Place {
  const InPile(this.kind, this.level);

  final int kind;
  final int level;

  @override
  List<Object?> get parts => [kind, level];
}

/// A token in the staging area: number [index] of its kind there. Where it
/// lies depends on everything else that is staged, so that is part of the
/// place: when a token joins or leaves, the others move to make room.
class AmongStaged extends Place {
  const AmongStaged(
    this.kind,
    this.index, {
    required this.all,
    required this.withCard,
  });

  final int kind;
  final int index;

  /// All the tokens in the staging area.
  final Tokens all;

  /// Whether a card is staged with them.
  final bool withCard;

  @override
  List<Object?> get parts => [kind, index, all, withCard];
}

/// A place in a player's hand. Hands are drawn as symbols and numbers, so a
/// piece that arrives in one disappears into it.
sealed class InHand extends Place {
  const InHand(this.player);

  final int player;
}

/// With a player's tokens of one kind.
class HeldTokens extends InHand {
  const HeldTokens(super.player, this.kind);

  final int kind;

  @override
  List<Object?> get parts => [player, kind];
}

/// With the cards a player has bought that give a bonus of [resource].
class HeldCards extends InHand {
  const HeldCards(super.player, this.resource);

  final Resource resource;

  @override
  List<Object?> get parts => [player, resource];
}

/// One of a player's reserved cards.
class HeldReserved extends InHand {
  const HeldReserved(super.player, this.slot);

  final int slot;

  @override
  List<Object?> get parts => [player, slot];
}

/// With a player's patrons.
class HeldPatrons extends InHand {
  const HeldPatrons(super.player);

  @override
  List<Object?> get parts => [player];
}

/// Part of the way from one place to another: where a piece is when it is
/// sent somewhere new before it has arrived.
class Midway extends Place {
  const Midway(this.from, this.to, this.progress);

  final Place from;
  final Place to;

  /// From 0, still at [from], to 1, at [to].
  final double progress;

  @override
  List<Object?> get parts => [from, to, progress];
}

/// Where every piece is: the state of the game, together with what the
/// player to move has put in the staging area.
///
/// Staging moves pieces without changing the game. Tokens picked from the
/// supply lie in the staging area, and so do the tokens that will pay for a
/// staged card, which have left the player's hand for it.
class Arrangement {
  Arrangement({
    required this.data,
    required this.state,
    this.stagedCard,
    this.stagedFaceUp = true,
    this.staged = Tokens.none,
    this.fromHand = Tokens.none,
  });

  factory Arrangement.of(GameController game) {
    final move = game.stagedMove;
    final buying = move is BuyFromMarket || move is BuyReserved;
    final card = game.stagedCard;
    return Arrangement(
      data: game.rules.data,
      state: game.state,
      stagedCard: game.stagedCardId,
      stagedFaceUp:
          card is StagedFromMarket || (card is StagedFromReserve && buying),
      staged: game.stagedTokens,
      fromHand: buying ? game.stagedTokens : Tokens.none,
    );
  }

  final GameData data;
  final GameState state;

  /// The id of the card in the staging area, if there is one.
  final int? stagedCard;
  final bool stagedFaceUp;

  /// The tokens in the staging area.
  final Tokens staged;

  /// Those of [staged] that came out of the hand of the player to move. The
  /// rest came from the supply.
  final Tokens fromHand;

  /// The tokens lying in the supply piles.
  Tokens get supply => state.supply - (staged - fromHand);

  /// The tokens in a player's hand.
  Tokens held(int player) => player == state.current
      ? state.players[player].tokens - fromHand
      : state.players[player].tokens;

  /// How many cards lie in the deck of [tier].
  int deckHeight(int tier) {
    final deck = state.decks[tier - 1];
    final topIsStaged = deck.isNotEmpty && deck.last == stagedCard;
    return deck.length - (topIsStaged ? 1 : 0);
  }

  /// The cards that lie loose on the table, in the market or the staging
  /// area, and where.
  Map<int, Place> get looseCards {
    final cards = <int, Place>{};
    for (var tier = 1; tier <= state.market.length; tier++) {
      final row = state.market[tier - 1];
      for (var slot = 0; slot < row.length; slot++) {
        final id = row[slot];
        if (id != null && id != stagedCard) cards[id] = InMarket(tier, slot);
      }
    }
    final staged = stagedCard;
    if (staged != null) cards[staged] = OnMat(faceUp: stagedFaceUp);
    return cards;
  }

  /// Where a card is. A card inside a deck counts as on top of it.
  Place? placeOf(int card) {
    if (card == stagedCard) return OnMat(faceUp: stagedFaceUp);
    for (var tier = 1; tier <= state.market.length; tier++) {
      final slot = state.market[tier - 1].indexOf(card);
      if (slot >= 0) return InMarket(tier, slot);
    }
    for (var player = 0; player < state.players.length; player++) {
      final hand = state.players[player];
      final slot = hand.reserved.indexOf(card);
      if (slot >= 0) return HeldReserved(player, slot);
      if (hand.cards.contains(card)) {
        return HeldCards(player, data.card(card).bonus);
      }
    }
    for (var tier = 1; tier <= state.decks.length; tier++) {
      if (state.decks[tier - 1].contains(card)) {
        return OnDeck(tier, deckHeight(tier));
      }
    }
    return null;
  }

  /// Every patron in the game, in the order of their places in the row. A
  /// patron keeps its place when others are taken.
  List<int> get patronRow =>
      [...state.patrons, for (final player in state.players) ...player.patrons]
        ..sort();

  /// Where a patron is.
  Place? patronPlace(int patron) {
    if (state.patrons.contains(patron)) {
      return InRow(patronRow.indexOf(patron));
    }
    for (var player = 0; player < state.players.length; player++) {
      if (state.players[player].patrons.contains(patron)) {
        return HeldPatrons(player);
      }
    }
    return null;
  }
}
