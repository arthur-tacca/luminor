import 'dart:convert';

import 'resource.dart';

/// The number of card tiers. Tier 1 is the cheapest.
const int tierCount = 3;

/// A card that players buy. Once bought it gives a permanent discount of one
/// [bonus] resource, and its [points] count towards winning.
class GameCard {
  const GameCard({
    required this.id,
    required this.tier,
    required this.bonus,
    required this.points,
    required this.cost,
  });

  final int id;
  final int tier;
  final Resource bonus;
  final int points;
  final Counts cost;
}

/// A patron joins the first player whose bonuses reach its [requirement].
class Patron {
  const Patron({
    required this.id,
    required this.points,
    required this.requirement,
  });

  final int id;
  final int points;
  final Counts requirement;
}

/// How the table is laid out for a given number of players.
class Setup {
  const Setup({
    required this.players,
    required this.tokensPerResource,
    required this.wildTokens,
    required this.patrons,
  });

  final int players;
  final int tokensPerResource;
  final int wildTokens;

  /// How many patrons are put out at the start.
  final int patrons;
}

/// Everything the rules need to know about the cards, patrons and set-up.
///
/// The data lives in three small tables under `assets/data/`. [GameData.parse]
/// reads their text; a mistake in a table is reported with its file and line.
class GameData {
  GameData({
    required List<GameCard> cards,
    required List<Patron> patrons,
    required List<Setup> setups,
  }) : cards = List.unmodifiable(cards),
       patrons = List.unmodifiable(patrons),
       _cardsById = {for (final card in cards) card.id: card},
       _patronsById = {for (final patron in patrons) patron.id: patron},
       _setups = {for (final setup in setups) setup.players: setup} {
    _check(cards.isNotEmpty, 'there are no cards');
    _check(_cardsById.length == cards.length, 'two cards share an id');
    _check(_patronsById.length == patrons.length, 'two patrons share an id');
    _check(_setups.length == setups.length, 'a player count is set up twice');
    for (var tier = 1; tier <= tierCount; tier++) {
      _check(cards.any((c) => c.tier == tier), 'tier $tier has no cards');
    }
    for (final setup in setups) {
      _check(
        setup.patrons <= patrons.length,
        'the set-up for ${setup.players} players needs ${setup.patrons} '
        'patrons but only ${patrons.length} exist',
      );
    }
  }

  /// Reads the three data tables from their text.
  factory GameData.parse({
    required String cards,
    required String patrons,
    required String setup,
  }) {
    final costColumns = [for (final r in Resource.values) r.name];
    Counts counts(_Row row) =>
        Counts([for (final column in costColumns) row.number(column)]);

    return GameData(
      cards: [
        for (final row in _readTable('cards.csv', cards, [
          'id',
          'tier',
          'bonus',
          'points',
          ...costColumns,
        ]))
          GameCard(
            id: row.number('id'),
            tier: row.numberIn('tier', 1, tierCount),
            bonus:
                Resource.values.asNameMap()[row.text('bonus')] ??
                row.fail('"${row.text('bonus')}" is not a resource'),
            points: row.number('points'),
            cost: row.atLeastOne(counts(row), 'a card must cost something'),
          ),
      ],
      patrons: [
        for (final row in _readTable('patrons.csv', patrons, [
          'id',
          'points',
          ...costColumns,
        ]))
          Patron(
            id: row.number('id'),
            points: row.number('points'),
            requirement: row.atLeastOne(
              counts(row),
              'a patron must require something',
            ),
          ),
      ],
      setups: [
        for (final row in _readTable('setup.csv', setup, [
          'players',
          'tokens_per_resource',
          'wild_tokens',
          'patrons',
        ]))
          Setup(
            players: row.numberIn('players', 2, 99),
            tokensPerResource: row.numberIn('tokens_per_resource', 1, 99),
            wildTokens: row.number('wild_tokens'),
            patrons: row.number('patrons'),
          ),
      ],
    );
  }

  final List<GameCard> cards;
  final List<Patron> patrons;
  final Map<int, GameCard> _cardsById;
  final Map<int, Patron> _patronsById;
  final Map<int, Setup> _setups;

  GameCard card(int id) => _cardsById[id]!;

  Patron patron(int id) => _patronsById[id]!;

  bool hasCard(int id) => _cardsById.containsKey(id);

  bool hasPatron(int id) => _patronsById.containsKey(id);

  /// The player counts a game can be set up for, smallest first.
  List<int> get playerCounts => _setups.keys.toList()..sort();

  Setup setupFor(int players) =>
      _setups[players] ??
      (throw ArgumentError('No set-up for $players players'));

  /// A short code that changes whenever the data does. A saved game records
  /// it, so that a game saved with other data is not resumed.
  late final String fingerprint = _fingerprint();

  String _fingerprint() {
    // Small modular arithmetic only: the result has to be the same whether
    // the app was compiled to WebAssembly, to JavaScript or to native code.
    var hash = 7;
    void mix(int value) => hash = (hash * 31 + value + 1) % 1000003;
    void mixCounts(Counts counts) {
      for (final r in Resource.values) {
        mix(counts[r]);
      }
    }

    for (final card in cards) {
      mix(card.id);
      mix(card.tier);
      mix(card.bonus.index);
      mix(card.points);
      mixCounts(card.cost);
    }
    for (final patron in patrons) {
      mix(patron.id);
      mix(patron.points);
      mixCounts(patron.requirement);
    }
    for (final players in playerCounts) {
      final setup = _setups[players]!;
      mix(players);
      mix(setup.tokensPerResource);
      mix(setup.wildTokens);
      mix(setup.patrons);
    }
    return '${cards.length}-${patrons.length}-$hash';
  }

  static void _check(bool condition, String message) {
    if (!condition) throw FormatException('Game data: $message');
  }
}

/// One data line of a table, with what is needed to report a mistake in it.
class _Row {
  _Row(this.file, this.line, this._cells);

  final String file;
  final int line;
  final Map<String, String> _cells;

  String text(String column) => _cells[column]!;

  /// A whole number of zero or more.
  int number(String column) {
    final value = int.tryParse(text(column));
    if (value == null || value < 0) {
      fail('"$column" must be a whole number, not "${text(column)}"');
    }
    return value;
  }

  int numberIn(String column, int lowest, int highest) {
    final value = number(column);
    if (value < lowest || value > highest) {
      fail('"$column" must be between $lowest and $highest, not $value');
    }
    return value;
  }

  Counts atLeastOne(Counts counts, String message) =>
      counts.isZero ? fail(message) : counts;

  Never fail(String message) =>
      throw FormatException('$file line $line: $message');
}

/// Reads a small comma-separated table: a header line, then a line per row.
/// Blank lines and lines starting with `#` are skipped.
List<_Row> _readTable(String file, String text, List<String> columns) {
  final rows = <_Row>[];
  final lines = const LineSplitter().convert(text);
  var headerSeen = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final cells = [for (final cell in line.split(',')) cell.trim()];
    if (!headerSeen) {
      if (cells.join(',') != columns.join(',')) {
        throw FormatException(
          '$file line ${i + 1}: the first line must be "${columns.join(',')}"',
        );
      }
      headerSeen = true;
      continue;
    }
    if (cells.length != columns.length) {
      throw FormatException(
        '$file line ${i + 1}: expected ${columns.length} values, '
        'found ${cells.length}',
      );
    }
    rows.add(
      _Row(file, i + 1, {
        for (var c = 0; c < columns.length; c++) columns[c]: cells[c],
      }),
    );
  }
  if (!headerSeen) throw FormatException('$file: the table is empty');
  return rows;
}
