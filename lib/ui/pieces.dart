import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'controls.dart';
import 'palette.dart';

/// A round token of one colour with a number or letter on it.
class TokenDot extends StatelessWidget {
  const TokenDot({
    super.key,
    required this.colour,
    required this.size,
    this.text = '',
    this.faded = false,
  });

  /// A token of [resource], or a wild token when it is null.
  TokenDot.of(
    Resource? resource, {
    super.key,
    required this.size,
    this.text = '',
    this.faded = false,
  }) : colour = resource == null ? wildColour : colourOf(resource);

  final Color colour;
  final double size;
  final String text;

  /// Drawn dimly, for an amount of zero.
  final bool faded;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: faded ? 0.28 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
        child: text.isEmpty
            ? null
            : Padding(
                padding: EdgeInsets.all(size * 0.1),
                child: FitText(
                  text,
                  size: size * 0.64,
                  colour: inkColour,
                  bold: true,
                ),
              ),
      ),
    );
  }
}

/// A few tokens one over another, of no colour. Stands for tokens of any
/// kind.
class TokenPile extends StatelessWidget {
  const TokenPile({super.key, required this.size, required this.behind});

  /// How high it is.
  final double size;

  /// The colour of what is behind it, which shows between the tokens.
  final Color behind;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * 1.7,
    height: size,
    child: Stack(
      children: [
        for (var i = 0; i < 3; i++)
          Positioned(
            left: size * 0.35 * i,
            width: size,
            height: size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: dimTextColour,
                shape: BoxShape.circle,
                border: Border.all(color: behind, width: size * 0.09),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A small card-shaped chip of one colour with a number on it. Stands for
/// cards owned: a player's bonuses, or what a patron requires.
class BonusChip extends StatelessWidget {
  const BonusChip({
    super.key,
    required this.resource,
    required this.count,
    required this.width,
    required this.height,
  });

  final Resource resource;
  final int count;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: count == 0 ? 0.28 : 1,
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        padding: EdgeInsets.all(min(width, height) * 0.08),
        decoration: BoxDecoration(
          color: colourOf(resource),
          borderRadius: BorderRadius.circular(min(width, height) * 0.14),
        ),
        child: FitText(
          '$count',
          size: min(height * 0.7, width * 0.8),
          colour: inkColour,
          bold: true,
        ),
      ),
    );
  }
}

/// The face of a card: its points, the resource it gives a bonus of, and what
/// it costs.
class CardFace extends StatelessWidget {
  const CardFace(this.card, {super.key});

  final GameCard card;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final band = h * 0.25;
        // A very small card has no room for a lettered dot, so its whole band
        // takes the colour of its bonus instead.
        final small = w < 45;
        final costs = [
          for (final r in Resource.values)
            if (card.cost[r] > 0) r,
        ];
        // Costs sit two to a row at the bottom, the fuller row lowest, and
        // are drawn as large as two rows allow.
        final upper = costs.length > 2 ? costs.length - 2 : 0;
        final dot = min(w * 0.4, (h - band - w * 0.12) / 2.2);
        Widget row(Iterable<Resource> resources) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final r in resources)
              Padding(
                padding: EdgeInsets.only(right: dot * 0.08, top: dot * 0.08),
                child: TokenDot.of(r, size: dot, text: '${card.cost[r]}'),
              ),
          ],
        );

        return Container(
          decoration: BoxDecoration(
            color: cardColour,
            borderRadius: BorderRadius.circular(w * 0.08),
            border: Border.all(color: cardLineColour, width: max(1, w * 0.015)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                height: band,
                child: Container(
                  color: small ? colourOf(card.bonus) : cardBandColour,
                  padding: EdgeInsets.symmetric(horizontal: w * 0.08),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SizedBox(
                        width: w * 0.4,
                        child: card.points == 0
                            ? null
                            : FitText(
                                '${card.points}',
                                size: band * 0.82,
                                colour: small ? inkColour : textColour,
                                bold: true,
                                alignment: Alignment.centerLeft,
                              ),
                      ),
                      if (!small)
                        TokenDot.of(
                          card.bonus,
                          size: band * 0.76,
                          text: initialOf(card.bonus),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: w * 0.07,
                bottom: w * 0.06,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (upper > 0) row(costs.take(upper)),
                    row(costs.skip(upper)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A row of small dots showing a tier: one dot for tier 1, three for tier 3.
class TierPips extends StatelessWidget {
  const TierPips(
    this.tier, {
    super.key,
    required this.size,
    this.direction = Axis.horizontal,
    this.colour = dimTextColour,
  });

  final int tier;
  final double size;
  final Axis direction;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    return Flex(
      direction: direction,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < tier; i++)
          Container(
            width: size,
            height: size,
            margin: EdgeInsets.all(size * 0.15),
            decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
          ),
      ],
    );
  }
}

/// The back of a card, showing only its tier.
class CardBack extends StatelessWidget {
  const CardBack({super.key, required this.tier});

  final int tier;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cardBandColour,
            borderRadius: BorderRadius.circular(w * 0.08),
            border: Border.all(color: cardLineColour, width: max(1, w * 0.02)),
          ),
          padding: EdgeInsets.all(w * 0.08),
          child: TierPips(tier, size: w * 0.16),
        );
      },
    );
  }
}

