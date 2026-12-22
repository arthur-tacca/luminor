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

/// The card in the staging area of [player], the player to move.
class OnStage extends Place {
  const OnStage(this.player, {required this.faceUp, this.withWild = false});

  final int player;
  final bool faceUp;

  /// Whether a wild token lies there with it, which it makes room for.
  final bool withWild;

  @override
  List<Object?> get parts => [player, faceUp, withWild];
}

/// A patron tile on the table, in the line of patrons.
class InLine extends Place {
  const InLine(this.index);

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

/// A token in the staging area of [player]: number [index] of its kind
/// there. Where it lies depends on the others staged with it, so they are
/// part of the place: when a token joins or leaves, the others move to make
/// room.
class AmongStaged extends Place {
  const AmongStaged(this.player, this.kind, this.index, {required this.all});

  final int player;
  final int kind;
  final int index;

  /// All the tokens in the staging area.
  final Tokens all;

  @override
  List<Object?> get parts => [player, kind, index, all];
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
/// Staging moves pieces without changing the game. Only what is being
/// acquired is staged: tokens picked from the supply, or a card. With a card
/// that can only be reserved lies the wild token that comes with it, if any
/// is left. What a card costs stays in the hand until it is bought.
class Arrangement {
  Arrangement({
    required this.data,
    required this.state,
    this.stagedCard,
    this.stagedFaceUp = true,
    this.staged = Tokens.none,
  });

  factory Arrangement.of(GameController game) {
    final card = game.stagedCard;
    return Arrangement(
      data: game.rules.data,
      state: game.state,
      stagedCard: game.stagedCardId,
      // The top of a deck is unseen, and so is a reserved card that cannot
      // be bought after all: staging it must not show it to everyone for
      // nothing.
      stagedFaceUp:
          card is StagedFromMarket ||
          (card is StagedFromReserve && game.buyMove != null),
      staged: Tokens(game.picked, game.stagesWild ? 1 : 0),
    );
  }

  final GameData data;
  final GameState state;

  /// The id of the card in the staging area, if there is one.
  final int? stagedCard;
  final bool stagedFaceUp;

  /// The tokens in the staging area. They have left the supply for it.
  final Tokens staged;

  /// The tokens lying in the supply piles.
  Tokens get supply => state.supply - staged;

  /// Where the staged card is: with the player to move.
  Place get _onStage =>
      OnStage(state.current, faceUp: stagedFaceUp, withWild: staged.wild > 0);

  /// Where staged token number [index] of its [kind] is.
  Place stagedPlace(int kind, int index) =>
      AmongStaged(state.current, kind, index, all: staged);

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
    if (staged != null) cards[staged] = _onStage;
    return cards;
  }

  /// Where a card is. A card inside a deck counts as on top of it.
  Place? placeOf(int card) {
    if (card == stagedCard) return _onStage;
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

  /// Every patron in the game, in the order of their places on the table.
  /// A patron keeps its place when others are taken.
  List<int> get patronLine =>
      [...state.patrons, for (final player in state.players) ...player.patrons]
        ..sort();

  /// Where a patron is.
  Place? patronPlace(int patron) {
    if (state.patrons.contains(patron)) {
      return InLine(patronLine.indexOf(patron));
    }
    for (var player = 0; player < state.players.length; player++) {
      if (state.players[player].patrons.contains(patron)) {
        return HeldPatrons(player);
      }
    }
    return null;
  }
}
