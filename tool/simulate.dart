// Plays many games between simple computer players and reports how the card
// set behaves: how long games last, where the points come from, which cards
// and patrons get used. It is a tuning aid for the data in assets/data/ and
// is not part of the app.
//
//   dart run tool/simulate.dart                 1000 games each for 2, 3 and 4 players
//   dart run tool/simulate.dart --games 5000    more games
//   dart run tool/simulate.dart --players 2     one player count only
//   dart run tool/simulate.dart --data <dir>    another folder of data tables
//   dart run tool/simulate.dart --cards         also list how often each card is bought

import 'dart:io';
import 'dart:math';

import 'package:luminor/game/game.dart';

void main(List<String> args) {
  String? option(String name) {
    final at = args.indexOf(name);
    return at >= 0 && at + 1 < args.length ? args[at + 1] : null;
  }

  final dir = option('--data') ?? 'assets/data';
  final games = int.parse(option('--games') ?? '1000');
  final seed = int.parse(option('--seed') ?? '1');
  final only = option('--players');
  final data = GameData.parse(
    cards: File('$dir/cards.csv').readAsStringSync(),
    patrons: File('$dir/patrons.csv').readAsStringSync(),
    setup: File('$dir/setup.csv').readAsStringSync(),
  );
  final rules = Rules(data);
  stdout.writeln(
    '${data.cards.length} cards '
    '(${[for (var t = 1; t <= tierCount; t++) data.cards.where((c) => c.tier == t).length].join('/')}), '
    '${data.patrons.length} patrons, from $dir',
  );

  final bought = <int, int>{};
  final seen = <int, int>{};
  for (final players in data.playerCounts) {
    if (only != null && int.parse(only) != players) continue;
    final report = Report(rules, players);
    for (var game = 0; game < games; game++) {
      report.add(playGame(rules, players, Random(seed * 100003 + game)));
    }
    report.print();
    report.bought.forEach((id, n) => bought[id] = (bought[id] ?? 0) + n);
    report.seen.forEach((id, n) => seen[id] = (seen[id] ?? 0) + n);
  }

  if (args.contains('--cards')) {
    stdout.writeln('\nHow often each card is bought once it has been dealt:');
    for (final card in data.cards) {
      final cost = [
        for (final r in Resource.values)
          if (card.cost[r] > 0) '${card.cost[r]}${r.name[0]}',
      ].join(' ');
      final rate = 100 * (bought[card.id] ?? 0) / max(1, seen[card.id] ?? 0);
      stdout.writeln(
        '  #${card.id.toString().padLeft(3)} tier ${card.tier} '
        '${card.bonus.name.padRight(6)} ${card.points} pts  '
        '${cost.padRight(16)} ${rate.toStringAsFixed(0).padLeft(3)}%',
      );
    }
  }
}

/// What happened in one game.
class GameResult {
  GameResult(this.end, this.turns, this.exhausted, this.handBacks, this.dealt);

  /// True when the game was cut short because it was going nowhere.
  bool get stalled => !end.isOver;

  final GameState end;

  /// Turns taken by each player.
  final int turns;

  /// Which decks ran out, tier 1 first.
  final List<bool> exhausted;

  final int handBacks;

  /// Ids of every card that was face up at some point.
  final Set<int> dealt;
}

GameResult playGame(Rules rules, int players, Random random) {
  var state = rules.newGame(
    names: [for (var i = 0; i < players; i++) 'P$i'],
    random: random,
  );
  final bots = [for (var i = 0; i < players; i++) Bot(rules, random)];
  final dealt = <int>{};
  var turns = 0;
  var handBacks = 0;
  while (!state.isOver) {
    dealt.addAll(state.market.expand((row) => row).nonNulls);
    if (state.phase == Phase.returnTokens) handBacks++;
    final mover = state.current;
    state = rules.apply(state, bots[mover].choose(state));
    if (state.isOver || state.current != mover) turns++;
    if (turns > 400 * players) break;
  }
  return GameResult(
    state,
    turns ~/ players,
    [for (final deck in state.decks) deck.isEmpty],
    handBacks,
    dealt,
  );
}