/// The back of a reserved card in a hand, showing its tier too. The dots are
/// down the left edge, which is all that is seen of a card that has another
/// over it in a fan.
class HeldCardBack extends StatelessWidget {
  const HeldCardBack({super.key, required this.tier});

  final int tier;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Container(
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: heldCardColour,
            borderRadius: BorderRadius.circular(w * 0.12),
            border: Border.all(
              color: heldCardLineColour,
              width: max(1, w * 0.05),
            ),
          ),
          padding: EdgeInsets.only(left: w * 0.1),
          child: TierPips(
            tier,
            size: w * 0.2,
            direction: Axis.vertical,
            colour: textColour,
          ),
        );
      },
    );
  }
}

/// A patron: its points, and to the right of them the bonuses it requires.
///
/// The tile is square wherever it is shown, and what is on it is always in
/// the same places. Everything is as large as it is because the most that a
/// patron requires is four kinds of bonus, two in each of two rows.
class PatronTile extends StatelessWidget {
  const PatronTile(this.patron, {super.key, this.chosen = false});

  final Patron patron;

  /// Drawn with a bright outline, as the one picked.
  final bool chosen;

  /// How many bonuses there are in a row, and how large each is, as a share
  /// of the width of the tile.
  static const int _perRow = 2;
  static const double _chipWidth = 0.26;
  static const double _chipHeight = 0.33;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.maxWidth;
            final needs = patron.requirement.present;
            // Two are one above the other, so that there are always two rows.
            final perRow = needs.length <= _perRow ? 1 : _perRow;
            return Container(
              decoration: BoxDecoration(
                color: cardColour,
                borderRadius: BorderRadius.circular(side * 0.12),
                border: Border.all(
                  color: chosen ? accentColour : cardLineColour,
                  width: chosen ? max(2.5, side * 0.03) : max(1, side * 0.02),
                ),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: side * 0.26,
                    child: FitText(
                      '${patron.points}',
                      size: side * 0.44,
                      bold: true,
                    ),
                  ),
                  SizedBox(width: side * 0.04),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < needs.length; i += perRow)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final r in needs.skip(i).take(perRow))
                              Padding(
                                padding: EdgeInsets.all(side * 0.015),
                                child: BonusChip(
                                  resource: r,
                                  count: patron.requirement[r],
                                  width: side * _chipWidth,
                                  height: side * _chipHeight,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A card in words, for screen readers and tests.
String describeCard(GameCard card) {
  final cost = [
    for (final r in Resource.values)
      if (card.cost[r] > 0) '${card.cost[r]} ${r.name}',
  ].join(' ');
  return 'tier ${card.tier} ${card.bonus.name} card, '
      '${card.points} points, costs $cost';
}

/// A patron in words, for screen readers and tests.
String describePatron(Patron patron) {
  final needs = [
    for (final r in Resource.values)
      if (patron.requirement[r] > 0) '${patron.requirement[r]} ${r.name}',
  ].join(' ');
  return '${patron.points} points, requires $needs';
}

/// A pile of tokens in words, for screen readers and tests.
String describeTokens(Tokens tokens) => [
  for (final r in Resource.values)
    if (tokens.colours[r] > 0) '${tokens.colours[r]} ${r.name}',
  if (tokens.wild > 0) '${tokens.wild} wild',
].join(' ');
