import 'dart:math';
import 'dart:ui';

import '../game/game.dart';

/// Where everything on the game screen goes, for a given screen size.
///
/// The players are stacked down the left in turn order. The token supply runs
/// down the right edge under the menu button. Between them, the patrons lie
/// along the top; below them is the market, with the staging area for the
/// current move on its right, next to the supply. Nothing ever scrolls: the
/// cards are simply made as large as the space allows.
class BoardLayout {
  BoardLayout(Size size, {required int playerCount, required int patronCount}) {
    final w = size.width;
    final h = size.height;
    final pad = max(4.0, (h * 0.015).roundToDouble());
    gap = max(4.0, (h * 0.012).roundToDouble());
    final innerH = h - 2 * pad;

    // Right edge: the menu button, then the five piles and the wild pile.
    final pile = max(
      8.0,
      min(76.0, ((innerH - 6 * gap) / 6.7).floorToDouble()),
    );
    final menuH = (pile * 0.7).floorToDouble();
    final supplyW = pile + 6;
    final supplyX = w - pad - supplyW;
    menu = Rect.fromLTWH(supplyX, pad, supplyW, menuH);
    piles = [
      for (var i = 0; i < Resource.values.length + 1; i++)
        Rect.fromLTWH(
          supplyX + 3,
          pad + menuH + gap + i * (pile + gap),
          pile,
          pile,
        ),
    ];

    // Left edge: the players.
    final playersW = (w * 0.365)
        .clamp(min(300.0, w * 0.45), 520.0)
        .roundToDouble();
    final panelH = ((innerH - (playerCount - 1) * gap) / playerCount)
        .floorToDouble();
    panels = [
      for (var i = 0; i < playerCount; i++)
        Rect.fromLTWH(pad, pad + i * (panelH + gap), playersW, panelH),
    ];

    // In between: the patrons in a strip along the top.
    final middleX = pad + playersW + gap;
    final middleW = max(8.0, supplyX - gap - middleX);
    final patronH = (h * 0.1).clamp(30.0, 84.0).roundToDouble();
    final patronW = max(
      8.0,
      min(
        (middleW - (patronCount - 1) * gap) / patronCount,
        patronH * 2.6,
      ).floorToDouble(),
    );
    patrons = [
      for (var i = 0; i < patronCount; i++)
        Rect.fromLTWH(middleX + i * (patronW + gap), pad, patronW, patronH),
    ];

    // Below the patrons: the market (per tier a deck and four cards, the top
    // tier in the top row) and, on its right, the staging area, which is one
    // card wide. Cards keep one shape and are as large as fits both ways.
    final top = pad + patronH + gap;
    final areaH = h - pad - top;
    const shape = 0.72;
    final cardW = max(
      8.0,
      min(
        (areaH - (tierCount - 1) * gap) / tierCount * shape,
        (middleW - (marketSize + 3) * gap) / (marketSize + 0.55 + 1),
      ).floorToDouble(),
    );
    final cardH = (cardW / shape).floorToDouble();
    card = Size(cardW, cardH);
    final deckW = (cardW * 0.55).floorToDouble();
    final stagingW = cardW + 2 * gap;
    final stagingX = supplyX - gap - stagingW;

    final marketW = stagingX - gap - middleX;
    final gridW = deckW + marketSize * (cardW + gap);
    final gridH = tierCount * cardH + (tierCount - 1) * gap;
    final x0 = middleX + ((marketW - gridW) / 2).floorToDouble();
    final y0 = top + ((areaH - gridH) / 2).floorToDouble();
    double rowY(int tier) => y0 + (tierCount - tier) * (cardH + gap);
    // The staging area stands beside the market's rows, exactly as tall.
    staging = Rect.fromLTWH(stagingX, y0, stagingW, gridH);
    decks = [
      for (var tier = 1; tier <= tierCount; tier++)
        Rect.fromLTWH(x0, rowY(tier), deckW, cardH),
    ];
    cards = [
      for (var tier = 1; tier <= tierCount; tier++)
        [
          for (var slot = 0; slot < marketSize; slot++)
            Rect.fromLTWH(
              x0 + deckW + gap + slot * (cardW + gap),
              rowY(tier),
              cardW,
              cardH,
            ),
        ],
    ];
  }

  /// The space left between neighbouring things.
  late final double gap;

  /// One panel per player, in turn order.
  late final List<Rect> panels;

  /// The deck of each tier, tier 1 first.
  late final List<Rect> decks;

  /// The market slots of each tier, tier 1 first.
  late final List<List<Rect>> cards;

  /// The size of a card in the market.
  late final Size card;

  late final List<Rect> patrons;

  /// Where the current move is put together before it is confirmed.
  late final Rect staging;

  late final Rect menu;

  /// The supply piles: the five resources in order, then the wild tokens.
  late final List<Rect> piles;
}
