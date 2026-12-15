import 'dart:math';
import 'dart:ui';

import '../game/game.dart';
import 'arrangement.dart';
import 'camera.dart';

/// The shape of a card: its width over its height.
const double cardShape = 0.72;

/// Where the light comes from: how far to the right and towards the viewer
/// the shadow of a thing lies, for each unit of its height.
const Offset lightSlant = Offset(0.3, 0.42);

/// Where a piece is, and how it is turned. Places are measured on the table,
/// as on a plan; the [Camera] says where on the screen that is.
class Pose {
  const Pose(
    this.centre, {
    this.scale = 1,
    this.turned = 0,
    this.tilt = 0,
    this.lift = 0,
    this.ground = 0,
    this.opacity = 1,
  });

  /// The point of the table its middle is over.
  final Offset centre;

  /// Its size, as a multiple of the size it has lying on the table.
  final double scale;

  /// For a card: 0 is face up, 1 is face down, and in between it is turning
  /// over.
  final double turned;

  /// How far it is turned on the table, in radians.
  final double tilt;

  /// How high its underside is above the table.
  final double lift;

  /// How high above the table the thing is that it would lie on if it came
  /// straight down: the top of the pile underneath. Its shadow falls there.
  final double ground;

  final double opacity;

  /// The pose [progress] of the way from [a] to [b]. A travelling piece
  /// rises and comes down again, at most [hop] high; a card that has to turn
  /// over does so in the air.
  static Pose between(Pose a, Pose b, double progress, {required double hop}) {
    final eased = _ease(progress);
    final distance = (b.centre - a.centre).distance;
    final fade = a.opacity < b.opacity
        ? (progress / 0.3).clamp(0.0, 1.0)
        : ((progress - 0.7) / 0.3).clamp(0.0, 1.0);
    return Pose(
      Offset.lerp(a.centre, b.centre, eased)!,
      scale: lerpDouble(a.scale, b.scale, eased)!,
      turned: lerpDouble(
        a.turned,
        b.turned,
        _ease(((progress - 0.15) / 0.7).clamp(0.0, 1.0)),
      )!,
      tilt: lerpDouble(a.tilt, b.tilt, eased)!,
      lift:
          lerpDouble(a.lift, b.lift, progress)! +
          min(hop, distance * 0.35) * sin(pi * progress),
      ground: lerpDouble(a.ground, b.ground, progress)!,
      opacity: lerpDouble(a.opacity, b.opacity, fade)!,
    );
  }

  /// Slow away, quick across, slow to land.
  static double _ease(double t) =>
      t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2;
}

