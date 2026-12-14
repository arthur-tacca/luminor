import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';

/// The data the app ships with, read straight from the asset files.
GameData shippedData() => GameData.parse(
  cards: File('assets/data/cards.csv').readAsStringSync(),
  patrons: File('assets/data/patrons.csv').readAsStringSync(),
  setup: File('assets/data/setup.csv').readAsStringSync(),
);

const _cards = '''
id,tier,bonus,points,red,orange,green,blue,purple
1,1,red,0,0,2,1,0,0
2,2,orange,2,0,0,0,5,0
3,3,purple,4,3,0,0,6,0
''';

const _patrons = '''
id,points,red,orange,green,blue,purple
1,3,4,0,0,0,3
''';

const _setup = '''
players,tokens_per_resource,wild_tokens,patrons
2,4,5,1
''';

void main() {
  group('the shipped data', () {
    final data = shippedData();

    test('has cards in every tier and is set up for two to four players', () {
      for (var tier = 1; tier <= tierCount; tier++) {
        expect(
          data.cards.where((c) => c.tier == tier).length,
          greaterThanOrEqualTo(marketSize),
        );
      }
      expect(data.playerCounts, [2, 3, 4]);
      for (final players in data.playerCounts) {
        expect(
          data.setupFor(players).patrons,
          lessThanOrEqualTo(data.patrons.length),
        );
      }
    });

    test('treats every resource alike', () {
      // Moving every resource one step round the ring must give the same set
      // of cards and patrons, so that no resource is better than another.
      Counts turned(Counts counts) => Counts([
        for (final r in Resource.values)
          counts[Resource.values[(r.index + 4) % 5]],
      ]);
      String card(int tier, Resource bonus, int points, Counts cost) =>
          '$tier ${bonus.name} $points ${cost.toJson()}';

      final cards = [
        for (final c in data.cards) card(c.tier, c.bonus, c.points, c.cost),
      ]..sort();
      final turnedCards = [
        for (final c in data.cards)
          card(
            c.tier,
            Resource.values[(c.bonus.index + 1) % 5],
            c.points,
            turned(c.cost),
          ),
      ]..sort();
      expect(turnedCards, cards);

      final patrons = [
        for (final p in data.patrons) '${p.points} ${p.requirement.toJson()}',
      ]..sort();
      final turnedPatrons = [
        for (final p in data.patrons)
          '${p.points} ${turned(p.requirement).toJson()}',
      ]..sort();
      expect(turnedPatrons, patrons);
    });

    test('has no two identical cards', () {
      final seen = <String>{};
      for (final c in data.cards) {
        expect(
          seen.add('${c.tier} ${c.bonus.name} ${c.points} ${c.cost.toJson()}'),
          isTrue,
          reason: 'card ${c.id} repeats another card',
        );
      }
    });

    test('costs and points rise with the tier', () {
      double average(int tier, num Function(GameCard) of) {
        final cards = data.cards.where((c) => c.tier == tier);
        return cards.map(of).reduce((a, b) => a + b) / cards.length;
      }

      for (var tier = 1; tier < tierCount; tier++) {
        expect(
          average(tier, (c) => c.cost.total),
          lessThan(average(tier + 1, (c) => c.cost.total)),
        );
        expect(
          average(tier, (c) => c.points),
          lessThan(average(tier + 1, (c) => c.points)),
        );
      }
    });

    test('tier 1 cards can be bought with tokens alone', () {
      // In the smallest game a resource has this many coloured tokens, and
      // wild tokens can make up the rest.
      final setup = data.setupFor(data.playerCounts.first);
      for (final c in data.cards.where((c) => c.tier == 1)) {
        var wildNeeded = 0;
        for (final r in Resource.values) {
          if (c.cost[r] > setup.tokensPerResource) {
            wildNeeded += c.cost[r] - setup.tokensPerResource;
          }
        }
        expect(
          wildNeeded,
          lessThanOrEqualTo(setup.wildTokens),
          reason: 'card ${c.id}',
        );
        expect(
          c.cost.total,
          lessThanOrEqualTo(tokenLimit),
          reason: 'card ${c.id}',
        );
      }
    });

    test('has a fingerprint that follows the data', () {
      expect(data.fingerprint, shippedData().fingerprint);
      final other = GameData.parse(
        cards: _cards,
        patrons: _patrons,
        setup: _setup,
      );
      expect(other.fingerprint, isNot(data.fingerprint));
    });
  });

  group('reading the tables', () {
    test('reads cards, patrons and set-ups', () {
      final data = GameData.parse(
        cards: _cards,
        patrons: _patrons,
        setup: _setup,
      );
      expect(data.cards, hasLength(3));
      final card = data.card(3);
      expect(card.tier, 3);
      expect(card.bonus, Resource.purple);
      expect(card.points, 4);
      expect(card.cost, Counts([3, 0, 0, 6, 0]));
      expect(data.patron(1).requirement, Counts([4, 0, 0, 0, 3]));
      expect(data.patron(1).points, 3);
      expect(data.setupFor(2).tokensPerResource, 4);
      expect(data.setupFor(2).wildTokens, 5);
      expect(data.setupFor(2).patrons, 1);
      expect(() => data.setupFor(3), throwsArgumentError);
    });

    test('skips blank lines and comments, and allows spaces', () {
      final data = GameData.parse(
        cards: '# the cards\n\n${_cards.replaceAll(',', ' , ')}\n# end\n',
        patrons: _patrons,
        setup: _setup,
      );
      expect(data.cards, hasLength(3));
    });

    void rejects(String what, {String? cards, String? patrons, String? setup}) {
      test('rejects $what', () {
        expect(
          () => GameData.parse(
            cards: cards ?? _cards,
            patrons: patrons ?? _patrons,
            setup: setup ?? _setup,
          ),
          throwsFormatException,
        );
      });
    }

    rejects('a wrong header', cards: _cards.replaceFirst('tier', 'level'));
    rejects('an empty table', patrons: '\n# nothing\n');
    rejects('a line with too few values', cards: '${_cards}4,1,red,0,1\n');
    rejects(
      'a value that is not a number',
      cards: _cards.replaceFirst(',5,', ',x,'),
    );
    rejects('a negative number', cards: _cards.replaceFirst(',5,', ',-5,'));
    rejects(
      'an unknown resource',
      cards: _cards.replaceFirst('2,2,orange', '2,2,teal'),
    );
    rejects(
      'a tier that does not exist',
      cards: _cards.replaceFirst('3,3,purple', '3,4,purple'),
    );
    rejects(
      'a card that costs nothing',
      cards: '${_cards}4,1,red,0,0,0,0,0,0\n',
    );
    rejects('two cards with one id', cards: '${_cards}3,1,red,0,1,0,0,0,0\n');
    rejects(
      'a missing tier',
      cards: _cards.replaceFirst('3,3,purple', '3,2,purple'),
    );
    rejects(
      'more patrons than exist',
      setup: _setup.replaceFirst('2,4,5,1', '2,4,5,2'),
    );
    rejects(
      'a game for one player',
      setup: _setup.replaceFirst('2,4,5,1', '1,4,5,1'),
    );

    test('says where the mistake is', () {
      expect(
        () => GameData.parse(
          cards: _cards.replaceFirst('2,2,orange', '2,2,teal'),
          patrons: _patrons,
          setup: _setup,
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('cards.csv line 3'), contains('teal')),
          ),
        ),
      );
    });
  });
}
