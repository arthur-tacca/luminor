import 'dart:math';

import 'package:flutter/foundation.dart';

import 'arrangement.dart';

/// A piece drawn on the table: a card, a token or a patron tile.
///
/// It lies in a place, or is on its way from one place to another.
class Sprite {
  Sprite._(this.serial, this.type, this.id, Place place)
    : from = place,
      _to = place,
      light = place.light;

  /// Tells this sprite from every other, for as long as the game is shown.
  final int serial;
  final PieceType type;

  /// The id of the card or patron, or the kind of token.
  final int id;

  Place from;

  Place get to => _to;
  Place _to;
  set to(Place to) {
    _to = to;
    light = to.light ?? light;
  }

  /// The number of the light on a card: that of the last place that had one.
  /// So it does not flicker when the card is staged or goes into a hand.
  int? light;

  /// When it sets off and when it arrives, by the clock of [Motion].
  Duration begin = Duration.zero;
  Duration end = Duration.zero;

  /// True for a piece that is gone once it arrives: one that a hand takes
  /// in, or a card going back on its deck.
  bool leaving = false;

  /// True for a piece moved by a move of the game, rather than by staging.
  bool resolving = false;

  /// True for a piece on its way back into a hand that has counted it all
  /// along: it was only out for everyone to see what it scores.
  bool counted = false;

  /// Whether it has yet to set off.
  bool isWaiting(Duration now) => now < begin;

  /// Whether it has yet to arrive.
  bool isTravelling(Duration now) => now < end;

  /// How far it has got, from 0 to 1.
  double progress(Duration now) {
    if (now >= end) return 1;
    if (now <= begin) return 0;
    return (now - begin).inMicroseconds / (end - begin).inMicroseconds;
  }

  /// Where it is.
  Place placeAt(Duration now) {
    if (now >= end) return to;
    if (now <= begin) return from;
    return Midway(from, to, progress(now));
  }

  @override
  String toString() => '${type.name} $id: $from -> $to';
}

/// Moves the pieces when the arrangement changes.
///
/// It is shown each new [Arrangement] in turn. Whatever is somewhere else
/// than before is sent on its way: a token from its pile to the staging
/// area, a card from there to the hand that bought it, what it cost from
/// that hand to the supply. Nothing here knows about the screen. Sprites
/// travel between places, and the layout says where on the screen a place
/// is. All that it is asked here is how far it is from one to another.
///
/// Hands are drawn as numbers, and a number has to change when the piece
/// lands, not when it sets off. [arriving] and [settingOff] say how many
/// pieces are still to come or still to go.
class Motion extends ChangeNotifier {
  Motion(this._wayBetween);

  /// How far it is for a piece from one place to another, where 1 is right
  /// across the screen.
  final double Function(PieceType type, Place from, Place to) _wayBetween;

  /// How long a token or a card is on its way when a move is made: the first if
  /// it hardly went anywhere, the second right across the screen, and in between
  /// for anything in between. Were it always the same, a token that crosses the
  /// whole table would look much quicker than a card that only goes from the
  /// staging area into the hand next to it.
  static const Duration nearFlight = Duration(milliseconds: 600);
  static const Duration farFlight = Duration(milliseconds: 1150);

  /// How long after one another several tokens set off.
  static const Duration tokenStagger = Duration(milliseconds: 100);

  /// How much of all that time it takes to the staging area and back while a
  /// move is only being put together.
  static const double staging = 0.5;

  /// How long a reserved card takes when it comes out of the hand to be looked
  /// at, and back again. However far it is, all of them get there together.
  static const Duration peekFlight = Duration(milliseconds: 380);

  /// The same for all else that is only looked at: what there are points for,
  /// and the cards of a deck once the game is over.
  static const Duration showFlight = Duration(milliseconds: 760);

  /// A new card is dealt once the card it replaces is on its way.
  static const Duration dealDelay = Duration(milliseconds: 560);
  static const Duration dealStagger = Duration(milliseconds: 160);
  static const Duration dealFlight = Duration(milliseconds: 880);

  /// Cards that were looked at go back on their deck one after another, but
  /// however many there are the last sets off after this.
  static const Duration deckSpread = Duration(milliseconds: 640);

  /// A patron leaves once the card that won it has landed.
  static const Duration patronDelay = Duration(milliseconds: 840);
  static const Duration patronFlight = Duration(milliseconds: 1040);

  /// Holders of tokens other than the players, who are numbered from 0.
  static const int _supply = -1;
  static const int _stage = -2;