/// Where everything on the game screen goes, for a given screen size.
///
/// The hands are compact panels, flat on the screen and kept apart from the
/// table: stacked down the left side or, on a squarer screen where that
/// leaves the cards more room, in a row along the bottom. The rest of the
/// screen is the [view] of the table, which the [camera] shows in
/// perspective.
///
/// The table itself is laid out flat, as on a plan, from its far left
/// corner. The patrons lie along the far edge. Nearer than them is the
/// market, a deck and four cards for each tier, with the staging area on its
/// right. The token supply runs down the right edge. Nothing ever scrolls:
/// the cards are made as large as the view allows.
class BoardLayout {
  BoardLayout(Size size, {required int playerCount, required int patronCount}) {
    final w = size.width;
    final h = size.height;
    final pad = max(4.0, (h * 0.015).roundToDouble());
    gap = max(4.0, (h * 0.012).roundToDouble());
    // The symbols in a hand grow with the screen up to a comfortable size,
    // and only on a really large screen beyond it.
    final unitCap = max((h * 0.085).clamp(27.0, 46.0), h * 0.06);
    final inner = Rect.fromLTRB(pad, pad, w - pad, h - pad);
    final between = (playerCount - 1) * gap;

    // Hands down the left side. A panel that is tall enough can be narrow,
    // with the reserved cards under the columns. That leaves the table more
    // room, and is chosen unless it makes the symbols smaller for no gain.
    final sideH = max(
      8.0,
      min(
        (inner.height - between) / playerCount,
        PanelLayout.tallest * unitCap,
      ).floorToDouble(),
    );
    Rect besideHands(double width) => Rect.fromLTRB(
      inner.left + width + gap,
      inner.top,
      inner.right,
      inner.bottom,
    );
    ({double width, double unit, _Fit fit}) atSideWith(double wanted) {
      final most = min(wanted, w * 0.38).ceilToDouble();
      final panel = PanelLayout(Size(most, sideH), unitCap: unitCap);
      final width = min(most, panel.contentWidth.ceilToDouble());
      return (
        width: width,
        unit: panel.unit,
        fit: _Fit(Camera.roomIn(besideHands(width).size), gap, h),
      );
    }

    final widths = PanelLayout.widthsFor(sideH, unitCap: unitCap);
    var side = atSideWith(widths.first);
    for (final width in widths.skip(1)) {
      final narrow = atSideWith(width);
      final cards = narrow.fit.cardWidth / side.fit.cardWidth;
      if (cards > 1.06 || (cards >= 1 && narrow.unit >= side.unit * 0.95)) {
        side = narrow;
      }
    }
    final sideW = side.width;
    final atSide = side.fit;

    // Hands in a row along the bottom, each as low as its width lets it be.
    final rowW = max(
      8.0,
      ((inner.width - between) / playerCount).floorToDouble(),
    );
    final rowH = min(
      PanelLayout.heightFor(rowW, unitCap: unitCap),
      h * 0.4,
    ).ceilToDouble();
    final aboveHands = Rect.fromLTRB(
      inner.left,
      inner.top,
      inner.right,
      inner.bottom - rowH - gap,
    );

    final atBottom = _Fit(Camera.roomIn(aboveHands.size), gap, h);
    handsBelow = atBottom.cardWidth > atSide.cardWidth * 1.08;
    panels = [
      for (var i = 0; i < playerCount; i++)
        handsBelow
            ? Rect.fromLTWH(
                inner.left + i * (rowW + gap),
                inner.bottom - rowH,
                rowW,
                rowH,
              )
            : Rect.fromLTWH(
                inner.left,
                inner.top + i * (sideH + gap),
                sideW,
                sideH,
              ),
    ];
    hand = PanelLayout(panels.first.size, unitCap: unitCap);
    view = handsBelow ? aboveHands : besideHands(sideW);
    _layTable(handsBelow ? atBottom : atSide, patronCount);
  }

  /// The share of a card's height left between the rows of the market, so
  /// that a full deck does not stand in front of the row behind it.
  static const double _deckRoom = 0.07;

  /// How much higher each card makes a deck, as a share of a card's height.
  /// This is about what a real card measures.
  static const double _ply = 0.0034;

  /// The room left beside the decks, as a share of a card's width. Whatever
  /// stands up at the edge of the table is seen leaning outward, and a full
  /// deck must not lean out of the view.
  static const double _leanRoom = 0.08;

  // ---- On the screen

  /// Whether the hands are in a row along the bottom, rather than down the
  /// left side.
  late final bool handsBelow;

  /// One panel for each player's hand, in turn order.
  late final List<Rect> panels;

  /// Where things are inside a panel. All the panels are alike.
  late final PanelLayout hand;

  /// The part of the screen in which the table is seen.
  late final Rect view;

  /// How the table is seen in it.
  late final Camera camera;

  /// The menu button: in the far right corner of the view, where the table
  /// leaves room for it.
  late final Rect menu;

  // ---- On the table, measured flat from its far left corner

  /// All of the table that anything lies on.
  late final Rect table;

  /// The space left between neighbouring things.
  late final double gap;

  /// The size of a card, and how thick a card lying by itself is drawn.
  /// That is thicker than life, or its edge would not show at all.
  late final Size card;
  late final double cardThickness;

  /// Where each deck stands, tier 1 first.
  late final List<Rect> decks;

