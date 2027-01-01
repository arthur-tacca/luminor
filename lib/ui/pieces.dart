import 'arrangement.dart';

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'controls.dart';
import 'looks/look.dart';
import 'looks/looks.dart';
import 'pulse.dart';

/// A token as a symbol: round, in the colour of what it is a token of, with a
/// number on it.
class TokenDot extends StatelessWidget {
  const TokenDot(
    this.resource, {
    super.key,
    required this.size,
    this.text = '',
    this.faded = false,
    this.filled = false,
    this.held = false,
  });

  /// What it is a token of, or null for a wild one.
  final Resource? resource;
  final double size;
  final String text;

  /// Drawn as one there are none of, for an amount of zero.
  final bool faded;

  /// With a number as large as there is room for, so that it can be read on a
  /// small one.
  final bool filled;

  /// In a hand, where some looks have it otherwise. The number is larger still, as the
  /// hands are small. Where there are none there is no number at all, so that what
  /// somebody has is seen at once.
  final bool held;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(context);
    final ink = held
        ? look.heldCount(resource)
        : look.count(resource, lit: !faded);
    // The size of the number, and the room round it, as shares of the whole.
    final (number, edge) = switch (this) {
      TokenDot(held: true) => (0.95, 0.04),
      TokenDot(filled: true) => (0.88, 0.1),
      _ => (0.64, 0.1),
    };
    return Opacity(
      opacity: faded ? look.unlit : 1,
      child: SizedBox.square(
        dimension: size,
        child: Drawn(
          (look, canvas, size) => held
              ? look.heldDot(canvas, size, resource, lit: !faded)
              : look.dot(canvas, size, resource, lit: !faded),
          of: (resource, faded, held),
          child: text.isEmpty || held && faded
              ? null
              : Center(
                  child: Padding(
                    padding: EdgeInsets.all(size * edge),
                    child: FitText(
                      text,
                      size: size * number,
                      colour: ink.colour,
                      outline: ink.line,
                      bold: true,
                      figures: held || filled,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// A few tokens one over another, of no colour. Stands for tokens of any
/// kind.
class TokenPile extends StatelessWidget {
  const TokenPile({super.key, required this.size});

  /// How high it is.
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * 1.7,
    height: size,
    child: Drawn((look, canvas, size) => look.anyTokens(canvas, size)),
  );
}

/// A small card-shaped chip of one colour with a number on it. Stands for
/// cards owned: a player's bonuses, or what a patron requires. The number is as
/// large as there is room for, so that it can be read on a low one.
class BonusChip extends StatelessWidget {
  const BonusChip({
    super.key,
    required this.resource,
    required this.count,
    required this.width,
    required this.height,
    this.held = false,
  });

  final Resource resource;
  final int count;
  final double width;
  final double height;

  /// As in [TokenDot.held].
  final bool held;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(context);
    final lit = count > 0;
    final ink = held
        ? look.heldCount(resource)
        : look.count(resource, lit: lit);
    return Opacity(
      opacity: lit ? 1 : look.unlit,
      child: SizedBox(
        width: width,
        height: height,
        child: Drawn(
          (look, canvas, size) => held
              ? look.heldChip(canvas, size, resource, lit: lit)
              : look.chip(canvas, size, resource, lit: lit),
          of: (resource, lit, held),
          child: held && !lit
              ? null
              : Center(
                  child: Padding(
                    padding: EdgeInsets.all(
                      min(width, height) * (held ? 0.04 : 0.08),
                    ),
                    child: FitText(
                      '$count',
                      size: held ? height * 0.9 : min(height * 1.12, width),
                      colour: ink.colour,
                      outline: ink.line,
                      bold: true,
                      figures: true,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// The face of a card: its points, the resource it gives a bonus of, and what
/// it costs.
///
/// The first two are in a strip along the top, the resource as its symbol. The
/// cost goes up the left side, and the rest is kept clear for a picture. The
/// look draws all that is under them.
class CardFace extends StatelessWidget {
  const CardFace(this.card, {super.key, this.light, this.heldUp = false});

  final GameCard card;

  /// The number of the light on it ([Place.light]), if there are other cards
  /// beside it.
  final int? light;

  /// As in [Look.cardLine].
  final bool heldUp;

  /// How large each token of the cost is, the space between two and how far
  /// they are from the edges, as shares of the width of the card. Three go
  /// one above another under the strip.
  static const double _cost = 0.28;
  static const double _costGap = 0.03;
  static const double _costEdge = 0.05;
  static const int _costsUp = 3;

  @override
  Widget build(BuildContext context) {
    final points = lookOf(context).cardPoints;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final band = h * 0.25;
        final costs = [
          for (final r in Resource.values)
            if (card.cost[r] > 0) r,
        ];
        // Few cards cost four kinds. The last is beside the lowest of the
        // others, so that none has to be smaller for it.
        Widget cost(Resource r) =>
            TokenDot(r, size: w * _cost, text: '${card.cost[r]}', filled: true);

        return Drawn(
          (look, canvas, size) {
            look.cardFace(canvas, size, card, band);
            look.cardLine(canvas, size, heldUp: heldUp);
          },
          of: (card, band, heldUp),
          child: Padding(
            // Room for a line round the card.
            padding: EdgeInsets.all(max(1, w * 0.015)),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  right: 0,
                  height: band,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: w * 0.07),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SizedBox(
                          width: w * 0.4,
                          child: card.points == 0
                              ? null
                              : FitText(
                                  '${card.points}',
                                  size: band * 0.86,
                                  colour: points.colour,
                                  outline: points.line,
                                  bold: true,
                                  alignment: Alignment.centerLeft,
                                ),
                        ),
                        Emblem(
                          card.bonus,
                          size: band * 0.86,
                          light: light ?? looseLights,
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
                        children: [
                          for (final r in costs.take(_costsUp)) cost(r),
                        ],
                      ),
                      for (final r in costs.skip(_costsUp)) cost(r),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// What stands on a card for the resource that it gives. In a look that has
/// lights it is one, and can go up and down as those in the tokens do.
class Emblem extends StatelessWidget {
  const Emblem(
    this.resource, {
    super.key,
    required this.size,
    required this.light,
  });

  final Resource resource;
  final double size;

  /// The number of the light that it is.
  final int light;

  @override
  Widget build(BuildContext context) {
    final lights = Pulsing.lightsOf(context);
    if (lights == null || !lights.cards) {
      return Drawn(
        (look, canvas, size) => look.emblem(canvas, size, resource),
        of: resource,
        size: Size.square(size),
      );
    }
    return Drawn(
      (look, canvas, size) =>
          look.litEmblem(canvas, size, resource, lights.strengthOf(light)),
      of: (resource, light),
      again: lights,
      size: Size.square(size),
    );
  }
}

/// The back of a card, showing only its tier.
class CardBack extends StatelessWidget {
  const CardBack({super.key, required this.tier});

  final int tier;

  @override
  Widget build(BuildContext context) => Drawn(
    (look, canvas, size) => look.cardBack(canvas, size, tier),
    of: tier,
  );
}

/// The back of a card the way it is in a draw pile, where it stands on its edge.
class DeckFace extends StatelessWidget {
  const DeckFace({super.key, required this.tier, required this.out});

  final int tier;

  /// How much of its width is out of the table.
  final double out;

  @override
  Widget build(BuildContext context) => Drawn(
    (look, canvas, size) => look.deckFace(canvas, size, tier, out),
    of: (tier, out),
    size: Size.infinite,
  );
}

/// The back of a reserved card in a hand, showing its tier too.
class HeldCardBack extends StatelessWidget {
  const HeldCardBack({super.key, required this.tier});

  final int tier;

  @override
  Widget build(BuildContext context) => Drawn(
    (look, canvas, size) => look.heldCardBack(canvas, size, tier),
    of: tier,
  );
}

/// A patron: the bonuses it requires, up the left side, and its points in the
/// bottom right corner. The rest is kept clear for a picture.
///
/// The tile is square wherever it is shown, and what is on it is always in
/// the same places.
class PatronTile extends StatelessWidget {
  const PatronTile(this.patron, {super.key, this.chosen = false});

  final Patron patron;

  /// Drawn as the one picked out of several.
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
    final points = lookOf(context).tilePoints;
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
            return Drawn(
              (look, canvas, size) =>
                  look.patronTile(canvas, size, patron, chosen: chosen),
              of: (patron, chosen),
              child: Padding(
                // Room for a line round the tile.
                padding: EdgeInsets.all(line),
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
                        colour: points.colour,
                        outline: points.line,
                        bold: true,
                        figures: true,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// How many there are of each resource in words, as they are in [look].
String _counted(Counts counts, Look look) => [
  for (final r in Resource.values)
    if (counts[r] > 0) '${counts[r]} ${look.wordFor(r)}',
].join(' ');

/// A card in words, for screen readers and tests.
String describeCard(GameCard card, [Look? look]) {
  look ??= defaultLook;
  return 'tier ${card.tier} ${look.wordFor(card.bonus)} card, '
      '${card.points} points, costs ${_counted(card.cost, look)}';
}

/// A patron in words, for screen readers and tests. What it is called is not
/// among them ([Look.patronWord]).
String describePatron(Patron patron, [Look? look]) =>
    '${patron.points} points, '
    'requires ${_counted(patron.requirement, look ?? defaultLook)}';

/// A word as it is at the beginning of what is read out.
String capitalised(String word) =>
    '${word[0].toUpperCase()}${word.substring(1)}';
