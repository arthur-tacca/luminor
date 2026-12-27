import 'dart:math';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/game_controller.dart';
import 'package:luminor/ui/motion.dart';

import '../game/data_test.dart' show shippedData;

final rules = Rules(shippedData());

const white = 0;
const green = 2;
const red = 3;

Duration ms(int milliseconds) => Duration(milliseconds: milliseconds);

/// Not enough for anything to get where it goes while a move is put together.
final Duration aMoment = Motion.nearFlight * (Motion.staging / 2);

/// A game shown to a motion, which is told of every change as the screen
/// would tell it.
class Table {
  /// The game is shown once its market has been dealt, unless [dealt] is
  /// false.
  Table(GameState state, {bool dealt = true})
    : game = GameController(rules, state) {
    game.addListener(_show);
    game.offDeck.addListener(() => motion.slide(arrangement));
    _show();
    if (dealt) settle();
  }

  final GameController game;
  late final Motion motion = Motion(layout.wayBetween);

  /// A phone on its side.
  late final BoardLayout layout = BoardLayout(
    const Size(780, 360),
    playerCount: game.state.players.length,
    patronCount: game.state.players.length + 1,
  );

  Arrangement get arrangement => Arrangement.of(game);

  void _show() => motion.show(arrangement);

  /// Lets time pass.
  void wait(Duration time) => motion.advance(motion.now + time);

  /// Lets everything arrive.
  void settle() => wait(const Duration(seconds: 5));

  /// Presses one of the buttons of the staging area.
  void take() => game.play(game.takeMove!);
  void buy() => game.play(game.buyMove!);
  void reserve() => game.play(game.reserveMove!);

  List<Sprite> tokens(int kind) => [
    for (final sprite in motion.sprites)
      if (sprite.type == PieceType.token && sprite.id == kind) sprite,
  ];

  Sprite card(int id) => motion.sprites.singleWhere(
    (sprite) => sprite.type == PieceType.card && sprite.id == id,
  );

  /// Checks that the sprites are exactly the loose pieces of the
  /// arrangement, each lying where it belongs.
  void expectAtRest() {
    final now = arrangement;
    expect(motion.isMoving, isFalse);
    expect(motion.isResolving, isFalse);
    expect(motion.turn, game.state.current);
    expect(motion.sprites.where((sprite) => sprite.leaving), isEmpty);
    for (var kind = 0; kind < tokenKinds; kind++) {
      expect(
        {for (final sprite in tokens(kind)) sprite.to},
        {
          for (var i = 0; i < tokensOfKind(now.supply, kind); i++)
            InPile(kind, i),
          ...now.stagedPlaces(kind),
        },
        reason: 'tokens of kind $kind',
      );
      expect(
        tokens(kind).length,
        tokensOfKind(now.supply, kind) + tokensOfKind(now.staged, kind),
      );
    }
    expect({
      for (final sprite in motion.sprites)
        if (sprite.type == PieceType.card) sprite.id: sprite.to,
    }, now.looseCards);
    expect({
      for (final sprite in motion.sprites)
        if (sprite.type == PieceType.patron) sprite.id: sprite.to,
    }, now.loosePatrons);
    for (var player = 0; player < game.state.players.length; player++) {
      expect(motion.arrivingFor(player), isEmpty);
    }
  }
}

GameState newGame(int players, [int seed = 9]) => rules.newGame(
  names: [for (var i = 1; i <= players; i++) 'Player $i'],
  random: Random(seed),
  firstPlayer: 0,
);

/// Gives the player to move exactly [tokens], out of the supply.
GameState withTokens(GameState state, Tokens tokens) => state
    .copyWith(supply: state.supply - tokens)
    .withCurrentPlayer(state.currentPlayer.copyWith(tokens: tokens));

