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
    this.filled = false,
  });

  /// A token of [resource], or a wild token when it is null.
  TokenDot.of(
    Resource? resource, {
    super.key,
    required this.size,
    this.text = '',
    this.faded = false,
    this.filled = false,
  }) : colour = resource == null ? wildColour : colourOf(resource);

  final Color colour;
  final double size;
  final String text;

  /// Drawn dimly, for an amount of zero.
  final bool faded;

  /// With a number as large as there is room for, so that it can be read on a
  /// small one.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: faded ? 0.28 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          border: rimOf(colour, size),
        ),
        child: text.isEmpty
            ? null
            : Padding(
                padding: EdgeInsets.all(size * 0.1),
                child: FitText(
                  text,
                  size: size * (filled ? 0.88 : 0.64),
                  colour: figureColour,
                  outline: figureLineOn(colour),
                  bold: true,
                  figures: filled,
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
    this.filled = false,
  });

  final Resource resource;
  final int count;
  final double width;
  final double height;

  /// With a number as large as there is room for, so that it can be read on a
  /// low one.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colour = colourOf(resource);
    final corners = BorderRadius.circular(min(width, height) * 0.14);
    return Opacity(
      opacity: count == 0 ? 0.28 : 1,
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        padding: EdgeInsets.all(min(width, height) * 0.08),
        decoration: BoxDecoration(color: colour, borderRadius: corners),
        foregroundDecoration: BoxDecoration(
          borderRadius: corners,
          border: rimOf(colour, min(width, height)),
        ),
        child: FitText(
          '$count',
          size: filled
              ? min(height * 1.12, width)
              : min(height * 0.7, width * 0.8),
          colour: figureColour,
          outline: figureLineOn(colour),
          bold: true,
          figures: filled,
        ),
      ),
    );
  }
}

/// The face of a card: its points, the resource it gives a bonus of, and what
/// it costs.
///
/// The first two are in a strip along the top. The cost goes up the left
/// side, and the rest is kept clear for a picture.
class CardFace extends StatelessWidget {
  const CardFace(this.card, {super.key});

  final GameCard card;

  /// How large each token of the cost is, the space between two and how far
  /// they are from the edges, as shares of the width of the card. Three go
  /// one above another under the strip.
  static const double _cost = 0.28;
  static const double _costGap = 0.03;
  static const double _costEdge = 0.05;
  static const int _costsUp = 3;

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
        // Few cards cost four kinds. The last is beside the lowest of the
        // others, so that none has to be smaller for it.
        Widget cost(Resource r) => TokenDot.of(
          r,
          size: w * _cost,
          text: '${card.cost[r]}',
          filled: true,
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
                                colour: small ? figureColour : textColour,
                                outline: small
                                    ? figureLineOn(colourOf(card.bonus))
                                    : null,
                                bold: true,
                                alignment: Alignment.centerLeft,
                              ),
                      ),
                      if (!small)
                        TokenDot.of(
                          card.bonus,
                          size: band * 0.76,
                          text: card.bonus.initial,
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: w * _costEdge,
                bottom: w * _costEdge,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: w * _costGap,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: w * _costGap,
                      children: [for (final r in costs.take(_costsUp)) cost(r)],
                    ),
                    for (final r in costs.skip(_costsUp)) cost(r),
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

/// A patron: the bonuses it requires, up the left side, and its points in the
/// bottom right corner. The rest is kept clear for a picture.
///
/// The tile is square wherever it is shown, and what is on it is always in
/// the same places.
class PatronTile extends StatelessWidget {
  const PatronTile(this.patron, {super.key, this.chosen = false});

  final Patron patron;

  /// Drawn with a bright outline, as the one picked.
  final bool chosen;

  /// How large each of the bonuses is, the space between two and how far they
  /// are from the edges, as shares of the width of the tile. Three
  /// go one above another; were a patron to require four kinds, those would
  /// be lower.
  static const double _chipWidth = 0.27;
  static const double _chipHeight = 0.27;
  static const double _chipGap = 0.03;
  static const double _edge = 0.05;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.maxWidth;
            final needs = patron.requirement.present;
            final line = chosen ? max(2.5, side * 0.03) : max(1.0, side * 0.02);
            final gap = side * _chipGap;
            final room = side - 2 * line - 2 * side * _edge;
            final high = min(
              side * _chipHeight,
              (room - (needs.length - 1) * gap) / needs.length,
            );
            return Container(
              decoration: BoxDecoration(
                color: cardColour,
                borderRadius: BorderRadius.circular(side * 0.12),
                border: Border.all(
                  color: chosen ? accentColour : cardLineColour,
                  width: line,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: side * _edge,
                    bottom: side * _edge,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: gap,
                      children: [
                        for (final r in needs)
                          BonusChip(
                            resource: r,
                            count: patron.requirement[r],
                            width: side * _chipWidth,
                            height: max(0, high),
                            filled: true,
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    right: side * (_edge + 0.03),
                    bottom: side * (_edge + 0.03),
                    child: FitText(
                      '${patron.points}',
                      size: side * 0.44,
                      bold: true,
                      figures: true,
                    ),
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