  /// The market slots of each tier, tier 1 first.
  late final List<List<Rect>> cards;

  /// The patron tiles, and how thick they are.
  late final List<Rect> patrons;
  late final double patronThickness;

  /// The staging area: where the current move is put together before it is
  /// confirmed.
  late final Rect mat;

  /// The parts of the staging area, from the far end: whose move it is, the
  /// staged card, the tokens that go with it, a note, and the two buttons.
  late final Rect matCaption;
  late final Rect matCard;
  late final Rect matTokens;
  late final Rect matNote;
  late final Rect confirm;
  late final Rect cancel;

  /// The room for each supply pile: the five resources in order, then the
  /// wild tokens.
  late final List<Rect> piles;

  /// How wide a token is, and how thick.
  late final double token;
  late final double tokenThickness;

  Size get tokenSize => Size.square(token);

  Size get patronSize => patrons.first.size;

  /// How high a deck of this many cards stands.
  double deckThickness(int cards) =>
      cards <= 0 ? 0 : cardThickness + (cards - 1) * card.height * _ply;

  void _layTable(_Fit fit, int patronCount) {
    final room = fit.room;
    final cardW = fit.cardWidth;
    final cardH = (cardW / cardShape).floorToDouble();
    card = Size(cardW, cardH);
    cardThickness = max(1.6, cardH * 0.02);

    // The rows of the market, with room between them for the decks to stand.
    final patronH = fit.patronHeight;
    patronThickness = max(2.0, patronH * 0.1);
    final areaH = room.height - patronH - gap;
    var rowGap = gap + (cardH * _deckRoom).ceilToDouble();
    final spareH = areaH - 3 * cardH - 2 * rowGap;
    if (spareH < 0) {
      rowGap = max(1.0, ((areaH - 3 * cardH) / 2).floorToDouble());
    } else {
      rowGap += min(spareH / 2, cardH * 0.06).floorToDouble();
    }
    final gridH = 3 * cardH + 2 * rowGap;
    final blockH = patronH + gap + gridH;

    // The right edge: room for the menu button, then the six piles of
    // tokens, with a little space before the first for a full pile to rise
    // into.
    final cell = fit.cell;
    token = (cell * 0.8).floorToDouble();
    tokenThickness = token * 0.09;
    final supplyW = cell + 6;
    final supplyX = room.width - supplyW;
    final menuH = (cell * 0.7).floorToDouble();
    final headroom = (cell * 0.2).ceilToDouble();
    final fixed = menuH + headroom + 6 * cell;
    final spread =
        gap +
        max(
          0.0,
          min((blockH - fixed - 5 * gap) / 5, cell * 0.25).floorToDouble(),
        );
    final columnH = fixed + 5 * spread;

    // The table is as deep as the deeper of the two, with the other in the
    // middle of it.
    final depth = max(blockH, columnH);
    table = Rect.fromLTWH(0, 0, room.width, depth);
    final blockTop = ((depth - blockH) / 2).floorToDouble();
    final columnTop = ((depth - columnH) / 2).floorToDouble();
    final gridTop = blockTop + patronH + gap;
    final firstPile = columnTop + menuH + headroom;
    piles = [
      for (var i = 0; i < tokenKinds; i++)
        Rect.fromLTWH(supplyX, firstPile + i * (cell + spread), cell, cell),
    ];

    // The columns of the market: the decks, four cards, and the staging
    // area. Width to spare goes to the staging area first, then between the
    // columns.
    final areaW = supplyX - gap;
    final lean = (cardW * _leanRoom).ceilToDouble();
    var spareW = max(0.0, areaW - lean - 6 * cardW - 8 * gap);
    final matExtra = min(spareW, cardW * 0.7).floorToDouble();
    spareW -= matExtra;
    final colGap = gap + min(spareW / 6, cardW * 0.1).floorToDouble();
    spareW -= 6 * (colGap - gap);
    final left = lean + (spareW / 2).floorToDouble();
    double rowY(int tier) => gridTop + (tierCount - tier) * (cardH + rowGap);
    decks = [
      for (var tier = 1; tier <= tierCount; tier++)
        Rect.fromLTWH(left, rowY(tier), cardW, cardH),
    ];
    cards = [
      for (var tier = 1; tier <= tierCount; tier++)
        [
          for (var slot = 0; slot < marketSize; slot++)
            Rect.fromLTWH(
              left + (slot + 1) * (cardW + colGap),
              rowY(tier),
              cardW,
              cardH,
            ),
        ],
    ];
    mat = Rect.fromLTWH(
      left + 5 * (cardW + colGap),
      gridTop,
      cardW + 2 * gap + matExtra,
      gridH,
    );

    // The patrons, in a row beyond the market and the staging area.
    final patronW = max(
      8.0,
      min(
        (mat.right - left - (patronCount - 1) * gap) / patronCount,
        patronH * 2.6,
      ).floorToDouble(),
    );
    final rowW = patronCount * patronW + (patronCount - 1) * gap;
    final firstPatron = left + ((mat.right - left - rowW) / 2).floorToDouble();
    patrons = [
      for (var i = 0; i < patronCount; i++)
        Rect.fromLTWH(
          firstPatron + i * (patronW + gap),
          blockTop,
          patronW,
          patronH,
        ),
    ];

    // Inside the staging area.
    final inside = mat.deflate(gap);
    matCaption = Rect.fromLTWH(
      inside.left,
      mat.top + gap * 0.6,
      inside.width,
      cardH * 0.16,
    );
    matCard = Rect.fromLTWH(
      (mat.center.dx - cardW / 2).floorToDouble(),
      (matCaption.bottom + gap * 0.4).floorToDouble(),
      cardW,
      cardH,
    );
    final button = min(cardW * 0.6, mat.height * 0.15).floorToDouble();
    cancel = Rect.fromLTWH(
      inside.left,
      inside.bottom - button,
      inside.width,
      button,
    );
    confirm = Rect.fromLTWH(
      inside.left,
      cancel.top - gap * 0.8 - button,
      inside.width,
      button,
    );
    final note = cardH * 0.14;
    matNote = Rect.fromLTWH(
      inside.left,
      confirm.top - gap * 0.4 - note,
      inside.width,
      note,
    );
    matTokens = Rect.fromLTRB(
      inside.left,
      matCard.bottom + gap * 0.5,
      inside.right,
      max(matCard.bottom + gap * 0.5 + 1, matNote.top - 2),
    );

    // The eye is placed to see all of this, and the menu button put where
    // the room kept for it is seen: from there out to the corner of the
    // view, which the far end of the table does not reach.
    camera = Camera.over(table, view);
    final corner = camera.project(Offset(supplyX, columnTop + menuH));
    menu = Rect.fromLTRB(
      min(corner.dx, view.right - 8),
      view.top,
      view.right,
      max(view.top + 8, corner.dy),
    );
  }

