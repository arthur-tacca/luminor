import 'dart:math';

import '../game/game.dart';
import 'game_controller.dart';

/// The kinds of token: the five resources in their order, then the wild.
const int tokenKinds = 6;
const int wildKind = 5;

/// How many tokens of one kind there are among [tokens].
///
/// This is not to be made a part of what calls it, as the compiler of the
/// Android app would do (that of Dart 3.14.3). It then has the resource looked
/// up before the check for the wild kind, for which there is none, and goes on
/// with whatever lies there instead. A build for Linux crashes on that. No test
/// can tell, as those are compiled in another way.
@pragma('vm:never-inline')
int tokensOfKind(Tokens tokens, int kind) =>
    kind == wildKind ? tokens.wild : tokens.colours[Resource.values[kind]];

/// The lights that a look can have are numbered. The first ones are those in
/// the tokens, by their kinds. After them come the ones on the cards in the
/// market, and then those on cards that are out anywhere else.
const int marketLights = tokenKinds;
const int looseLights = marketLights + tierCount * marketSize;

/// The kinds of loose piece.
enum PieceType { card, token, patron }

/// Somewhere a piece can be. Two places are equal when a piece in one would
/// be drawn exactly like a piece in the other.
sealed class Place {
  const Place();

  /// What tells this place from the others of its kind.
  List<Object?> get parts;

  /// The number of the light on a card here. Two that are next to each other
  /// are never alike in whether it is even, and wherever they can be they are
  /// numbered in their order. Null where a card keeps the light that it had.
  int? get light => null;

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

  /// Along the rows and back again, from the far one on.
  @override
  int get light {
    final row = tierCount - tier;
    final along = row.isEven ? slot : marketSize - 1 - slot;
    return marketLights + row * marketSize + along;
  }
}

/// The card in the staging area of [player], the player to move.
class OnStage extends Place {
  const OnStage(this.player, {required this.faceUp});

  final int player;
  final bool faceUp;

  @override
  List<Object?> get parts => [player, faceUp];
}

/// Held up over the table, face up: number [index] of the [count] reserved
/// cards of somebody that are being looked at.
class OnShow extends Place {
  const OnShow(this.index, this.count);

  final int index;
  final int count;

  @override
  List<Object?> get parts => [index, count];

  @override
  int get light => looseLights + index;
}

/// Off the deck of [tier], which is being looked through. Its cards go one
/// after another into a row of places beside it, each making room for the
/// next, and pile up at the end of the row.
class OffDeck extends Place {
  const OffDeck(this.tier, this.height, this.order, this.passed);

  final int tier;

  /// How high in the deck the card was, and how many have come off before it.
  final int height;
  final int order;

  /// How many places it has gone: 0 while it is still on the deck, 1 when it
  /// is in the first place beside it. In between it is on its way.
  final double passed;

  @override
  List<Object?> get parts => [tier, height, order, passed];

  @override
  int get light => looseLights + order;
}

/// Held up over the table next to the hand of [player], for everyone to see
/// what their points are made of: number [index] of what they have in one
/// [group]. Each tier is a group, of the cards of it that score, and the
/// patrons are the last.
class OnScores extends Place {
  const OnScores(this.player, this.group, this.index, this.spread);

  final int player;
  final int group;
  final int index;

  /// All that is out together with it.
  final ScoreSpread spread;

  @override
  List<Object?> get parts => [player, group, index, spread];

  /// There are hardly ever more than nine in a group.
  @override
  int get light => looseLights + (player * tierCount + group) * 9 + index;
}

/// How much every player has that scores, in each group: how many cards of
/// each tier, and how many patrons. Where one of these pieces is depends on
/// all the others, because the groups of all the players are in line.
class ScoreSpread {
  const ScoreSpread(this.counts);

  /// The group the patrons are in, after those of the tiers.
  static const int patrons = tierCount;
  static const int groups = tierCount + 1;

  /// For each player, how many there are in each group.
  final List<List<int>> counts;

  /// The most that any player has in [group].
  int most(int group) =>
      [for (final player in counts) player[group]].reduce(max);

  @override
  bool operator ==(Object other) =>
      other is ScoreSpread &&
      other.counts.length == counts.length &&
      _all.join(' ') == other._all.join(' ');