/// A simple computer player. It picks the card that gives the most for the
/// fewest turns of saving, then buys it, collects tokens for it, or reserves
/// it. Each bot is given slightly different tastes so that games vary.
class Bot {
  Bot(this.rules, this.random)
    : pointsTaste = 0.7 + random.nextDouble() * 0.8,
      bonusTaste = 0.7 + random.nextDouble() * 0.8,
      patience = 0.6 + random.nextDouble() * 0.3;

  final Rules rules;
  final Random random;
  final double pointsTaste;
  final double bonusTaste;

  /// How much worse an affordable card may be than the best target before
  /// the bot buys it rather than keep saving.
  final double patience;

  Move choose(GameState state) {
    switch (state.phase) {
      case Phase.choosePatron:
        return ChoosePatron(rules.qualifyingPatrons(state).first);
      case Phase.returnTokens:
        return _handBack(state);
      case Phase.gameOver:
        throw StateError('The game is over');
      case Phase.action:
        return _act(state);
    }
  }

  Move _act(GameState state) {
    final player = state.currentPlayer;
    final options = <_Option>[
      for (var tier = 1; tier <= tierCount; tier++)
        for (var slot = 0; slot < marketSize; slot++)
          if (state.market[tier - 1][slot] case final id?)
            _weigh(state, id, BuyFromMarket(tier, slot), (tier, slot)),
      for (var i = 0; i < player.reserved.length; i++)
        _weigh(state, player.reserved[i], BuyReserved(i), null),
    ]..sort((a, b) => b.score.compareTo(a.score));
    if (options.isEmpty) return _anything(state);

    final target = options.first;
    final ready = options.where((o) => o.turns == 0).firstOrNull;
    if (ready != null && ready.score >= target.score * patience) {
      return ready.buy;
    }

    // Save up for the target: take the tokens that help most.
    Counts? best;
    var bestUse = 0.0;
    for (final take in rules.tokenChoices(state)) {
      var use = 0.0;
      for (final r in Resource.values) {
        use += min(take[r], target.short[r]);
        if (options.length > 1) use += 0.3 * min(take[r], options[1].short[r]);
      }
      // Tokens that would only have to be handed back are worth nothing.
      final room = tokenLimit - player.tokens.total;
      if (take.total > room) use -= 0.6 * (take.total - room);
      if (use > bestUse) {
        bestUse = use;
        best = take;
      }
    }

    // Reserving secures a valuable card and brings a wild token.
    final where = target.inMarket;
    final worthHolding =
        where != null &&
        rules.hasRoomToReserve(state) &&
        rules.data.card(target.cardId).points >= 2 &&
        target.turns >= 2 &&
        player.reserved.length < 2;
    if (worthHolding &&
        (best == null || bestUse < 2 || random.nextInt(4) == 0)) {
      return ReserveFromMarket(where.$1, where.$2);
    }
    if (best != null) return TakeTokens(best);
    if (ready != null) return ready.buy;
    if (where != null && rules.hasRoomToReserve(state)) {
      return ReserveFromMarket(where.$1, where.$2);
    }
    return _anything(state);
  }