  /// Where the token at [level] of a supply pile lies, seen from above.
  /// Level 0 is on the table. No pile is quite straight.
  Rect pileToken(int kind, int level) {
    final sway = ((kind * 3 + level * 5) % 5 - 2) * token * 0.012;
    return Rect.fromCenter(
      center: piles[kind].center.translate(sway, 0),
      width: token,
      height: token,
    );
  }

  /// Where a token in the staging area lies, seen from above.
  ///
  /// Tokens staged alone are the ones being taken: they lie one nearer than
  /// the other where the card would be. Tokens staged with a card lie in
  /// front of it, in one stack for each kind, so that those of a kind share
  /// one spot.
  Rect stagedToken(AmongStaged place) {
    final all = place.all;

    if (!place.withCard) {
      var position = place.index;
      for (var kind = 0; kind < place.kind; kind++) {
        position += tokensOfKind(all, kind);
      }
      final count = max(1, all.total);
      final zone = Rect.fromLTRB(
        matTokens.left,
        matCard.top,
        matTokens.right,
        matTokens.bottom,
      );
      final width = min(token, zone.width * 0.86);
      final step = count > 1
          ? min(width * 1.04, (zone.height - width) / (count - 1))
          : 0.0;
      final top = zone.top + (zone.height - width - step * (count - 1)) / 2;
      final sway = count > 1
          ? min(width * 0.13, (zone.width - width) / 2) *
                (position.isEven ? -1 : 1)
          : 0.0;
      return Rect.fromLTWH(
        zone.center.dx - width / 2 + sway,
        top + position * step,
        width,
        width,
      );
    }

    final kinds = [
      for (var kind = 0; kind < tokenKinds; kind++)
        if (tokensOfKind(all, kind) > 0 || kind == place.kind) kind,
    ];
    // The stacks are set out in as many rows as lets them be largest.
    var rows = 1;
    var perRow = kinds.length;
    var width = 0.0;
    for (var tried = 1; tried <= min(3, kinds.length); tried++) {
      final across = (kinds.length / tried).ceil();
      final fits = [
        token * 0.8,
        matTokens.width / across * 0.92,
        matTokens.height / tried - 2,
      ].reduce(min);
      if (fits > width + 0.01) {
        rows = tried;
        perRow = across;
        width = fits;
      }
    }
    width = max(2.0, width);
    final at = kinds.indexOf(place.kind);
    final row = at ~/ perRow;
    final inRow = row < rows - 1 ? perRow : kinds.length - perRow * (rows - 1);
    final cellW = matTokens.width / perRow;
    final cellH = matTokens.height / rows;
    return Rect.fromCenter(
      center: Offset(
        matTokens.left +
            (matTokens.width - inRow * cellW) / 2 +
            (at % perRow + 0.5) * cellW,
        matTokens.top + (row + 0.5) * cellH,
      ),
      width: width,
      height: width,
    );
  }