  @override
  int get hashCode => Object.hashAll(_all);

  Iterable<int> get _all => counts.expand((player) => player);

  @override
  String toString() => counts.join();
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

/// A token in the staging area of [player], in one of the places there are
/// for the tokens a player takes. Each is a place of its own: a token goes
/// straight to it, and does not move when others come and go.
class AmongStaged extends Place {
  const AmongStaged(this.player, this.index);

  final int player;
  final int index;

  @override
  List<Object?> get parts => [player, index];
}

/// The wild token that comes with the card in the staging area of [player]
/// when it is reserved, next to that card.
class WithStaged extends Place {
  const WithStaged(this.player);

  final int player;

  @override
  List<Object?> get parts => [player];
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

/// One of a player's reserved cards, in the fan they are held in: number
/// [index] of [count]. Where in the fan a card is depends on how many there
/// are.
class HeldReserved extends InHand {
  const HeldReserved(super.player, this.index, this.count);

  final int index;
  final int count;

  @override
  List<Object?> get parts => [player, index, count];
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
/// that is about to be reserved lies the wild token that comes with it, if
/// any is left. What a card costs stays in the hand until it is bought.
///
/// The player to move may also have their reserved cards out, to look at. And
/// everything that scores can be out of all the hands, to see who has how many
/// points for what. When the game is over anyone's reserved cards can be out,
/// and a deck can be looked through.
class Arrangement {
  Arrangement({
    required this.data,
    required this.state,
    this.stagedCard,
    this.stagedFaceUp = true,
    this.stagedTokens = const [],
    this.stagesWild = false,
    this.shown = const [],
    this.openDeck,
    this.offDeck = 0,
    this.scores = false,
  });

  factory Arrangement.of(GameController game) {
    return Arrangement(
      data: game.rules.data,
      state: game.state,
      stagedCard: game.stagedCardId,
      // The top of a deck is unseen, and stays so.
      stagedFaceUp: game.stagedCard is! StagedFromDeck,
      stagedTokens: game.stagedTokens,
      stagesWild: game.stagesWild,
      shown: game.shownCards,
      openDeck: game.showingDeck,
      offDeck: game.offDeck.value,
      scores: game.showingScores,
    );
  }

  final GameData data;
  final GameState state;

  /// The id of the card in the staging area, if there is one.
  final int? stagedCard;
  final bool stagedFaceUp;

  /// The coloured tokens in the staging area, by their places, and null
  /// where there is none; and whether a wild one lies there with the card.
  final List<Resource?> stagedTokens;
  final bool stagesWild;

  /// The reserved cards that are out to be looked at.
  final List<int> shown;

  /// The tier of the deck that is being looked through, if one is, and how
  /// many cards have come off it: not a whole number while one is on its way.
  final int? openDeck;
  final double offDeck;

  /// Whether what scores is out of the hands.
  final bool scores;

  /// All the tokens in the staging area. They have left the supply for it.
  Tokens get staged => Tokens(
    Counts([
      for (final r in Resource.values)
        stagedTokens.where((token) => token == r).length,
    ]),
    stagesWild ? 1 : 0,
  );

  /// The tokens lying in the supply piles.
  Tokens get supply => state.supply - staged;

  /// Where the staged card is: with the player to move.
  Place get _onStage => OnStage(state.current, faceUp: stagedFaceUp);

  /// Where the staged tokens of one [kind] are.
  List<Place> stagedPlaces(int kind) => [
    if (kind == wildKind) ...[
      if (stagesWild) WithStaged(state.current),
    ] else
      for (var index = 0; index < stagedTokens.length; index++)
        if (stagedTokens[index]?.index == kind)
          AmongStaged(state.current, index),
  ];

  /// How many cards lie in the deck of [tier]: all but a top one that is
  /// staged, and those that have come off it to be looked at.
  int deckHeight(int tier) =>
      state.decks[tier - 1].where((id) => id != stagedCard).length -
      (tier == openDeck ? offDeck.ceil() : 0);