void main() {
  test('a game that is only just set up has its market dealt from the tops of '
      'the decks, the top row first and each from its far end', () {
    final start = newGame(4);
    final table = Table(start, dealt: false);
    final motion = table.motion;
    final cards = [
      for (final sprite in motion.sprites)
        if (sprite.type == PieceType.card) sprite,
    ]..sort((a, b) => a.begin.compareTo(b.begin));

    expect(cards, hasLength(12));
    expect(motion.isMoving, isTrue);
    expect(motion.isResolving, isFalse);
    for (var i = 0; i < cards.length; i++) {
      final to = cards[i].to as InMarket;
      expect(to.tier, 3 - i ~/ 4);
      expect(to.slot, 3 - i % 4);
      // The four of a row lie on the deck they leave, the next to go on top.
      final left = start.decks[to.tier - 1].length;
      expect(cards[i].from, OnDeck(to.tier, left + 4 - i % 4));
      expect(cards[i].isWaiting(motion.now), isTrue);
      if (i > 0) expect(cards[i].begin, greaterThan(cards[i - 1].begin));
    }
    table.settle();
    table.expectAtRest();
  });

  test('a game picked up again is laid out as it was left, with no deal', () {
    final table = Table(
      withTokens(newGame(2), Tokens(Counts([1, 0, 0, 0, 0]))),
      dealt: false,
    );
    table.expectAtRest();
  });

  test('at the start everything lies still where it belongs', () {
    final table = Table(newGame(4));
    table.expectAtRest();
    expect(table.tokens(white), hasLength(7));
    expect(table.tokens(wildKind), hasLength(5));
    expect(
      table.motion.sprites.where((sprite) => sprite.type == PieceType.card),
      hasLength(12),
    );
    expect(
      table.motion.sprites.where((sprite) => sprite.type == PieceType.patron),
      hasLength(5),
    );
  });

  test('a token tapped in the supply travels from the top of its pile to '
      'the staging area', () {
    final table = Table(newGame(2));
    table.game.pick(Resource.white);

    final moving = table.tokens(white).where((s) => s.from != s.to).toList();
    expect(moving, hasLength(1));
    expect(moving.single.from, const InPile(white, 3));
    expect(moving.single.to, const AmongStaged(0, 0));
    expect(moving.single.leaving, isFalse);
    expect(table.motion.isMoving, isTrue);
    // Staging is not a move of the game.
    expect(table.motion.isResolving, isFalse);

    table.wait(aMoment);
    expect(
      moving.single.progress(table.motion.now),
      inExclusiveRange(0.3, 0.5),
    );
    table.settle();
    table.expectAtRest();
  });

  test('a token sent back before it has arrived turns round where it is', () {
    final table = Table(newGame(2));
    table.game.pick(Resource.white);
    table.wait(aMoment);
    table.game.putBack(0);

    final token = table.tokens(white).singleWhere((s) => s.from != s.to);
    expect(token.from, isA<Midway>());
    expect(token.to, const InPile(white, 3));
    table.settle();
    table.expectAtRest();
  });

  test('each token goes straight to its own place in the staging area, and '
      'stays there when others come and go', () {
    final table = Table(newGame(2));
    Sprite staged(int kind) =>
        table.tokens(kind).singleWhere((s) => s.to is AmongStaged);
    // Whatever their order as kinds, they lie in the order they were picked.
    table.game.pick(Resource.red);
    table.settle();
    table.game.pick(Resource.white);
    expect(staged(red).isTravelling(table.motion.now), isFalse);
    expect(staged(white).to, const AmongStaged(0, 1));
    table.settle();
    table.game.pick(Resource.green);
    for (final kind in [red, white]) {
      expect(staged(kind).isTravelling(table.motion.now), isFalse);
    }
    expect(staged(green).to, const AmongStaged(0, 2));
    table.settle();
    table.expectAtRest();

    // One put back leaves its place empty, and the next one fills it.
    table.game.putBack(1);
    expect(staged(red).to, const AmongStaged(0, 0));
    expect(staged(green).to, const AmongStaged(0, 2));
    expect(staged(green).isTravelling(table.motion.now), isFalse);
    table.settle();
    table.expectAtRest();
    table.game.pick(Resource.black);
    expect(staged(Resource.black.index).to, const AmongStaged(0, 1));
    table.settle();
    table.expectAtRest();
  });

  test('the further a token or a card goes the longer it takes, and half as '
      'long while a move is only being put together', () {
    final dealt = newGame(2);
    final deck = dealt.decks[1];
    final table = Table(
      dealt
          .copyWith(decks: [dealt.decks[0], deck.sublist(2), dealt.decks[2]])
          .withCurrentPlayer(
            dealt.currentPlayer.copyWith(reserved: deck.take(2).toList()),
          ),
    );
    final game = table.game;
    final motion = table.motion;
    const token = PieceType.token;
    const card = PieceType.card;

    /// How long a way takes when a move is made, and before that.
    Duration whole(PieceType type, Place from, Place to) =>
        Motion.nearFlight +
        (Motion.farFlight - Motion.nearFlight) *
            table.layout.wayBetween(type, from, to);
    Duration half(PieceType type, Place from, Place to) =>
        whole(type, from, to) * 0.5;

    /// How long each piece that [action] sends off is on its way, by where it
    /// goes.
    Map<Place, Duration> sentBy(void Function() action) {
      action();
      final flights = {
        for (final sprite in motion.sprites)
          if (sprite.isTravelling(motion.now))
            sprite.to: sprite.end - sprite.begin,
      };
      table.settle();
      table.expectAtRest();
      return flights;
    }

    // Tokens, one at a time there and all together back.
    const spots = {
      white: AmongStaged(0, 0),
      green: AmongStaged(0, 1),
      red: AmongStaged(0, 2),
    };
    void pickThree() =>
        [Resource.white, Resource.green, Resource.red].forEach(game.pick);
    pickThree();
    table.settle();
    expect(sentBy(game.clearStage), {
      for (final MapEntry(key: kind, value: spot) in spots.entries)
        InPile(kind, 3): half(token, spot, InPile(kind, 3)),
    });
    expect(sentBy(pickThree), {
      for (final MapEntry(key: kind, value: spot) in spots.entries)
        spot: half(token, InPile(kind, 3), spot),
    });
    game.clearStage();
    table.settle();

    // A card out of the market with the wild token that comes with it, another
    // in its place, and the top of a deck.
    const onStage = OnStage(0, faceUp: true);
    const unseen = OnStage(0, faceUp: false);
    const near = InMarket(3, 0);
    const far = InMarket(3, 3);
    final top = OnDeck(1, dealt.decks[0].length);
    final fromNear = half(card, near, onStage);
    final fromFar = half(card, far, onStage);
    expect(sentBy(() => game.stage(const StagedFromMarket(3, 0))), {
      onStage: fromNear,
      const WithStaged(0): half(
        token,
        const InPile(wildKind, 4),
        const WithStaged(0),
      ),
    });
    expect(sentBy(() => game.stage(const StagedFromMarket(3, 3))), {
      onStage: fromFar,
      near: half(card, onStage, near),
    });
    expect(fromFar, greaterThan(fromNear));
    expect(sentBy(() => game.stage(const StagedFromDeck(1))), {
      unseen: half(card, top, unseen),
      far: half(card, onStage, far),
    });
    expect(sentBy(game.clearStage)[top], half(card, unseen, top));

    // Reserved cards that come out to be looked at, and go back, always take
    // as long. Only the one that is staged then does not, nor when it is put
    // back.
    expect(sentBy(() => game.showReserved(0)), {
      const OnShow(0, 2): Motion.peekFlight,
      const OnShow(1, 2): Motion.peekFlight,
    });
    expect(sentBy(game.putAway), {
      const HeldReserved(0, 0, 2): Motion.peekFlight,
      const HeldReserved(0, 1, 2): Motion.peekFlight,
    });
    game.showReserved(0);
    table.settle();
    expect(sentBy(() => game.stage(const StagedFromReserve(0))), {
      onStage: half(card, const OnShow(0, 2), onStage),
      const HeldReserved(0, 0, 1): Motion.peekFlight,
    });
    expect(sentBy(game.clearStage), {
      const HeldReserved(0, 0, 2): half(
        card,
        onStage,
        const HeldReserved(0, 0, 2),
      ),
    });

    // Whatever a move carries out takes twice as long as that, and so does
    // taking it back.
    pickThree();
    table.settle();
    expect(sentBy(table.take), {
      for (final MapEntry(key: kind, value: spot) in spots.entries)
        HeldTokens(0, kind): whole(token, spot, HeldTokens(0, kind)),
    });
    expect(sentBy(game.undo), {
      for (final kind in spots.keys)
        InPile(kind, 3): whole(token, HeldTokens(0, kind), InPile(kind, 3)),
    });
    game.stage(const StagedFromMarket(3, 0));
    table.settle();
    expect(sentBy(table.reserve), {
      const HeldReserved(0, 2, 3): whole(
        card,
        onStage,
        const HeldReserved(0, 2, 3),
      ),
      const HeldTokens(0, wildKind): whole(
        token,
        const WithStaged(0),
        const HeldTokens(0, wildKind),
      ),
      near: Motion.dealFlight,
    });
  });

  test('what is paid for a card is longer on its way than the card, as it '
      'goes much further', () {
    final start = newGame(2);
    final card = rules.data.card(start.market[0][0]!);
    final table = Table(withTokens(start, Tokens(card.cost)));
    table.game.stage(const StagedFromMarket(1, 0));
    table.settle();
    table.buy();

    final motion = table.motion;
    List<Duration> goingTo(bool Function(Place to) there) => [
      for (final sprite in motion.sprites)
        if (sprite.isTravelling(motion.now) && there(sprite.to))
          sprite.end - sprite.begin,
    ];
    final paid = goingTo((to) => to is InPile);
    final bought = goingTo((to) => to is HeldCards).single;
    expect(paid, hasLength(card.cost.total));
    // It was once the shorter of the two.
    expect(paid, everyElement(greaterThan(bought * 1.25)));
    expect(paid, everyElement(lessThan(Motion.farFlight)));
    table.settle();
    table.expectAtRest();
  });

  test('of two tokens alike, the one that was tapped goes back', () {
    final table = Table(newGame(2));
    table.game.pick(Resource.white);
    table.game.pick(Resource.white);
    table.settle();
    final [first, second] = table
        .tokens(white)
        .where((s) => s.to is AmongStaged)
        .toList();
    expect(first.to, const AmongStaged(0, 0));
    expect(second.to, const AmongStaged(0, 1));

    table.game.putBack(0);
    expect(first.to, isA<InPile>());
    expect(second.to, const AmongStaged(0, 1));
    expect(second.isTravelling(table.motion.now), isFalse);
    table.settle();
    table.expectAtRest();
  });

  test('taken tokens go to the hand, which counts each one as it lands', () {
    final table = Table(newGame(2));
    for (final r in [Resource.white, Resource.green, Resource.red]) {
      table.game.pick(r);
    }
    table.settle();
    table.take();

    final motion = table.motion;
    expect(motion.isResolving, isTrue);
    expect(motion.arriving(const HeldTokens(0, white)), 1);
    expect(motion.arriving(const HeldTokens(0, green)), 1);
    expect(motion.arriving(const HeldTokens(0, red)), 1);
    // The player to move is still marked: the move is not carried out yet.
    expect(table.game.state.current, 1);
    expect(motion.turn, 0);

    // They set off one after another, so they land one after another.
    Sprite taken(int kind) => table.tokens(kind).singleWhere((s) => s.leaving);
    expect(taken(red).end, greaterThan(taken(green).end));
    table.wait(taken(white).end - motion.now);
    expect(motion.arriving(const HeldTokens(0, white)), 0);
    expect(motion.arriving(const HeldTokens(0, green)), 1);
    expect(motion.turn, 0);
    table.wait(taken(red).end - motion.now);
    expect(motion.arrivingFor(0), isEmpty);
    expect(motion.turn, 1);
    table.expectAtRest();
  });

  test('what a staged card costs stays in the hand until it is bought, and '
      'then goes straight to the supply', () {
    late GameCard card;
    final start = () {
      final dealt = newGame(2);
      card = rules.data.card(dealt.market[0][0]!);
      return withTokens(dealt, Tokens(card.cost));
    }();
    final table = Table(start);
    final motion = table.motion;
    final top = start.decks[0].last;
    final tokens = [for (var kind = 0; kind < tokenKinds; kind++) kind];

    // Staging moves the card and nothing else: only what is being acquired
    // lies in the staging area.
    table.game.stage(const StagedFromMarket(1, 0));
    expect(table.card(card.id).to, const OnStage(0, faceUp: true));
    expect(table.arrangement.staged, Tokens.none);
    for (final kind in tokens) {
      expect(table.tokens(kind).every((s) => s.from == s.to), isTrue);
      expect(motion.settingOff(HeldTokens(0, kind)), 0);
    }
    table.settle();
    table.expectAtRest();

    table.buy();
    expect(motion.isResolving, isTrue);
    // The price leaves the hand for the supply, the card goes to the hand.
    for (final r in card.cost.present) {
      final paying = table
          .tokens(r.index)
          .where((s) => s.from == HeldTokens(0, r.index))
          .toList();
      expect(paying, hasLength(card.cost[r]));
      expect(paying.every((s) => s.to is InPile && s.resolving), isTrue);
    }
    // One sets off straight away; the others wait their turn in the hand,
    // which goes on counting them until they do.
    expect(
      card.cost.present.fold<int>(
        0,
        (sum, r) => sum + motion.settingOff(HeldTokens(0, r.index)),
      ),
      card.cost.total - 1,
    );
    final bought = motion.sprites.singleWhere(
      (s) => s.type == PieceType.card && s.id == card.id,
    );
    expect(bought.to, HeldCards(0, card.bonus));
    expect(bought.leaving, isTrue);
    expect(motion.arriving(HeldCards(0, card.bonus)), 1);
    // A new card waits on its deck, then is dealt into the gap.
    final dealt = table.card(top);
    expect(dealt.from, OnDeck(1, start.decks[0].length));
    expect(dealt.to, const InMarket(1, 0));
    expect(dealt.isWaiting(motion.now), isTrue);

    // A pile counts a token when it has landed on it.
    final paid = card.cost.present.first;
    final before = start.supply.colours[paid];
    expect(motion.lyingInPile(paid.index), before);

    table.wait(bought.end - motion.now);
    expect(motion.arriving(HeldCards(0, card.bonus)), 0);
    expect(dealt.isTravelling(motion.now), isTrue);
    expect(motion.turn, 0);
    table.settle();
    expect(motion.lyingInPile(paid.index), before + card.cost[paid]);
    table.expectAtRest();
  });

  test('a card that can only be reserved is staged with the wild token that '
      'comes with it, and both go to the hand', () {
    final start = newGame(2);
    final id = start.market[2][1]!;
    final table = Table(start);
    final motion = table.motion;

    const besideCard = WithStaged(0);
    Sprite travelling() =>
        table.tokens(wildKind).singleWhere((s) => s.from != s.to);
    table.game.stage(const StagedFromMarket(3, 1));
    expect(table.game.stagesWild, isTrue);
    expect(table.arrangement.staged, const Tokens(Counts.zero, 1));
    expect(travelling().from, const InPile(wildKind, 4));
    expect(travelling().to, besideCard);
    expect(table.card(id).to, const OnStage(0, faceUp: true));
    table.settle();
    table.expectAtRest();

    // Staging is not a move of the game: the token is still in the supply,
    // and goes back there with the card.
    expect(table.game.state.supply.wild, 5);
    table.game.clearStage();
    expect(travelling().to, const InPile(wildKind, 4));
    table.settle();
    table.expectAtRest();
    table.game.stage(const StagedFromMarket(3, 1));
    table.settle();

    table.reserve();
    expect(table.game.state.players[0].reserved, [id]);
    expect(motion.arriving(const HeldReserved(0, 0, 1)), 1);
    expect(motion.arriving(const HeldTokens(0, wildKind)), 1);
    expect(travelling().from, besideCard);
    expect(travelling().to, const HeldTokens(0, wildKind));
    table.settle();
    table.expectAtRest();
  });

  test('of the wild tokens one is open, the one that is staged or else the top '
      'one of the supply, and it shuts before the next one opens', () {
    final table = Table(newGame(2));
    final motion = table.motion;

    /// How far open each of them is, by where it is or is going to.
    Map<Place, double> lids() => {
      for (final token in table.tokens(wildKind))
        token.to: motion.openness(token),
    };

    /// Lets everything arrive. Never is more than one of them open on the way.
    void settle() {
      while (motion.isMoving) {
        table.wait(ms(10));
        expect(lids().values.where((open) => open > 0).length, lessThan(2));
      }
    }

    Map<Place, double> supply(int count) => {
      for (var i = 0; i < count; i++)
        InPile(wildKind, i): i == count - 1 ? 1 : 0,
    };
    expect(lids(), supply(5));
    expect(motion.movesWild, isFalse);

    // It stays open on its way to the staging area and back.
    const besideCard = WithStaged(0);
    table.game.stage(const StagedFromMarket(3, 1));
    expect(motion.movesWild, isTrue);
    expect(lids(), {...supply(4), const InPile(wildKind, 3): 0, besideCard: 1});
    table.wait(aMoment);
    expect(lids()[besideCard], 1);
    settle();
    expect(motion.movesWild, isFalse);
    expect(lids()[besideCard], 1);
    table.game.clearStage();
    expect(lids(), supply(5));
    settle();
    expect(lids(), supply(5));

    // Once it is taken the next one opens, when it has been shut itself.
    table.game.stage(const StagedFromMarket(3, 1));
    settle();
    table.reserve();
    const taken = HeldTokens(0, wildKind);
    const next = InPile(wildKind, 3);
    expect(lids()[taken], 1);
    expect(lids()[next], 0);
    final way = table.tokens(wildKind).singleWhere((s) => s.to == taken);
    table.wait((way.end - way.begin) * 0.25);
    expect(lids()[taken], inExclusiveRange(0, 1));
    expect(lids()[next], 0);
    table.wait((way.end - way.begin) * 0.25);
    expect(lids()[taken], 0);
    expect(lids()[next], 0);
    table.wait((way.end - way.begin) * 0.25);
    expect(lids()[taken], 0);
    expect(lids()[next], inExclusiveRange(0, 1));
    settle();
    expect(lids(), supply(4));

    // And when it comes back it is the other way round.
    table.game.undo();
    expect(
      lids(),
      supply(5)
        ..[next] = 1
        ..[const InPile(wildKind, 4)] = 0,
    );
    settle();
    expect(lids(), supply(5));
  });

  test('a card is staged without a wild token when none will come of it', () {
    // None are left: the other player has them all.
    final dealt = newGame(2);
    final none = Table(
      dealt.copyWith(
        supply: Tokens(dealt.supply.colours),
        players: [
          dealt.players[0],
          dealt.players[1].copyWith(
            tokens: Tokens(Counts.zero, dealt.supply.wild),
          ),
        ],
      ),
    );
    none.game.stage(const StagedFromMarket(3, 1));
    expect(none.game.reserveMove, isNotNull);
    expect(none.arrangement.staged, Tokens.none);

    // Three cards are reserved already: this one cannot be.
    final deck = dealt.decks[2];
    final full = Table(
      dealt
          .copyWith(decks: [dealt.decks[0], dealt.decks[1], deck.sublist(3)])
          .withCurrentPlayer(
            dealt.currentPlayer.copyWith(reserved: deck.take(3).toList()),
          ),
    );
    full.game.stage(const StagedFromMarket(3, 1));
    expect(full.game.reserveMove, isNull);
    expect(full.arrangement.staged, Tokens.none);
    // Nor does one that is reserved already bring another.
    full.game.stage(const StagedFromReserve(0));
    expect(full.arrangement.staged, Tokens.none);
  });

  test('a card the player can afford may be bought or reserved: choosing '
      'moves the wild token, and nothing else', () {
    late GameCard card;
    final start = () {
      final dealt = newGame(2);
      card = rules.data.card(dealt.market[0][0]!);
      return withTokens(dealt, Tokens(card.cost));
    }();
    final table = Table(start);
    final game = table.game;

    game.stage(const StagedFromMarket(1, 0));
    expect(game.buyMove, const TypeMatcher<BuyFromMarket>());
    expect(game.reserveMove, const TypeMatcher<ReserveFromMarket>());
    expect(game.takeMove, isNull);
    // It is to be bought, unless the player says otherwise.
    expect(game.reserving, isFalse);
    expect(table.arrangement.staged, Tokens.none);
    table.settle();

    // To be reserved instead: the wild token that comes of it joins the
    // card, which stays where it is. No move has been made.
    Sprite moving() => table.motion.sprites.singleWhere(
      (sprite) => sprite.isTravelling(table.motion.now),
    );
    game.reserveInstead(true);
    expect(game.reserving, isTrue);
    expect(moving().from, const InPile(wildKind, 4));
    expect(moving().to, const WithStaged(0));
    expect(identical(game.state, start), isTrue);
    table.settle();
    table.expectAtRest();

    // To be bought after all: it goes back.
    game.reserveInstead(false);
    expect(game.reserving, isFalse);
    expect(moving().to, const InPile(wildKind, 4));
    table.settle();
    table.expectAtRest();

    game.reserveInstead(true);
    table.settle();
    table.reserve();
    final player = game.state.players[0];
    expect(player.reserved, [card.id]);
    expect(player.cards, isEmpty);
    // Nothing was paid, and a wild token came with the card.
    expect(player.tokens, Tokens(card.cost, 1));
    table.settle();
    table.expectAtRest();
  });

  test('each button of the staging area is there only for what it can do', () {
    final table = Table(newGame(2));
    final game = table.game;
    expect([
      game.takeMove,
      game.buyMove,
      game.reserveMove,
    ], everyElement(isNull));

    // Tokens can only be taken, and only once they make a whole move.
    game.pick(Resource.white);
    expect(game.takeMove, isNull);
    game.pick(Resource.green);
    game.pick(Resource.red);
    expect(game.takeMove, const TypeMatcher<TakeTokens>());
    expect([game.buyMove, game.reserveMove], everyElement(isNull));

    // A card nobody could afford yet can only be reserved.
    game.stage(const StagedFromMarket(3, 0));
    expect(game.takeMove, isNull);
    expect(game.buyMove, isNull);
    expect(game.reserveMove, const TypeMatcher<ReserveFromMarket>());

    // The top of a deck is unseen: it can be reserved, never bought.
    game.stage(const StagedFromDeck(1));
    expect(game.buyMove, isNull);
    expect(game.reserveMove, const TypeMatcher<ReserveFromDeck>());
  });

  test('the top of a deck goes to the staging area and back, and is one '
      'card throughout', () {
    final start = newGame(2);
    final top = start.decks[1].last;
    final table = Table(start);
    final motion = table.motion;

    table.game.stage(const StagedFromDeck(2));
    expect(table.card(top).from, OnDeck(2, start.decks[1].length));
    expect(table.card(top).to, const OnStage(0, faceUp: false));
    table.wait(aMoment);

    table.game.clearStage();
    expect(motion.returningToDeck(2), 1);
    expect(table.card(top).to, OnDeck(2, start.decks[1].length));
    table.wait(aMoment);

    // Staged again while still on its way back: it turns round once more.
    table.game.stage(const StagedFromDeck(2));
    expect(motion.returningToDeck(2), 0);
    expect(table.card(top).from, isA<Midway>());
    expect(table.card(top).leaving, isFalse);
    table.settle();
    table.expectAtRest();

    table.game.clearStage();
    table.settle();
    table.expectAtRest();
    expect(
      motion.sprites.where((s) => s.type == PieceType.card && s.id == top),
      isEmpty,
    );
  });

  test('the light on a card is that of its place in the market or among those '
      'on show, and goes along when it is staged and into a hand', () {
    final start = newGame(2);
    final table = Table(start);
    final motion = table.motion;
    final game = table.game;
    final seen = <int>{};
    for (var tier = 1; tier <= tierCount; tier++) {
      for (final (slot, id) in start.market[tier - 1].indexed) {
        final light = table.card(id!).light!;
        expect(light, InMarket(tier, slot).light);
        seen.add(light);
      }
    }
    expect(seen, hasLength(tierCount * marketSize));

    final id = start.market[1][2]!;
    final light = const InMarket(2, 2).light;
    game.stage(const StagedFromMarket(2, 2));
    expect(table.card(id).light, light);
    table.settle();
    expect(table.card(id).light, light);
    table.reserve();
    expect(table.card(id).to, isA<HeldReserved>());
    expect(table.card(id).light, light);
    // The one that is dealt there has it from the start.
    final dealt = game.state.market[1][2]!;
    expect(table.card(dealt).to, const InMarket(2, 2));
    expect(table.card(dealt).light, light);
    table.settle();

    // It has another when it comes out of the hand to be looked at.
    for (final r in [Resource.white, Resource.green, Resource.red]) {
      game.pick(r);
    }
    table.take();
    table.settle();
    game.showReserved(game.state.current);
    expect(table.card(id).light, const OnShow(0, 1).light);
    table.settle();
    game.stage(const StagedFromReserve(0));
    table.settle();
    expect(table.card(id).light, const OnShow(0, 1).light);
    expect(motion.isMoving, isFalse);
  });

  test('a player\'s reserved cards come out to be looked at and go back, and '
      'the one that is picked is staged', () {
    final dealt = newGame(2);
    final deck = dealt.decks[1];
    final start = dealt
        .copyWith(decks: [dealt.decks[0], deck.sublist(3), dealt.decks[2]])
        .withCurrentPlayer(
          dealt.currentPlayer.copyWith(reserved: deck.take(3).toList()),
        );
    final table = Table(start);
    final motion = table.motion;
    final game = table.game;

    game.showReserved(game.state.current);
    for (var i = 0; i < 3; i++) {
      expect(table.card(deck[i]).from, HeldReserved(0, i, 3));
      expect(table.card(deck[i]).to, OnShow(i, 3));
    }
    expect(motion.isResolving, isFalse);
    table.settle();
    table.expectAtRest();

    game.putAway();
    for (var i = 0; i < 3; i++) {
      expect(motion.arriving(HeldReserved(0, i, 3)), 1);
    }
    // Asked for again before they are back, they turn round.
    table.wait(Motion.peekFlight ~/ 2);
    game.showReserved(game.state.current);
    expect(motion.arrivingFor(0), isEmpty);
    table.settle();
    table.expectAtRest();

    // One is staged, face up, though it cannot be bought. The others go
    // back into the hand, and close up there.
    game.stage(const StagedFromReserve(1));
    expect(game.showingReserved, isFalse);
    expect(table.card(deck[1]).from, const OnShow(1, 3));
    expect(table.card(deck[1]).to, const OnStage(0, faceUp: true));
    expect(table.card(deck[0]).to, const HeldReserved(0, 0, 2));
    expect(table.card(deck[2]).to, const HeldReserved(0, 1, 2));
    expect(motion.arrivingFor(0), hasLength(2));
    table.settle();
    table.expectAtRest();

    // With one staged, the others are what there is to look at.
    game.showReserved(game.state.current);
    expect(table.card(deck[0]).to, const OnShow(0, 2));
    expect(table.card(deck[1]).to, const OnStage(0, faceUp: true));
    expect(table.card(deck[2]).to, const OnShow(1, 2));
    table.settle();
    table.expectAtRest();
  });

  test('when the game is over cards come off a deck one after another, and go '
      'back with the last to come first', () {
    final dealt = newGame(3);
    final table = Table(dealt.copyWith(phase: Phase.gameOver));
    final motion = table.motion;
    final game = table.game;
    final deck = dealt.decks[1];
    final n = deck.length;
    final still = motion.sprites.length;
    int pile() => table.arrangement.deckHeight(2) - motion.returningToDeck(2);
    expect(pile(), n);

    game.showDeck(2, cards: 5);
    expect(pile(), n - 5);
    expect(motion.sprites.length, still + 5);
    for (var i = 0; i < 5; i++) {
      final card = table.card(deck[n - 1 - i]);
      expect(card.from, OnDeck(2, n - i));
      expect(card.to, OffDeck(2, n - i, i, 5.0 - i));
      expect(card.begin - motion.now, Motion.dealStagger * i);
      expect(card.end - card.begin, Motion.showFlight);
    }
    // The other decks stay as they are, and it is not a move.
    expect(table.arrangement.deckHeight(1), dealt.decks[0].length);
    expect(motion.isResolving, isFalse);
    table.settle();
    table.expectAtRest();

    game.offDeck.value = n.toDouble();
    expect(pile(), 0);
    table.expectAtRest();
    game.putAway();
    expect(pile(), 0);
    for (var i = 0; i < n; i++) {
      final card = table.card(deck[i]);
      expect(card.from, OffDeck(2, i + 1, n - 1 - i, i + 1.0));
      expect(card.to, OnDeck(2, i + 1));
      // However many there are, it does not take long.
      expect(card.begin - motion.now, lessThan(Motion.deckSpread));
      if (i > 0) {
        expect(card.end, greaterThan(table.card(deck[i - 1]).end));
      }
    }
    // The pile grows from the bottom as they land.
    table.wait(Motion.showFlight + Motion.deckSpread ~/ 2);
    expect(pile(), inInclusiveRange(1, n - 1));
    for (final sprite in motion.sprites) {
      if (sprite.to case OnDeck(:final height)) {
        expect(height, greaterThan(pile()));
      }
    }
    table.settle();
    table.expectAtRest();
    expect(pile(), n);
    expect(motion.sprites.length, still);
  });

  test('the cards off a deck are at once where a finger moves them', () {
    final dealt = newGame(2);
    final table = Table(dealt.copyWith(phase: Phase.gameOver));
    final motion = table.motion;
    final game = table.game;
    final deck = dealt.decks[0];
    final n = deck.length;
    var told = 0;
    var ticks = 0;
    motion.addListener(() => told++);
    motion.ticks.addListener(() => ticks++);
    game.showDeck(1, cards: 5);

    // Those that are still on their way are sent to where they now belong.
    table.wait(Motion.showFlight + Motion.dealStagger);
    game.offDeck.value = 6.4;
    for (var i = 0; i < 7; i++) {
      final card = table.card(deck[n - 1 - i]);
      final there = OffDeck(1, n - i, i, 6.4 - i);
      expect(card.to, there);
      expect(card.isTravelling(motion.now), i >= 2 && i < 5);
      expect(
        card.from,
        card.isTravelling(motion.now) ? OnDeck(1, n - i) : there,
      );
    }
    table.settle();
    table.expectAtRest();

    // While the same cards are off the deck only they have to be drawn again.
    told = ticks = 0;
    game.offDeck.value = 6.9;
    expect((told, ticks), (0, 1));
    table.expectAtRest();
    game.offDeck.value = 7.1;
    expect((told, ticks), (1, 2));
    table.expectAtRest();
    game.offDeck.value = 5;
    expect((told, ticks), (2, 3));
    expect(motion.isMoving, isFalse);
    expect(table.arrangement.deckHeight(1), n - 5);
    table.expectAtRest();
  });

  test('a deck asked for and put back in haste ends up where it belongs', () {
    final dealt = newGame(2);
    for (final pause in [0, 1, 90, 400, 700, 1100]) {
      final table = Table(dealt.copyWith(phase: Phase.gameOver));
      final motion = table.motion;
      final still = motion.sprites.length;
      final n = dealt.decks[0].length;
      void expectAll() {
        // Every card is either in the pile or seen on its own.
        final cards = [
          for (final sprite in motion.sprites)
            if (dealt.decks[0].contains(sprite.id) &&
                sprite.type == PieceType.card)
              sprite.id,
        ];
        expect(cards.toSet().length, cards.length);
        final pile =
            table.arrangement.deckHeight(1) - motion.returningToDeck(1);
        expect(pile + cards.length, n);
      }

      for (var i = 0; i < 3; i++) {
        table.game.showDeck(1, cards: 5);
        table.wait(ms(pause));
        expectAll();
        table.game.offDeck.value = 14.5;
        expectAll();
        table.wait(ms(pause));
        table.game.offDeck.value = 11;
        expectAll();
        table.game.putAway();
        expectAll();
        table.wait(ms(pause));
        expectAll();
      }
      // Another takes its place without its being put back first.
      table.game.showDeck(1, cards: 5);
      table.wait(ms(pause));
      table.game.showDeck(3, cards: 5);
      table.settle();
      table.expectAtRest();
      expect(table.arrangement.deckHeight(1), n);
      expect(table.arrangement.deckHeight(3), dealt.decks[2].length - 5);
      table.game.putAway();
      table.settle();
      table.expectAtRest();
      expect(motion.sprites.length, still);
    }
  });

  test('when the game is over the reserved cards of any player come out of '
      'their hand', () {
    final dealt = newGame(3);
    final deck = dealt.decks[2];
    final held = deck.take(2).toList();
    final table = Table(
      dealt.copyWith(
        phase: Phase.gameOver,
        decks: [dealt.decks[0], dealt.decks[1], deck.sublist(2)],
        players: [
          dealt.players[0],
          dealt.players[1],
          dealt.players[2].copyWith(reserved: held),
        ],
      ),
    );
    expect(table.game.state.current, 0);
    table.game.showReserved(2);
    for (var i = 0; i < 2; i++) {
      final card = table.card(held[i]);
      expect(card.from, HeldReserved(2, i, 2));
      expect(card.to, OnShow(i, 2));
    }
    table.settle();
    table.expectAtRest();
    table.game.putAway();
    expect(table.motion.arrivingFor(2), hasLength(2));
    table.settle();
    table.expectAtRest();
  });

  test('a reserved card comes out of the hand to be bought', () {
    late GameCard card;
    final start = () {
      final dealt = newGame(2);
      card = rules.data.card(dealt.decks[0].last);
      final deck = [...dealt.decks[0]]..removeLast();
      final without = dealt.copyWith(
        decks: [deck, dealt.decks[1], dealt.decks[2]],
      );
      return without
          .copyWith(supply: without.supply - Tokens(card.cost))
          .withCurrentPlayer(
            without.currentPlayer.copyWith(
              tokens: Tokens(card.cost),
              reserved: [card.id],
            ),
          );
    }();
    final table = Table(start);

    table.game.stage(const StagedFromReserve(0));
    expect(table.card(card.id).from, const HeldReserved(0, 0, 1));
    expect(table.card(card.id).to, const OnStage(0, faceUp: true));
    // Its own reserved card is the player's already: it cannot be reserved
    // again.
    expect(table.game.reserveMove, isNull);
    table.settle();

    table.game.clearStage();
    expect(table.motion.arriving(const HeldReserved(0, 0, 1)), 1);
    table.settle();
    table.expectAtRest();

    table.game.stage(const StagedFromReserve(0));
    table.settle();
    table.buy();
    expect(table.motion.arriving(HeldCards(0, card.bonus)), 1);
    table.settle();
    table.expectAtRest();
  });

  test('tokens handed back go from the staging area or the hand to the '
      'supply, together with those that are taken', () {
    final table = Table(
      withTokens(newGame(3), Tokens(Counts([1, 1, 1, 4, 2]))),
    );
    final game = table.game;
    final motion = table.motion;
    for (final r in [Resource.white, Resource.blue, Resource.green]) {
      game.pick(r);
    }
    table.settle();
    table.take();
    // Nothing moves while the player chooses.
    table.expectAtRest();

    // One of the white ones, and one of the red ones, of which none was
    // taken.
    game.play(ReturnTokens(Tokens(Counts([1, 0, 0, 1, 0]))));
    Sprite travelling(int kind) =>
        table.tokens(kind).singleWhere((s) => s.isTravelling(motion.now));
    expect(travelling(white).from, const AmongStaged(0, 0));
    expect(travelling(white).to, isA<InPile>());
    expect(travelling(green).to, const HeldTokens(0, green));
    expect(travelling(red).from, const HeldTokens(0, red));
    expect(travelling(red).to, isA<InPile>());
    expect(motion.isResolving, isTrue);
    table.settle();
    table.expectAtRest();
    expect(game.state.players[0].tokens.total, 10);
  });

  test('a patron goes to the player who won it, after the card that won '
      'it, and back if that turn is taken back', () {
    // Ann is one blue card short of a patron that wants 4 white and 4 blue.
    final patron = rules.data.patrons.firstWhere(
      (p) =>
          p.requirement[Resource.white] == 4 &&
          p.requirement[Resource.blue] == 4,
    );
    final needs = patron.requirement;
    final dealt = newGame(2);
    final last = needs.present.last;
    final owned = <int>[];
    late GameCard winning;
    final inDecks = {for (final deck in dealt.decks) ...deck};
    for (final r in needs.present) {
      final ofColour = [
        for (final card in rules.data.cards)
          if (card.bonus == r && inDecks.contains(card.id)) card,
      ];
      final wanted = needs[r] - (r == last ? 1 : 0);
      owned.addAll(ofColour.take(wanted).map((card) => card.id));
      if (r == last) winning = ofColour[wanted];
    }
    final decks = [
      for (final deck in dealt.decks)
        [
          for (final id in deck)
            if (!owned.contains(id) && id != winning.id) id,
        ],
    ];
    final market = [
      for (final row in dealt.market) [...row],
    ];
    final displaced = market[winning.tier - 1][0]!;
    market[winning.tier - 1][0] = winning.id;
    decks[winning.tier - 1].insert(0, displaced);
    final start = dealt
        .copyWith(
          decks: decks,
          market: market,
          patrons: dealt.patrons.contains(patron.id)
              ? dealt.patrons
              : [patron.id, ...dealt.patrons.skip(1)],
        )
        .copyWith(supply: dealt.supply - Tokens(winning.cost))
        .withCurrentPlayer(
          dealt.currentPlayer.copyWith(
            cards: owned,
            tokens: Tokens(winning.cost),
          ),
        );
    expect(rules.inconsistency(start), isNull);
    final table = Table(start);
    final motion = table.motion;

    table.game.stage(StagedFromMarket(winning.tier, 0));
    table.settle();
    expect(table.game.buyMove, isA<BuyFromMarket>());
    table.buy();

    expect(table.game.state.players[0].patrons, [patron.id]);
    final tile = motion.sprites.singleWhere(
      (s) => s.type == PieceType.patron && s.id == patron.id,
    );
    expect(tile.to, const HeldPatrons(0));
    expect(tile.isWaiting(motion.now), isTrue);
    expect(motion.arriving(const HeldPatrons(0)), 1);
    table.wait(Motion.patronDelay + ms(1));
    expect(tile.isWaiting(motion.now), isFalse);
    expect(motion.turn, 0);
    table.settle();
    table.expectAtRest();

    // Taking the turn back sends the patron back from the hand to its
    // place in the line.
    table.game.undo();
    final back = motion.sprites.singleWhere(
      (s) => s.type == PieceType.patron && s.id == patron.id,
    );
    expect(back.from, const HeldPatrons(0));
    expect(back.to, InLine(table.arrangement.patronLine.indexOf(patron.id)));
    expect(back.isTravelling(motion.now), isTrue);
    table.settle();
    table.expectAtRest();
  });

  test('what scores comes out of every hand and goes back, sorted by tier, '
      'and the hands count it all the while', () {
    final start = newGame(3);
    final data = rules.data;
    List<int> some(int tier, int count, {required bool scoring}) => data.cards
        .where((card) => card.tier == tier && (card.points > 0) == scoring)
        .map((card) => card.id)
        .where((id) => start.decks[tier - 1].contains(id))
        .take(count)
        .toList();
    final annes = [
      ...some(3, 1, scoring: true),
      ...some(1, 2, scoring: false),
      ...some(2, 3, scoring: true),
      ...some(1, 1, scoring: true),
    ];
    final table = Table(
      start.copyWith(
        patrons: start.patrons.skip(1).toList(),
        decks: [
          for (final deck in start.decks)
            [
              for (final id in deck)
                if (!annes.contains(id)) id,
            ],
        ],
        players: [
          start.players[0].copyWith(
            cards: annes,
            patrons: start.patrons.take(1).toList(),
          ),
          ...start.players.skip(1),
        ],
      ),
    );
    final game = table.game;
    final motion = table.motion;
    table.expectAtRest();
    final still = motion.sprites.length;

    void expectAllCounted() {
      expect(motion.arrivingFor(0), isEmpty);
      for (final resource in Resource.values) {
        expect(motion.arriving(HeldCards(0, resource)), 0);
      }
      expect(motion.arriving(const HeldPatrons(0)), 0);
      // It is not a move, and nobody has to wait for it.
      expect(motion.isResolving, isFalse);
    }

    game.showScores();
    for (final sprite in motion.sprites) {
      if (!sprite.isTravelling(motion.now)) continue;
      expect(sprite.end - sprite.begin, Motion.showFlight);
    }
    table.wait(ms(300));
    expect(motion.isMoving, isTrue);
    expectAllCounted();
    table.settle();
    table.expectAtRest();
    // The five cards with points and the patron, and nothing without any.
    expect(motion.sprites.length, still + 6);
    final out = {
      for (final sprite in motion.sprites)
        if (sprite.to case OnScores(:final player, :final group))
          sprite.id: (player, group, sprite.type),
    };
    for (final id in annes) {
      final card = data.card(id);
      expect(
        out[id],
        card.points > 0 ? (0, card.tier - 1, PieceType.card) : null,
      );
    }
    expect(
      motion.sprites.where(
        (sprite) =>
            sprite.type == PieceType.patron &&
            sprite.to is OnScores &&
            sprite.id == start.patrons.first,
      ),
      hasLength(1),
    );
    // Those with the most points come first in their group.
    final second = table.arrangement.scoring[0][1];
    final points = [for (final id in second) data.card(id).points];
    expect(points, [...points]..sort((a, b) => b.compareTo(a)));

    game.putAway();
    table.wait(ms(300));
    expect(motion.isMoving, isTrue);
    expectAllCounted();
    // Asked for again on their way back, they turn round where they are.
    game.showScores();
    expect(motion.sprites.length, still + 6);
    expectAllCounted();
    table.settle();
    table.expectAtRest();
    game.putAway();
    table.settle();
    table.expectAtRest();
    expect(motion.sprites.length, still);
  });

  test('a card just bought is shown among the scores although it has not '
      'landed yet', () {
    final start = newGame(4);
    // One with points, that the tokens there are can pay for.
    final card = rules.data.cards.firstWhere(
      (card) =>
          card.points > 0 &&
          start.market[card.tier - 1].contains(card.id) &&
          Resource.values.every((r) => card.cost[r] <= start.supply.colours[r]),
    );
    final slot = start.market[card.tier - 1].indexOf(card.id);
    final table = Table(withTokens(start, Tokens(card.cost)));
    table.game.stage(StagedFromMarket(card.tier, slot));
    table.settle();
    table.buy();
    table.wait(ms(200));
    expect(table.motion.arriving(HeldCards(0, card.bonus)), 1);
    table.game.showScores();
    expect(table.motion.arriving(HeldCards(0, card.bonus)), 0);
    table.settle();
    expect(table.card(card.id).to, isA<OnScores>());
    table.game.putAway();
    table.settle();
    table.expectAtRest();
  });

  test('a turn taken back sends every piece back where it was: the card '
      'bought to the market, the one dealt in its place onto its deck, and '
      'what it cost to the hand', () {
    late GameCard card;
    final start = () {
      final dealt = newGame(2);
      card = rules.data.card(dealt.market[0][0]!);
      return withTokens(dealt, Tokens(card.cost));
    }();
    final table = Table(start);
    final motion = table.motion;
    table.game.stage(const StagedFromMarket(1, 0));
    table.settle();
    table.buy();
    table.settle();
    final dealt = table.game.state.market[0][0]!;
    expect(motion.turn, 1);

    table.game.undo();
    expect(table.card(card.id).from, HeldCards(0, card.bonus));
    expect(table.card(card.id).to, const InMarket(1, 0));
    expect(table.card(dealt).to, OnDeck(1, start.decks[0].length));
    expect(table.card(dealt).leaving, isTrue);
    expect(motion.returningToDeck(1), 1);
    for (final r in card.cost.present) {
      expect(motion.arriving(HeldTokens(0, r.index)), card.cost[r]);
    }
    // The mark goes back to the player once their pieces are back.
    expect(motion.turn, 1);
    table.settle();
    expect(motion.turn, 0);
    table.expectAtRest();
  });

  test('a card reserved unseen goes back from the hand onto its deck when '
      'the turn is taken back, and the wild token back to the supply', () {
    final start = newGame(2);
    final top = start.decks[1].last;
    final table = Table(start);
    final motion = table.motion;
    table.game.stage(const StagedFromDeck(2));
    table.settle();
    table.reserve();
    table.settle();
    expect(table.game.state.players[0].reserved, [top]);

    table.game.undo();
    final card = table.card(top);
    expect(card.from, const HeldReserved(0, 0, 1));
    expect(card.to, OnDeck(2, start.decks[1].length));
    expect(card.leaving, isTrue);
    expect(motion.returningToDeck(2), 1);
    final wild = table.tokens(wildKind).singleWhere((s) => s.from != s.to);
    expect(wild.from, const HeldTokens(0, wildKind));
    expect(wild.to, const InPile(wildKind, 4));
    table.settle();
    table.expectAtRest();
    expect(motion.returningToDeck(2), 0);
    expect(
      motion.sprites.where((s) => s.type == PieceType.card && s.id == top),
      isEmpty,
    );
  });

  for (var players = 2; players <= 4; players++) {
    test('through a whole game of $players players, played hastily and '
        'with turns taken back, the sprites end every turn where the pieces '
        'are', () {
      final random = Random(40 + players);
      final table = Table(newGame(players, 3 + players));
      final game = table.game;

      // Sometimes no time passes, sometimes too little for anything to
      // arrive, sometimes plenty.
      void dawdle() {
        final pick = random.nextInt(4);
        if (pick == 1) table.wait(ms(1 + random.nextInt(150)));
        if (pick == 2) table.wait(ms(200 + random.nextInt(400)));
        if (pick == 3) table.settle();
      }

      var turns = 0;
      while (!game.state.isOver) {
        expect(++turns, lessThan(2000));
        final moves = rules.legalMoves(game.handingBack ?? game.state);
        final move = moves[random.nextInt(moves.length)];
        switch (move) {
          case TakeTokens(:final tokens):
            for (final r in tokens.present) {
              for (var i = 0; i < tokens[r]; i++) {
                game.pick(r);
                dawdle();
              }
            }
          case BuyFromMarket(:final tier, :final slot) ||
              ReserveFromMarket(:final tier, :final slot):
            // A change of mind first, now and then.
            if (random.nextBool()) {
              game.stage(StagedFromMarket(tier, (slot + 1) % marketSize));
              dawdle();
            }
            game.stage(StagedFromMarket(tier, slot));
          case ReserveFromDeck(:final tier):
            game.stage(StagedFromDeck(tier));
            if (random.nextInt(3) == 0) {
              dawdle();
              game.clearStage();
              dawdle();
              game.stage(StagedFromDeck(tier));
            }
          case BuyReserved(:final index):
            game.showReserved(game.state.current);
            dawdle();
            if (random.nextInt(3) == 0) {
              game.putAway();
              dawdle();
              game.showReserved(game.state.current);
              dawdle();
            }
            game.stage(StagedFromReserve(index));
          case ReturnTokens() || ChoosePatron() || Pass():
            break;
        }
        dawdle();
        // The move is made with the button for it, where there is one.
        final staged = switch (move) {
          TakeTokens() => game.takeMove,
          BuyFromMarket() || BuyReserved() => game.buyMove,
          ReserveFromMarket() || ReserveFromDeck() => game.reserveMove,
          ReturnTokens() || ChoosePatron() || Pass() => null,
        };
        if (staged != null) {
          expect(staged.runtimeType, move.runtimeType);
          if (move is ReserveFromMarket) {
            game.reserveInstead(true);
            dawdle();
          }
          game.play(staged);
          // Given up when it turns out that tokens have to be handed back,
          // and made again.
          if (game.handingBack != null && random.nextBool()) {
            game.cancelHandBack();
            dawdle();
            game.play(staged);
          }
        } else {
          game.play(move);
        }
        dawdle();
        // Now and then the turn is taken back, perhaps before it is over.
        if (game.canUndo && random.nextInt(8) == 0) {
          game.clearStage();
          game.undo();
          dawdle();
        }
        if (random.nextInt(3) == 0) {
          table.settle();
          table.expectAtRest();
        }
      }
      table.settle();
      table.expectAtRest();
    });
  }
}
