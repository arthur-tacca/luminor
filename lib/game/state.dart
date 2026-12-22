import 'resource.dart';

/// What the game is waiting for.
enum Phase {
  /// The current player must take one action.
  action,

  /// The current player holds too many tokens and must hand some back.
  returnTokens,

  /// Several patrons qualify and the current player must pick one.
  choosePatron,

  /// The game has finished.
  gameOver,
}

/// One player's holdings.
class PlayerState {
  PlayerState({
    required this.name,
    this.tokens = Tokens.none,
    List<int> cards = const [],
    List<int> reserved = const [],
    List<int> patrons = const [],
  }) : cards = List.unmodifiable(cards),
       reserved = List.unmodifiable(reserved),
       patrons = List.unmodifiable(patrons);

  factory PlayerState.fromJson(Object? json) {
    final map = json as Map<String, dynamic>;
    return PlayerState(
      name: map['name'] as String,
      tokens: Tokens.fromJson(map['tokens']),
      cards: _ints(map['cards']),
      reserved: _ints(map['reserved']),
      patrons: _ints(map['patrons']),
    );
  }

  final String name;
  final Tokens tokens;

  /// Ids of the cards bought, in the order they were bought.
  final List<int> cards;

  /// Ids of the cards set aside to buy later, in the order they were taken.
  final List<int> reserved;

  /// Ids of the patrons received.
  final List<int> patrons;

  PlayerState copyWith({
    Tokens? tokens,
    List<int>? cards,
    List<int>? reserved,
    List<int>? patrons,
  }) => PlayerState(
    name: name,
    tokens: tokens ?? this.tokens,
    cards: cards ?? this.cards,
    reserved: reserved ?? this.reserved,
    patrons: patrons ?? this.patrons,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'tokens': tokens.toJson(),
    'cards': cards,
    'reserved': reserved,
    'patrons': patrons,
  };
}

/// The whole game at one moment. A state never changes: applying a move
/// produces a new one.
class GameState {
  GameState({
    required List<PlayerState> players,
    required this.firstPlayer,
    required this.current,
    required this.phase,
    required this.supply,
    required List<List<int>> decks,
    required List<List<int?>> market,
    required List<int> patrons,
    this.finalRound = false,
    this.passesInARow = 0,
  }) : players = List.unmodifiable(players),
       decks = List.unmodifiable([
         for (final deck in decks) List<int>.unmodifiable(deck),
       ]),
       market = List.unmodifiable([
         for (final row in market) List<int?>.unmodifiable(row),
       ]),
       patrons = List.unmodifiable(patrons);

  factory GameState.fromJson(Object? json) {
    final map = json as Map<String, dynamic>;
    return GameState(
      players: [
        for (final entry in map['players'] as List) PlayerState.fromJson(entry),
      ],
      firstPlayer: (map['firstPlayer'] as num).toInt(),
      current: (map['current'] as num).toInt(),
      phase: Phase.values.byName(map['phase'] as String),
      supply: Tokens.fromJson(map['supply']),
      decks: [for (final deck in map['decks'] as List) _ints(deck)],
      market: [
        for (final row in map['market'] as List)
          [for (final id in row as List) (id as num?)?.toInt()],
      ],
      patrons: _ints(map['patrons']),
      finalRound: map['finalRound'] as bool,
      passesInARow: (map['passesInARow'] as num).toInt(),
    );
  }

  final List<PlayerState> players;

  /// Index of the player who took the first turn.
  final int firstPlayer;

  /// Index of the player whose turn it is.
  final int current;

  final Phase phase;

  /// Tokens that no player holds.
  final Tokens supply;

  /// The face-down cards of each tier, tier 1 first. The last id in a list is
  /// the top of that deck.
  final List<List<int>> decks;

  /// The face-up cards of each tier, tier 1 first. A slot is null once its
  /// deck has run out and its card has been taken.
  final List<List<int?>> market;

  /// Ids of the patrons nobody has received yet.
  final List<int> patrons;

  /// True once a player has reached the target: the game then ends when the
  /// round is complete.
  final bool finalRound;

  /// How many turns in a row have been skipped for want of a legal action.
  final int passesInARow;

  PlayerState get currentPlayer => players[current];

  bool get isOver => phase == Phase.gameOver;

  /// Whether [player] has had their last turn: the final round has been
  /// played as far as them, and past them.
  bool hasFinished(int player) {
    int place(int index) => (index - firstPlayer) % players.length;
    return finalRound && (isOver || place(player) < place(current));
  }

  GameState copyWith({
    List<PlayerState>? players,
    int? current,
    Phase? phase,
    Tokens? supply,
    List<List<int>>? decks,
    List<List<int?>>? market,
    List<int>? patrons,
    bool? finalRound,
    int? passesInARow,
  }) => GameState(
    players: players ?? this.players,
    firstPlayer: firstPlayer,
    current: current ?? this.current,
    phase: phase ?? this.phase,
    supply: supply ?? this.supply,
    decks: decks ?? this.decks,
    market: market ?? this.market,
    patrons: patrons ?? this.patrons,
    finalRound: finalRound ?? this.finalRound,
    passesInARow: passesInARow ?? this.passesInARow,
  );

  /// This state with the current player replaced by [player].
  GameState withCurrentPlayer(PlayerState player) => copyWith(
    players: [
      for (var i = 0; i < players.length; i++)
        i == current ? player : players[i],
    ],
  );

  Map<String, Object?> toJson() => {
    'players': [for (final player in players) player.toJson()],
    'firstPlayer': firstPlayer,
    'current': current,
    'phase': phase.name,
    'supply': supply.toJson(),
    'decks': decks,
    'market': market,
    'patrons': patrons,
    'finalRound': finalRound,
    'passesInARow': passesInARow,
  };
}

List<int> _ints(Object? json) => [
  for (final value in json as List) (value as num).toInt(),
];