  final _Ticks _ticks = _Ticks();

  /// Tells its listeners every time the clock moves on, or cards are moved
  /// along by a finger, so that those pieces can be redrawn. The motion itself
  /// only tells its own listeners when something sets off, arrives or is sent
  /// somewhere.
  Listenable get ticks => _ticks;

  Arrangement? _shown;
  Duration _now = Duration.zero;
  int _serial = 0;
  int _turn = 0;

  final Map<int, Sprite> _cards = {};
  final Map<int, Sprite> _patrons = {};
  final List<List<Sprite>> _piles = [for (var i = 0; i < tokenKinds; i++) []];
  final List<List<Sprite>> _staged = [for (var i = 0; i < tokenKinds; i++) []];
  final List<Sprite> _leaving = [];

  Duration get now => _now;

  /// Every sprite there is, moving or not.
  Iterable<Sprite> get sprites sync* {
    yield* _patrons.values;
    yield* _cards.values;
    for (final pile in _piles) {
      yield* pile;
    }
    for (final tokens in _staged) {
      yield* tokens;
    }
    yield* _leaving;
  }

  /// Whether anything has yet to arrive.
  bool get isMoving => sprites.any((sprite) => sprite.isTravelling(_now));

  /// Whether a move of the game is still being carried out on the table.
  bool get isResolving =>
      sprites.any((sprite) => sprite.resolving && sprite.isTravelling(_now));

  /// The player marked as the one to move. The mark passes on only when the
  /// last move has been carried out.
  int get turn => _turn;

  /// How many pieces are on their way into [hand] that it is yet to count.
  int arriving(InHand hand) =>
      _leaving.where((sprite) => sprite.to == hand && !sprite.counted).length;

  /// The pieces on their way into the hand of [player] that it is yet to
  /// count.
  Iterable<Sprite> arrivingFor(int player) => _leaving.where((sprite) {
    final to = sprite.to;
    return to is InHand && to.player == player && !sprite.counted;
  });

  /// How many pieces have left [hand] for somewhere else, but have not set
  /// off yet.
  int settingOff(InHand hand) => sprites
      .where((sprite) => sprite.from == hand && sprite.isWaiting(_now))
      .length;

  /// How many tokens of one kind lie in their supply pile. One on its way
  /// there is not counted until it lands.
  int lyingInPile(int kind) =>
      _piles[kind].where((token) => !token.isTravelling(_now)).length;

  /// The wild tokens, and whether any of them is on its way.
  Iterable<Sprite> get _wild => sprites.where(
    (sprite) => sprite.type == PieceType.token && sprite.id == wildKind,
  );
  bool get movesWild => _wild.any((sprite) => sprite.isTravelling(_now));

  /// How far open a wild token is, from 0 to 1, in a look where they can be shut. No
  /// more than one of them is ever open: the one that is staged, or else the one that
  /// would be taken next. When it is another one's turn, as they are on their way,
  /// the first shuts, and then the other one opens.
  double openness(Sprite token) {
    final wild = _wild.toList();
    final moving = wild.where((sprite) => sprite.isTravelling(_now));
    final will = identical(_toOpen(wild, (sprite) => sprite.to), token);
    if (moving.isEmpty) return will ? 1 : 0;
    Place before(Sprite sprite) {
      if (!sprite.isTravelling(_now)) return sprite.to;
      var place = sprite.from;
      while (place is Midway) {
        place = place.from;
      }
      return place;
    }

    final was = identical(_toOpen(wild, before), token);
    if (was == will) return will ? 1 : 0;
    final begin = moving.map((sprite) => sprite.begin).reduce(_earlier);
    final end = moving.map((sprite) => sprite.end).reduce(_later);
    final done = (_now - begin).inMicroseconds / (end - begin).inMicroseconds;
    double smooth(double x) => x <= 0
        ? 0
        : x >= 1
        ? 1
        : x * x * (3 - 2 * x);
    return will ? smooth((done - 0.55) / 0.45) : 1 - smooth(done / 0.45);
  }

  static Duration _earlier(Duration a, Duration b) => a < b ? a : b;
  static Duration _later(Duration a, Duration b) => a > b ? a : b;

  /// Which of the [wild] tokens is the open one if that is where they are.
  static Sprite? _toOpen(List<Sprite> wild, Place Function(Sprite) placeOf) {
    Sprite? next;
    var top = -1;
    for (final sprite in wild) {
      final place = placeOf(sprite);
      if (place is WithStaged) return sprite;
      if (place case InPile(:final level) when level > top) {
        top = level;
        next = sprite;
      }
    }
    return next;
  }