  /// Works out how much a card is worth to the current player and how many
  /// turns of collecting tokens it is away.
  _Option _weigh(GameState state, int id, Move buy, (int, int)? inMarket) {
    final player = state.currentPlayer;
    final card = rules.data.card(id);
    final have = rules.bonuses(player);

    // What is still to collect once tokens in hand are counted, with wild
    // tokens covering the largest gaps.
    final owed = [
      for (final r in Resource.values) max(0, card.cost[r] - have[r]),
    ];
    final short = [
      for (final r in Resource.values)
        max(0, owed[r.index] - player.tokens.colours[r]),
    ];
    var wild = player.tokens.wild;
    final gaps = [...short];
    while (wild > 0 && gaps.any((g) => g > 0)) {
      gaps[gaps.indexOf(gaps.reduce(max))]--;
      wild--;
    }
    final missing = gaps.fold(0, (a, b) => a + b);
    var turns = (missing + 2) ~/ 3;
    for (final r in Resource.values) {
      final gap = gaps[r.index];
      if (gap == 0) continue;
      final pile = state.supply.colours[r];
      // One a turn from a small pile, two a turn from a big one, and a long
      // wait for tokens that somebody else is holding.
      final reach = pile >= takeTwoMinimumPile ? (gap + 1) ~/ 2 : gap;
      turns = max(turns, reach + 3 * max(0, gap - pile));
    }
    // A card that costs more than a hand can hold needs more bonuses first.
    if (owed.fold(0, (a, b) => a + b) > tokenLimit) turns += 40;
    if (player.tokens.total + missing > tokenLimit) turns += 1;

    // Points matter more as the game goes on; bonuses matter more early.
    final progress = rules.points(player) / targetPoints;
    var worth = card.points * pointsTaste * (0.8 + 1.6 * progress);
    var demand = 0;
    for (final row in state.market) {
      for (final other in row.nonNulls) {
        final cost = rules.data.card(other).cost;
        if (cost[card.bonus] > have[card.bonus]) demand++;
      }
    }
    worth += bonusTaste * (1.3 - progress) * (0.6 + 0.12 * demand);
    for (final patronId in state.patrons) {
      final need = rules.data.patron(patronId).requirement;
      if (need[card.bonus] > have[card.bonus]) {
        var left = 0;
        for (final r in Resource.values) {
          left += max(0, need[r] - have[r]);
        }
        worth += 1.5 / left;
      }
    }
    return _Option(
      id,
      buy,
      inMarket,
      Counts(short),
      turns,
      worth / (turns + 1.2),
    );
  }

  Move _handBack(GameState state) {
    // Keep what the best target still needs; give back the rest.
    final player = state.currentPlayer;
    final have = rules.bonuses(player);
    final ids = [
      ...state.market.expand((row) => row).nonNulls,
      ...player.reserved,
    ];
    final ranked = [for (final id in ids) _weigh(state, id, const Pass(), null)]
      ..sort((a, b) => b.score.compareTo(a.score));
    final needed = List.filled(Resource.values.length, 0);
    if (ranked.isNotEmpty) {
      final cost = rules.data.card(ranked.first.cardId).cost;
      for (final r in Resource.values) {
        needed[r.index] = max(0, cost[r] - have[r]);
      }
    }
    double loss(Tokens back) {
      var total = back.wild * 100.0;
      for (final r in Resource.values) {
        final kept = player.tokens.colours[r] - back.colours[r];
        total += 10.0 * max(0, needed[r.index] - kept) + back.colours[r];
      }
      return total;
    }

    final options = rules.legalMoves(state).cast<ReturnTokens>();
    return options.reduce((a, b) => loss(a.tokens) <= loss(b.tokens) ? a : b);
  }

  Move _anything(GameState state) {
    final moves = rules.legalMoves(state);
    return moves[random.nextInt(moves.length)];
  }
}

class _Option {
  _Option(
    this.cardId,
    this.buy,
    this.inMarket,
    this.short,
    this.turns,
    this.score,
  );

  final int cardId;
  final Move buy;

  /// Tier and slot, when the card is in the market.
  final (int, int)? inMarket;

  /// Coloured tokens still to collect, before wild tokens.
  final Counts short;
  final int turns;
  final double score;
}

/// Adds up the results of many games with the same number of players.
class Report {
  Report(this.rules, this.players);

  final Rules rules;
  final int players;
  final results = <GameResult>[];
  final bought = <int, int>{};
  final seen = <int, int>{};

  void add(GameResult result) {
    results.add(result);
    for (final id in result.dealt) {
      seen[id] = (seen[id] ?? 0) + 1;
    }
    for (final player in result.end.players) {
      for (final id in player.cards) {
        bought[id] = (bought[id] ?? 0) + 1;
      }
    }
  }

