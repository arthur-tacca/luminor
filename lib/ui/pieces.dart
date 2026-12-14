import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'palette.dart';

/// Something on the board that can be tapped. It is announced to screen
/// readers, and to tests, by its [label]. Without [onTap] it is only
/// announced.
class Tappable extends StatelessWidget {
  const Tappable({
    super.key,
    required this.label,
    required this.child,
    this.onTap,
  });

  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}

/// Text that shrinks to fit the space it is given instead of overflowing.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    this.size = 14,
    this.colour = textColour,
    this.bold = false,
    this.alignment = Alignment.center,
  });

  final String text;
  final double size;
  final Color colour;
  final bool bold;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: size,
          height: 1.1,
          color: colour,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}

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
        final small = w < 48;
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
  const TierPips(this.tier, {super.key, required this.size});

  final int tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < tier; i++)
          Container(
            width: size,
            height: size,
            margin: EdgeInsets.symmetric(horizontal: size * 0.15),
            decoration: const BoxDecoration(
              color: dimTextColour,
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }
}

/// The back of a card, showing only its tier: a reserved card lying face
/// down or, with a [count], a whole deck.
class CardBack extends StatelessWidget {
  const CardBack({super.key, required this.tier, this.count});

  final int tier;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final empty = count == 0;
        return Opacity(
          opacity: empty ? 0.35 : 1,
          child: Container(
            decoration: BoxDecoration(
              color: empty ? null : cardBandColour,
              borderRadius: BorderRadius.circular(w * 0.1),
              border: Border.all(
                color: cardLineColour,
                width: max(1, w * 0.02),
              ),
            ),
            padding: EdgeInsets.all(w * 0.08),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TierPips(tier, size: w * 0.16),
                if (count != null) ...[
                  SizedBox(height: w * 0.08),
                  FitText(
                    '$count',
                    size: w * 0.42,
                    colour: dimTextColour,
                    bold: true,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A patron: its points and the bonuses it requires. A wide tile sets them
/// side by side; an upright one puts the requirement underneath.
class PatronTile extends StatelessWidget {
  const PatronTile(this.patron, {super.key, this.chosen = false});

  final Patron patron;

  /// Drawn with a bright outline, as the one picked.
  final bool chosen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final needs = patron.requirement.present;
        final wide = w > h * 1.3;
        // Upright, up to three requirements sit in one row and four go two
        // by two. Lying down, they are all in one row.
        final perRow = wide || needs.length <= 3 ? needs.length : 2;
        final rows = (needs.length / perRow).ceil();
        final chipH = wide ? h * 0.62 : min(h * 0.5 / rows, w * 0.3);
        final chipW = chipH / 1.25;
        final points = Text(
          '${patron.points}',
          style: TextStyle(
            fontSize: wide ? h * 0.56 : h * 0.28,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: textColour,
          ),
        );
        final requirement = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < rows; row++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in needs.skip(row * perRow).take(perRow))
                    Padding(
                      padding: const EdgeInsets.all(1),
                      child: BonusChip(
                        resource: r,
                        count: patron.requirement[r],
                        width: chipW,
                        height: chipH,
                      ),
                    ),
                ],
              ),
          ],
        );
        return Container(
          decoration: BoxDecoration(
            color: cardColour,
            borderRadius: BorderRadius.circular(min(w, h) * 0.12),
            border: Border.all(
              color: chosen ? accentColour : cardLineColour,
              width: chosen ? max(2.5, w * 0.03) : max(1, min(w, h) * 0.02),
            ),
          ),
          padding: EdgeInsets.all(min(w, h) * 0.08),
          alignment: Alignment.center,
          // Drawn at its natural size and shrunk if the tile is too small.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: wide
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      points,
                      SizedBox(width: h * 0.14),
                      requirement,
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      points,
                      SizedBox(height: h * 0.04),
                      requirement,
                    ],
                  ),
          ),
        );
      },
    );
  }
}

/// A plain rectangular button drawn to whatever size it is given.
class BoardButton extends StatelessWidget {
  const BoardButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.text,
    this.strong = false,
  });

  /// What the button does, for screen readers and tests.
  final String label;

  /// Null when the button cannot be used right now.
  final VoidCallback? onTap;
  final IconData? icon;
  final String? text;

  /// Drawn filled in, as the thing to press next.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fill = strong && enabled ? accentColour : backgroundColour;
    final ink = strong && enabled ? inkColour : textColour;
    return Tappable(
      label: label,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          return Opacity(
            opacity: enabled ? 1 : 0.4,
            child: Container(
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(
                horizontal: h * 0.2,
                vertical: h * 0.12,
              ),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(h * 0.2),
                border: Border.all(
                  color: strong && enabled ? accentColour : cardLineColour,
                  width: 1.5,
                ),
              ),
              child: icon != null
                  ? Icon(icon, size: h * 0.6, color: ink)
                  : FitText(
                      text ?? label,
                      size: h * 0.42,
                      colour: ink,
                      bold: true,
                    ),
            ),
          );
        },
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