  /// How many cards are on their way back onto the deck of [tier].
  int returningToDeck(int tier) => _leaving.where((sprite) {
    final to = sprite.to;
    return to is OnDeck && to.tier == tier;
  }).length;

  /// Takes in a new arrangement and sends off whatever has changed place.
  void show(Arrangement next) {
    final last = _shown;
    _shown = next;
    if (last == null ||
        last.state.players.length != next.state.players.length) {
      _lay(next);
      if (_isUntouched(next)) _deal(next);
    } else {
      final moved = !identical(last.state, next.state);
      var sent = 0;
      for (var kind = 0; kind < tokenKinds; kind++) {
        sent = _moveTokens(kind, last, next, moved, sent);
      }
      _moveCards(last, next, moved);
      _movePatrons(last, next, moved);
      if (!isResolving) _turn = next.state.current;
    }
    notifyListeners();
  }

  /// Takes in an arrangement in which only more or fewer cards have come off
  /// the deck that is being looked through. They are where it says at once,
  /// to stay under the finger that moves them, and any that are still on
  /// their way from before go to where they are now expected.
  void slide(Arrangement next) {
    _shown = next;
    final loose = next.looseCards;
    final before = _cards.length;
    _cards.removeWhere((id, card) => card.to is OffDeck && loose[id] == null);
    var changed = _cards.length != before;
    loose.forEach((id, place) {
      if (place is! OffDeck) return;
      final card = _cards[id] ??= () {
        changed = true;
        return _recall(PieceType.card, id) ??
            _sprite(PieceType.card, id, place);
      }();
      if (!card.isTravelling(_now)) card.from = place;
      card.to = place;
    });
    _ticks.tick();
    if (changed) notifyListeners();
  }

  /// Moves the clock on.
  void advance(Duration now) {
    if (now <= _now) return;
    final before = _now;
    _now = now;
    var changed = false;
    for (final sprite in sprites) {
      if (sprite.isWaiting(before) != sprite.isWaiting(now) ||
          sprite.isTravelling(before) != sprite.isTravelling(now)) {
        changed = true;
      }
    }
    _leaving.removeWhere((sprite) => !sprite.isTravelling(now));
    final turn = _shown?.state.current ?? _turn;
    if (turn != _turn && !isResolving) {
      _turn = turn;
      changed = true;
    }
    _ticks.tick();
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _ticks.dispose();
    super.dispose();
  }

  /// Puts everything where it belongs, with nothing moving.
  void _lay(Arrangement next) {
    _cards.clear();
    _patrons.clear();
    _leaving.clear();
    for (var kind = 0; kind < tokenKinds; kind++) {
      _piles[kind] = [
        for (var i = 0; i < tokensOfKind(next.supply, kind); i++)
          _sprite(PieceType.token, kind, InPile(kind, i)),
      ];
      _staged[kind] = [
        for (final place in next.stagedPlaces(kind))
          _sprite(PieceType.token, kind, place),
      ];
    }
    next.looseCards.forEach((id, place) {
      _cards[id] = _sprite(PieceType.card, id, place);
    });
    next.loosePatrons.forEach((id, place) {
      _patrons[id] = _sprite(PieceType.patron, id, place);
    });
    _turn = next.state.current;
  }

  /// Whether the game has only just been set up: nobody holds anything yet.
  bool _isUntouched(Arrangement next) =>
      next.stagedCard == null &&
      next.state.players.every(
        (player) =>
            player.tokens.total == 0 &&
            player.cards.isEmpty &&
            player.reserved.isEmpty &&
            player.patrons.isEmpty,
      );

  /// Deals the market: its cards come off the tops of their decks one after
  /// another, the top row first.
  ///
  /// The first card of a row goes to the far end, and each after it not
  /// quite so far. So none has to pass another in the air.
  void _deal(Arrangement next) {
    final cards = _cards.values.where((card) => card.to is InMarket).toList()
      ..sort((a, b) {
        final first = a.to as InMarket;
        final second = b.to as InMarket;
        return first.tier != second.tier
            ? second.tier.compareTo(first.tier)
            : second.slot.compareTo(first.slot);
      });
    // Until they are dealt they lie on their decks, the first to go on top.
    final tops = {
      for (var tier = 1; tier <= next.state.decks.length; tier++)
        tier: next.deckHeight(tier),
    };
    for (final card in cards.reversed) {
      final tier = (card.to as InMarket).tier;
      final top = tops[tier]! + 1;
      card.from = OnDeck(tier, top);
      tops[tier] = top;
    }
    for (var i = 0; i < cards.length; i++) {
      final card = cards[i];
      card.begin = _now + dealDelay + dealStagger * i;
      card.end = card.begin + dealFlight;
    }
  }