  /// Where a place is, for a piece of the given type.
  Pose poseOf(Place place, PieceType type) {
    // A place in a hand is a symbol on the screen. The piece goes to the
    // point of the table seen there, at the size of the symbol.
    Pose inHand(int player, Rect spot, double width, {double turned = 0}) {
      final symbol = spot.shift(panels[player].topLeft);
      final centre = camera.unproject(symbol.center);
      return Pose(
        centre,
        scale: symbol.width / (width * camera.scaleAt(centre)),
        turned: turned,
        opacity: 0,
      );
    }

    switch (place) {
      case OnDeck(:final tier, :final height):
        final under = deckThickness(height - 1);
        return Pose(
          decks[tier - 1].center,
          turned: 1,
          lift: under,
          ground: under,
        );
      case InMarket(:final tier, :final slot):
        return Pose(
          cards[tier - 1][slot].center,
          tilt: _tilt(tier * marketSize + slot),
        );
      case OnMat(:final faceUp):
        return Pose(matCard.center, turned: faceUp ? 0 : 1);
      case InRow(:final index):
        return Pose(
          patrons[index.clamp(0, patrons.length - 1)].center,
          tilt: _tilt(index + 40) * 0.6,
        );
      case InPile(:final kind, :final level):
        final under = level * tokenThickness;
        return Pose(pileToken(kind, level).center, lift: under, ground: under);
      case AmongStaged(:final index, :final withCard):
        final spot = stagedToken(place);
        final scale = spot.width / token;
        final under = withCard ? index * tokenThickness * scale : 0.0;
        return Pose(spot.center, scale: scale, lift: under, ground: under);
      case HeldTokens(:final player, :final kind):
        return inHand(player, hand.tokens[kind], token);
      case HeldCards(:final player, :final resource):
        final spot = hand.bonuses[resource.index];
        return inHand(player, spot.deflate(spot.width * 0.1), card.width);
      case HeldReserved(:final player, :final slot):
        final spot = hand.reserved[slot.clamp(0, reserveLimit - 1)];
        return inHand(player, spot, card.width, turned: 1);
      case HeldPatrons(:final player):
        final spot = hand.patrons;
        return inHand(player, spot.deflate(spot.width * 0.1), patronSize.width);
      case Midway(:final from, :final to, :final progress):
        return Pose.between(
          poseOf(from, type),
          poseOf(to, type),
          progress,
          hop: hopOf(type),
        );
    }
  }