  /// Where a card of the deck of [tier] is that was [height] high in it.
  Place _inDeck(int tier, int height) {
    final order = state.decks[tier - 1].length - height;
    return tier == openDeck && order < offDeck
        ? OffDeck(tier, height, order, offDeck - order)
        : OnDeck(tier, height);
  }

  /// What each player has that scores, in groups: the cards of each tier,
  /// tier 1 first, and then the patrons, all by their ids. In a group the
  /// ones with the most points come first.
  late final List<List<List<int>>> scoring = [
    for (final player in state.players)
      [
        for (var tier = 1; tier <= tierCount; tier++)
          _best([
            for (final id in player.cards)
              if (data.card(id).tier == tier) id,
          ], (id) => data.card(id).points),
        _best(player.patrons, (id) => data.patron(id).points),
      ],
  ];

  /// Those of [ids] that are worth any points, the most first.
  static List<int> _best(List<int> ids, int Function(int id) points) =>
      ids.where((id) => points(id) > 0).toList()..sort((a, b) {
        final order = points(b).compareTo(points(a));
        return order != 0 ? order : a.compareTo(b);
      });

  /// Where everything in some of those groups is while it is out.
  Map<int, Place> _outOf(Iterable<int> groups) {
    if (!scores) return const {};
    final spread = ScoreSpread([
      for (final player in scoring) [for (final group in player) group.length],
    ]);
    return {
      for (var player = 0; player < scoring.length; player++)
        for (final group in groups)
          for (final (index, id) in scoring[player][group].indexed)
            id: OnScores(player, group, index, spread),
    };
  }

  /// The cards that are out because they score, and where.
  late final Map<int, Place> _scoringCards = _outOf(
    Iterable.generate(tierCount),
  );
  late final Map<int, Place> _scoringPatrons = _outOf(const [
    ScoreSpread.patrons,
  ]);

  /// The cards that are loose, and where: in the market, in the staging area,
  /// or out of a hand or a deck to be looked at.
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
    for (var index = 0; index < shown.length; index++) {
      cards[shown[index]] = OnShow(index, shown.length);
    }
    if (openDeck case final tier?) {
      final deck = state.decks[tier - 1];
      for (var height = deck.length; height > deckHeight(tier); height--) {
        cards[deck[height - 1]] = _inDeck(tier, height);
      }
    }
    return cards..addAll(_scoringCards);
  }

  /// The reserved cards that a player has in their hand: all of theirs but
  /// those that are staged or out to be looked at.
  List<int> fanOf(int player) => [
    for (final id in state.players[player].reserved)
      if (id != stagedCard && !shown.contains(id)) id,
  ];

  /// Where a card is. One inside a deck is as high in it as there are cards
  /// up to it.
  Place? placeOf(int card) {
    if (card == stagedCard) return _onStage;
    if (shown.contains(card)) return OnShow(shown.indexOf(card), shown.length);
    if (_scoringCards[card] case final out?) return out;
    for (var tier = 1; tier <= state.market.length; tier++) {
      final slot = state.market[tier - 1].indexOf(card);
      if (slot >= 0) return InMarket(tier, slot);
    }
    for (var player = 0; player < state.players.length; player++) {
      final hand = state.players[player];
      if (hand.reserved.contains(card)) {
        final fan = fanOf(player);
        return HeldReserved(player, fan.indexOf(card), fan.length);
      }
      if (hand.cards.contains(card)) {
        return HeldCards(player, data.card(card).bonus);
      }
    }
    for (var tier = 1; tier <= state.decks.length; tier++) {
      final below = state.decks[tier - 1].indexOf(card);
      if (below >= 0) return _inDeck(tier, below + 1);
    }
    return null;
  }

  /// Every patron in the game, in the order of their places on the table.
  /// A patron keeps its place when others are taken.
  List<int> get patronLine =>
      [...state.patrons, for (final player in state.players) ...player.patrons]
        ..sort();

  /// The patrons that are loose, and where: on the table, or out of a hand
  /// to be looked at.
  Map<int, Place> get loosePatrons {
    final line = patronLine;
    return {
      for (final id in state.patrons) id: InLine(line.indexOf(id)),
      ..._scoringPatrons,
    };
  }

  /// Where a patron is.
  Place? patronPlace(int patron) {
    if (_scoringPatrons[patron] case final out?) return out;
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