  Sprite _sprite(PieceType type, int id, Place place) =>
      Sprite._(_serial++, type, id, place);

  /// How long a token or a card takes from wherever it is now to [to], for a
  /// move that has been [moved] or one that is only being put together.
  Duration _flight(Sprite sprite, Place to, bool moved) {
    final way = _wayBetween(sprite.type, sprite.placeAt(_now), to);
    final flight = nearFlight + (farFlight - nearFlight) * way;
    return moved ? flight : flight * staging;
  }

  /// Sends a sprite from wherever it is now to [to].
  void _send(
    Sprite sprite,
    Place to, {
    Duration delay = Duration.zero,
    required Duration flight,
    required bool resolving,
  }) {
    sprite.from = sprite.placeAt(_now);
    sprite.to = to;
    sprite.begin = _now + delay;
    sprite.end = sprite.begin + flight;
    sprite.resolving = resolving;
  }

  /// Tokens of one kind cannot be told apart, so it only matters how many
  /// each holder has. Whoever has fewer than before gives to whoever has
  /// more. The staging area has a place for each of its tokens, and gives
  /// the one whose place is to be empty. Returns [sent] plus the number of
  /// tokens sent off.
  int _moveTokens(
    int kind,
    Arrangement last,
    Arrangement next,
    bool moved,
    int sent,
  ) {
    final pile = _piles[kind];
    final staged = _staged[kind];
    // Unless a move is made, they only go to the staging area and back.
    final stagger = moved ? tokenStagger : tokenStagger * staging;
    final givers = <int>[];
    final takers = <int>[];
    void tally(int holder, int change) {
      for (var i = 0; i < change.abs(); i++) {
        (change < 0 ? givers : takers).add(holder);
      }
    }

    final inSupply = tokensOfKind(next.supply, kind);
    final places = next.stagedPlaces(kind);
    tally(_supply, inSupply - pile.length);
    tally(_stage, places.length - staged.length);
    for (var player = 0; player < next.state.players.length; player++) {
      tally(
        player,
        tokensOfKind(next.state.players[player].tokens, kind) -
            tokensOfKind(last.state.players[player].tokens, kind),
      );
    }

    final delays = <Sprite, Duration>{};
    for (var i = 0; i < min(givers.length, takers.length); i++) {
      final giver = givers[i];
      final taker = takers[i];
      final Sprite token;
      if (giver == _supply) {
        token = pile.removeLast();
      } else if (giver == _stage) {
        token = staged.lastWhere(
          (token) => !places.contains(token.to),
          orElse: () => staged.last,
        );
        staged.remove(token);
      } else {
        token = _sprite(PieceType.token, kind, HeldTokens(giver, kind));
      }
      final delay = stagger * sent++;
      if (taker == _supply) {
        pile.add(token);
        delays[token] = delay;
      } else if (taker == _stage) {
        staged.add(token);
        delays[token] = delay;
      } else {
        _send(
          token,
          HeldTokens(taker, kind),
          delay: delay,
          flight: _flight(token, HeldTokens(taker, kind), moved),
          resolving: moved,
        );
        token.leaving = true;
        _leaving.add(token);
      }
    }

    // Should the counts ever not add up, put them right without fuss.
    while (pile.length > inSupply) {
      pile.removeLast();
    }
    while (pile.length < inSupply) {
      pile.add(_sprite(PieceType.token, kind, InPile(kind, pile.length)));
    }
    while (staged.length > places.length) {
      staged.removeLast();
    }
    while (staged.length < places.length) {
      staged.add(_sprite(PieceType.token, kind, places[staged.length]));
    }

    void settle(Sprite token, Place place) {
      if (token.to == place) return;
      final delay = delays[token];
      _send(
        token,
        place,
        delay: delay ?? Duration.zero,
        flight: _flight(token, place, moved),
        resolving: moved && delay != null,
      );
    }

    for (var level = 0; level < pile.length; level++) {
      settle(pile[level], InPile(kind, level));
    }
    // Those that are in a place of the staging area stay there. The others
    // go to the places that are left.
    final free = [...places];
    final coming = [
      for (final token in staged)
        if (!free.remove(token.to)) token,
    ];
    for (var i = 0; i < coming.length; i++) {
      settle(coming[i], free[i]);
    }
    return sent;
  }