  /// How high a piece of this type rises from the table on its way.
  double hopOf(PieceType type) => switch (type) {
    PieceType.card => card.height * 0.3,
    PieceType.token => token * 0.55,
    PieceType.patron => patronSize.height * 0.5,
  };

  /// Which of two pieces at rest is drawn over the other: the one with the
  /// higher number. Things nearer the viewer, and higher in a pile, hide
  /// what is behind and beneath them.
  int depthOf(Place place) => switch (place) {
    InRow() => 0,
    InMarket() => 1,
    InPile(:final kind, :final level) => 100 + kind * 20 + level,
    OnMat() => 300,
    AmongStaged(:final kind, :final index) => 310 + kind * 20 + index,
    _ => 500,
  };

  /// Nothing put down by hand lies quite straight.
  static double _tilt(int seed) => ((seed * 37) % 7 - 3) * 0.004;
}

/// How large the cards and the tokens can be on a table of a given size.
class _Fit {
  _Fit(this.room, double gap, double screenHeight) {
    patronHeight = (screenHeight * 0.1).clamp(30.0, 84.0).roundToDouble();
    // The menu, six piles and the space between them, down the right edge.
    var space = max(8.0, ((room.height - 6 * gap) / 6.9).floorToDouble());
    var width = _cardWidth(space, gap);
    // Tokens are no bigger than suits the cards.
    final suited = max(8.0, width.floorToDouble());
    if (suited < space) {
      space = suited;
      width = _cardWidth(space, gap);
    }
    cell = space;
    cardWidth = width;
  }

  /// The stretch of table there is room for.
  final Size room;

  late final double patronHeight;

  /// The room for one supply pile.
  late final double cell;
  late final double cardWidth;

  double _cardWidth(double cell, double gap) {
    final areaW = room.width - (cell + 6) - gap;
    final areaH = room.height - patronHeight - gap;
    final byHeight =
        (areaH - 2 * gap) / (3 + 2 * BoardLayout._deckRoom) * cardShape;
    final byWidth = (areaW - 8 * gap) / (6 + BoardLayout._leanRoom);
    return max(8.0, min(byHeight, byWidth).floorToDouble());
  }
}