  void print() {
    final n = results.length;
    double mean(num Function(GameResult) of) =>
        results.map(of).fold<num>(0, (a, b) => a + b) / n;
    String f(double value) => value.toStringAsFixed(1);
    String pct(double value) => '${(100 * value).toStringAsFixed(0)}%';

    final turns = [for (final r in results) r.turns]..sort();
    final data = rules.data;
    double perPlayer(num Function(PlayerState) of) =>
        mean((r) => r.end.players.map(of).fold<num>(0, (a, b) => a + b)) /
        players;
    double winner(num Function(PlayerState) of) => mean((r) {
      final w = rules.winners(r.end).first;
      return of(r.end.players[w]);
    });

    stdout.writeln(
      '\n$players players, $n games'
      '${results.any((r) => r.stalled) ? ', of which ${results.where((r) => r.stalled).length} went nowhere and were cut short' : ''}',
    );
    stdout.writeln(
      '  turns each: mean ${f(mean((r) => r.turns))}, '
      'middle half ${turns[n ~/ 4]}-${turns[3 * n ~/ 4]}, '
      'range ${turns.first}-${turns.last}',
    );
    stdout.writeln(
      '  winner: ${f(winner(rules.points))} points from '
      '${f(winner((p) => p.cards.length))} cards and '
      '${f(winner((p) => p.patrons.length))} patrons; '
      'everyone: ${f(perPlayer(rules.points))} points',
    );
    for (var tier = 1; tier <= tierCount; tier++) {
      final cards = perPlayer(
        (p) => p.cards.where((id) => data.card(id).tier == tier).length,
      );
      final points = perPlayer(
        (p) => p.cards
            .where((id) => data.card(id).tier == tier)
            .fold<int>(0, (a, id) => a + data.card(id).points),
      );
      stdout.writeln(
        '  tier $tier: ${f(cards)} cards and ${f(points)} points each, '
        'deck ran out in ${pct(mean((r) => r.exhausted[tier - 1] ? 1 : 0))} of games',
      );
    }
    final patronPoints = perPlayer(
      (p) => p.patrons.fold<int>(0, (a, id) => a + data.patron(id).points),
    );
    stdout.writeln(
      '  patrons: ${f(mean((r) => r.end.players.fold<int>(0, (a, p) => a + p.patrons.length)))} '
      'taken per game of ${data.setupFor(players).patrons}, '
      '${f(patronPoints)} points each; '
      'games with none taken ${pct(mean((r) => r.end.players.every((p) => p.patrons.isEmpty) ? 1 : 0))}',
    );
    final taken = <int, int>{};
    final out = <int, int>{};
    for (final r in results) {
      for (final id in r.end.patrons) {
        out[id] = (out[id] ?? 0) + 1;
      }
      for (final p in r.end.players) {
        for (final id in p.patrons) {
          taken[id] = (taken[id] ?? 0) + 1;
          out[id] = (out[id] ?? 0) + 1;
        }
      }
    }
    final shapes = <String, List<int>>{};
    for (final patron in data.patrons) {
      final shape = ([
        for (final r in Resource.values)
          if (patron.requirement[r] > 0) patron.requirement[r],
      ]..sort((a, b) => b.compareTo(a))).join('+');
      final entry = shapes.putIfAbsent(shape, () => [0, 0]);
      entry[0] += taken[patron.id] ?? 0;
      entry[1] += out[patron.id] ?? 0;
    }
    stdout.writeln(
      '  patron shapes taken when out: '
      '${shapes.entries.map((e) => '${e.key} ${pct(e.value[0] / max(1, e.value[1]))}').join(', ')}',
    );
    stdout.writeln(
      '  reserved cards left unbought: ${f(perPlayer((p) => p.reserved.length))} each; '
      'hand-backs per game ${f(mean((r) => r.handBacks))}; '
      'ended with nobody able to move ${pct(mean((r) => r.end.passesInARow >= players ? 1 : 0))}',
    );
    final seats = List.filled(players, 0.0);
    for (final r in results) {
      final w = rules.winners(r.end);
      for (final i in w) {
        // Seat 0 is whoever went first.
        seats[(i - r.end.firstPlayer + players) % players] += 1 / w.length;
      }
    }
    stdout.writeln(
      '  wins by seat, first player first: ${seats.map((s) => pct(s / n)).join(' ')}',
    );
  }
}