  void _moveCards(Arrangement last, Arrangement next, bool moved) {
    final loose = next.looseCards;
    Duration flightOf(Sprite card, Place to) {
      if (moved || card.to is OnStage || to is OnStage) {
        return _flight(card, to, moved);
      }
      return card.to is OnShow || to is OnShow ? peekFlight : showFlight;
    }

    // Cards that are no longer loose go into a hand or back on their deck.
    for (final id in _cards.keys.toList()) {
      if (loose.containsKey(id)) continue;
      final card = _cards.remove(id)!;
      final to = next.placeOf(id);
      if (to == null) continue;
      // Of the cards that were off a deck, the last to come goes back first.
      final delay = switch (card.placeAt(_now)) {
        OffDeck(:final order, :final passed) =>
          _apart(order + passed.ceil()) * (passed.ceil() - 1),
        _ => Duration.zero,
      };
      _send(
        card,
        to,
        delay: delay,
        flight: flightOf(card, to),
        resolving: moved,
      );
      card.leaving = true;
      card.counted =
          to is HeldCards && last.state.players[to.player].cards.contains(id);
      _leaving.add(card);
    }

    // A card goes from a hand back onto its deck when the turn that
    // reserved it unseen is taken back.
    for (var player = 0; player < last.state.players.length; player++) {
      for (final id in last.state.players[player].reserved) {
        final to = next.placeOf(id);
        if (to is! OnDeck) continue;
        final card =
            _recall(PieceType.card, id) ??
            _sprite(PieceType.card, id, last.placeOf(id) ?? to);
        _send(card, to, flight: flightOf(card, to), resolving: moved);
        card.leaving = true;
        _leaving.add(card);
      }
    }

    var dealt = 0;
    loose.forEach((id, place) {
      var card = _cards[id];
      if (card == null) {
        // A card still on its way off the table turns round. Any other comes
        // from where it was: its deck, or the hand that had reserved it.
        card =
            _recall(PieceType.card, id) ??
            _sprite(PieceType.card, id, last.placeOf(id) ?? place);
        _cards[id] = card;
      }
      if (card.to == place) return;
      final onDeck = card.placeAt(_now) is OnDeck;
      if (onDeck && place is InMarket) {
        _send(
          card,
          place,
          delay: dealDelay + dealStagger * dealt++,
          flight: dealFlight,
          resolving: moved,
        );
        return;
      }
      final delay = onDeck && place is OffDeck
          ? dealStagger * place.order
          : Duration.zero;
      _send(
        card,
        place,
        delay: delay,
        flight: flightOf(card, place),
        resolving: moved,
      );
    });
  }

  /// How long after one another [count] cards set off when they go back on
  /// their deck.
  static Duration _apart(int count) {
    final apart = deckSpread ~/ count;
    return apart < dealStagger ? apart : dealStagger;
  }

  void _movePatrons(Arrangement last, Arrangement next, bool moved) {
    final loose = next.loosePatrons;
    // One that is only out to be looked at goes with the cards that are.
    final flight = moved ? patronFlight : showFlight;
    for (final id in _patrons.keys.toList()) {
      if (loose.containsKey(id)) continue;
      final patron = _patrons.remove(id)!;
      final to = next.patronPlace(id);
      if (to == null) continue;
      final counted = !last.state.patrons.contains(id);
      _send(
        patron,
        to,
        delay: counted ? Duration.zero : patronDelay,
        flight: flight,
        resolving: moved,
      );
      patron.leaving = true;
      patron.counted = counted;
      _leaving.add(patron);
    }
    // A patron comes out of a hand to be looked at, or goes back into the
    // line when the turn that won it is taken back.
    loose.forEach((id, place) {
      final patron = _patrons[id] ??=
          _recall(PieceType.patron, id) ??
          _sprite(PieceType.patron, id, last.patronPlace(id) ?? place);
      if (patron.to != place) {
        _send(patron, place, flight: flight, resolving: moved);
      }
    });
  }

  /// Takes back a sprite that was on its way out, if there is one.
  Sprite? _recall(PieceType type, int id) {
    for (final sprite in _leaving) {
      if (sprite.type == type && sprite.id == id) {
        _leaving.remove(sprite);
        sprite.leaving = false;
        sprite.counted = false;
        return sprite;
      }
    }
    return null;
  }
}

class _Ticks extends ChangeNotifier {
  void tick() => notifyListeners();
}