/// Where things are inside the panel of one hand.
///
/// A hand is shown in symbols: a column for each resource, with the cards
/// owned above and the tokens held below; a sixth column for the patrons and
/// the wild tokens; and three places for reserved cards, beside the columns
/// in a low panel and under them in a tall one. Everything is a multiple of
/// one unit, the width of a column.
class PanelLayout {
  PanelLayout(this.size, {double unitCap = double.infinity}) {
    final w = size.width;
    final h = size.height;
    const rows = _header + _underHeader + _chip + _betweenRows + _dot;

    // Both ways of fitting the reserved cards in are tried. The better one
    // has the larger symbols and the larger reserved cards.
    final beside = [w / besideWidth, h / _rows, unitCap].reduce(min);
    final besideSlot = beside * (_chip + _betweenRows + _dot);
    final below = [
      w / belowWidth,
      h / (_rows + _underRows + _leastSlot),
      unitCap,
    ].reduce(min);
    final belowSlot = min(
      h - below * (2 * _pad + rows + _underRows),
      below * (6 - 2 * _slotGap) / 3 / cardShape,
    );
    reservedBelow = below + 0.35 * belowSlot > beside + 0.35 * besideSlot;
    unit = max(1.0, reservedBelow ? below : beside);
    final u = unit;
    final pad = u * _pad;
    final between = u * _slotGap;

    // How tall everything is together, to put it in the middle.
    final rowsH = u * rows;
    final slotH = max(
      1.0,
      (reservedBelow ? belowSlot : besideSlot).floorToDouble(),
    );
    final slotW = max(1.0, (slotH * cardShape).floorToDouble());
    final contentH = rowsH + (reservedBelow ? u * _underRows + slotH : 0);
    final top = max(pad, ((h - contentH) / 2).floorToDouble());

    header = Rect.fromLTWH(pad, top, w - 2 * pad, u * _header);
    final chipTop = header.bottom + u * _underHeader;
    Rect chip(int column) => Rect.fromLTWH(
      pad + column * u + u * 0.07,
      chipTop,
      u * 0.86,
      u * _chip,
    );
    bonuses = [for (var i = 0; i < Resource.values.length; i++) chip(i)];
    patrons = chip(Resource.values.length);
    final dotTop = chipTop + u * (_chip + _betweenRows);
    tokens = [
      for (var i = 0; i < tokenKinds; i++)
        Rect.fromLTWH(
          pad + i * u + u * (1 - _dot) / 2,
          dotTop,
          u * _dot,
          u * _dot,
        ),
    ];
    final slotLeft = reservedBelow ? pad : w - pad - 3 * slotW - 2 * between;
    final slotTop = reservedBelow ? dotTop + u * (_dot + _underRows) : chipTop;
    reserved = [
      for (var i = 0; i < reserveLimit; i++)
        Rect.fromLTWH(slotLeft + i * (slotW + between), slotTop, slotW, slotH),
    ];
  }

  // Sizes in units.
  static const double _pad = 0.185;
  static const double _header = 0.74;
  static const double _underHeader = 0.15;
  static const double _chip = 0.96;
  static const double _betweenRows = 0.11;
  static const double _dot = 0.78;
  static const double _rows =
      _pad + _header + _underHeader + _chip + _betweenRows + _dot + _pad;
  static const double _slotGap = 0.15;
  static const double _underRows = 0.2;
  static const double _leastSlot = 1.5;

  /// How wide a panel is with the reserved cards beside the columns, and
  /// with them underneath.
  static const double besideWidth =
      2 * _pad +
      6 +
      0.4 +
      3 * (_chip + _betweenRows + _dot) * cardShape +
      2 * _slotGap;
  static const double belowWidth = 2 * _pad + 6;

  /// The height of the tallest panel that is of any use.
  static const double tallest =
      _rows + _underRows + (6 - 2 * _slotGap) / 3 / cardShape;

  /// Below this, the symbols are too small to read comfortably.
  static const double _fairUnit = 25;

  /// The widths a panel of this height could have: first with the reserved
  /// cards beside the columns and then, if the symbols stay large enough,
  /// the narrower one with them underneath.
  static List<double> widthsFor(double height, {required double unitCap}) {
    final below = min(height / (_rows + _underRows + _leastSlot), unitCap);
    return [
      min(height / _rows, unitCap) * besideWidth,
      if (below >= _fairUnit) below * belowWidth,
    ];
  }

  /// How high a panel of this width wants to be.
  static double heightFor(double width, {required double unitCap}) {
    final beside = min(width / besideWidth, unitCap);
    if (beside >= _fairUnit) return beside * _rows;
    return min(width / belowWidth, unitCap) * (_rows + _underRows + 1.9);
  }

  final Size size;

  /// The width of a column.
  late final double unit;

  /// How much of the panel's width its contents take up.
  double get contentWidth => unit * (reservedBelow ? belowWidth : besideWidth);

  /// Whether the reserved cards lie under the columns rather than beside
  /// them.
  late final bool reservedBelow;

  /// The line across the top: who it is on the left, how much they hold and
  /// their points on the right.
  late final Rect header;

  /// The cards owned that give each resource.
  late final List<Rect> bonuses;

  /// The patrons won.
  late final Rect patrons;

  /// The tokens held of each kind, the wild ones last.
  late final List<Rect> tokens;

  /// The places for reserved cards.
  late final List<Rect> reserved;
}
