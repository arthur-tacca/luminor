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
    this.facing = 0,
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

  /// How far it is turned up from the table to face the viewer. At 0 it
  /// lies on the table and is seen in perspective like everything there. At
  /// 1 it is held up and seen face on, as whatever is off the table is: the
  /// staging area and the hands.
  final double facing;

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
      facing: lerpDouble(a.facing, b.facing, eased)!,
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
/// leaves the cards more room, in a row along the bottom. The staging area
/// is off the table too, a tray in front of it: under the view of the table,
/// as if before the player. The rest of the screen is the [view] of the
/// table, which the [camera] shows in perspective.
///
/// The table itself is laid out flat, as on a plan, from its far left
/// corner. The market is a deck and four cards for each tier. On its right
/// the patrons lie one behind another, and the token supply runs down the
/// right edge. Nothing ever scrolls: the cards are made as large as the view
/// allows.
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

    // The staging area is as high as it takes to show a card clearly. The
    // cloth reaches a little past the view of the table, so the two are
    // kept that much further apart.
    final stageH = max(
      (h * 0.19).clamp(min(60.0, h * 0.3), 110.0),
      h * 0.13,
    ).roundToDouble();
    final underView = stageH + (gap * 2.5).roundToDouble();

    // The menu button has room kept for it on the table, at the far end of
    // the supply. However small the tokens, it is deep enough to be hit.
    final menuRoom = (min(w, h) * 0.105).roundToDouble();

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
      inner.bottom - underView,
    );
    ({double width, double unit, _Fit fit}) atSideWith(double wanted) {
      final most = min(wanted, w * 0.38).ceilToDouble();
      final panel = PanelLayout(Size(most, sideH), unitCap: unitCap);
      final width = min(most, panel.contentWidth.ceilToDouble());
      return (
        width: width,
        unit: panel.unit,
        fit: _Fit(Camera.roomIn(besideHands(width).size), gap, menuRoom),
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
      inner.bottom - rowH - gap - underView,
    );

    final atBottom = _Fit(Camera.roomIn(aboveHands.size), gap, menuRoom);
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
    _layStage(
      Rect.fromLTWH(
        view.left,
        view.bottom + underView - stageH,
        view.width,
        stageH,
      ),
    );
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

  /// The shape of a patron tile: its height over its width.
  static const double _tileShape = 0.8;

  /// How wide a token is, as a share of the room its pile has.
  static const double _tokenShare = 0.86;

  /// How wide the room for a pile may be, as a share of a card's width.
  /// Tokens are no bigger than suits the cards.
  static const double _suitedCell = 0.72;

  /// How far what is staged is from the tray behind it, as a share of a
  /// card's height: enough for it to throw a little shadow there.
  static const double _stageClear = 0.05;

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

  /// The staging area: the tray on which the current move is put together
  /// before it is made. It is off the table, and flat on the screen.
  late final Rect stage;

  /// The part of the staging area that the staged pieces lie in, where in
  /// it a card lies, and the room beside the card for a note about it.
  late final Rect stagePieces;
  late final Rect stageCard;
  late final Rect stageNote;

  /// The buttons of the staging area. Taking tokens has the room of buying
  /// and reserving a card together: the two are never there at once.
  late final Rect cancel;
  late final Rect reserve;
  late final Rect buy;
  late final Rect take;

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

  /// The patron tiles, the far one first, and how thick they are.
  late final List<Rect> patrons;
  late final double patronThickness;

  /// The room for each supply pile: the five resources in order, then the
  /// wild tokens. They stand one behind another down the right edge, or two
  /// abreast where the table is wide enough for that to cost the cards
  /// nothing.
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
    var rowGap = gap + (cardH * _deckRoom).ceilToDouble();
    final spareH = room.height - 3 * cardH - 2 * rowGap;
    if (spareH < 0) {
      rowGap = max(1.0, ((room.height - 3 * cardH) / 2).floorToDouble());
    } else {
      rowGap += min(spareH / 2, cardH * 0.06).floorToDouble();
    }
    final gridH = 3 * cardH + 2 * rowGap;

    // The right edge: room for the menu button, then the piles of tokens,
    // one behind another or two abreast, with a little space before the
    // first for a full pile to rise into.
    final cell = fit.cell;
    final abreast = fit.abreast;
    final ranks = tokenKinds ~/ abreast;
    token = (cell * _tokenShare).floorToDouble();
    tokenThickness = token * 0.09;
    final supplyW = abreast * cell + (abreast - 1) * gap + 6;
    final supplyX = room.width - supplyW;
    final menuH = fit.menuRoom;
    final headroom = fit.headroom;
    final fixed = menuH + headroom + ranks * cell;
    final spread =
        gap +
        max(
          0.0,
          min(
            (gridH - fixed - (ranks - 1) * gap) / (ranks - 1),
            cell * (abreast == 1 ? 0.25 : 0.5),
          ).floorToDouble(),
        );
    final columnH = fixed + (ranks - 1) * spread;

    // The table is as deep as the deeper of the two, with the other in the
    // middle of it.
    final depth = max(gridH, columnH);
    table = Rect.fromLTWH(0, 0, room.width, depth);
    final gridTop = ((depth - gridH) / 2).floorToDouble();
    final columnTop = ((depth - columnH) / 2).floorToDouble();
    final firstPile = columnTop + menuH + headroom;
    piles = [
      for (var i = 0; i < tokenKinds; i++)
        Rect.fromLTWH(
          supplyX + (i % abreast) * (cell + gap),
          firstPile + (i ~/ abreast) * (cell + spread),
          cell,
          cell,
        ),
    ];

    // Six columns: the decks, four of the market, and the patrons. Width to
    // spare goes between the columns first, then to the patrons.
    final areaW = supplyX - gap;
    final lean = (cardW * _leanRoom).ceilToDouble();
    var spareW = max(0.0, areaW - lean - 6 * cardW - 5 * gap);
    final colGap = gap + min(spareW / 5, cardW * 0.1).floorToDouble();
    spareW -= 5 * (colGap - gap);
    final patronW = cardW + min(spareW, cardW * 0.2).floorToDouble();
    spareW -= patronW - cardW;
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

    // The patrons: tiles nearly square, one behind another beside the
    // market, in the middle of its depth.
    final patronH = max(
      6.0,
      min(
        patronW * _tileShape,
        (gridH - (patronCount - 1) * gap) / patronCount,
      ).floorToDouble(),
    );
    patronThickness = max(2.0, patronH * 0.07);
    final apart = patronCount < 2
        ? 0.0
        : max(
            0.0,
            min(
              (gridH - patronCount * patronH) / (patronCount - 1),
              max(gap, patronH * 0.22),
            ).floorToDouble(),
          );
    final lineH = patronCount * patronH + (patronCount - 1) * apart;
    final firstPatron = gridTop + ((gridH - lineH) / 2).floorToDouble();
    patrons = [
      for (var i = 0; i < patronCount; i++)
        Rect.fromLTWH(
          left + 5 * (cardW + colGap),
          firstPatron + i * (patronH + apart),
          patronW,
          patronH,
        ),
    ];

    // The eye is placed to see all of this. The menu button goes in the far
    // right corner of the view, over the room kept for it on the table: no
    // further down than that room is seen, and no higher than a button
    // needs to be, however much of the view is to spare.
    camera = Camera.over(table, view);
    final corner = camera.project(Offset(supplyX, columnTop + menuH));
    final seen = corner.dy - camera.project(Offset(supplyX, columnTop)).dy;
    final across = max(8.0, view.right - corner.dx);
    final high = max(
      8.0,
      [corner.dy - view.top, seen * 1.4, across * 0.75].reduce(min),
    );
    menu = Rect.fromLTRB(
      view.right - min(across, max(64, high * 2.4)),
      view.top,
      view.right,
      view.top + high,
    );
  }

  /// The parts of the staging area, in the room there is for it: a strip
  /// across the screen, under the view of the table. The tray is no wider
  /// than what it holds, and lies in the middle of the strip. From the
  /// left, it holds the staged pieces and then the buttons.
  void _layStage(Rect strip) {
    final high = max(8.0, strip.height - 2 * gap);
    final most = max(16.0, strip.width - 2 * gap);
    // A button is as easy to hit as it need be, not as high as the tray.
    final press = min(high, max(52.0, high * 0.62)).floorToDouble();
    final act = min(press * 1.9, most * 0.24).floorToDouble();
    final stop = min(press, most * 0.13).floorToDouble();
    final buttons = 2 * act + stop + 2 * gap;
    final pieces = max(
      high * cardShape + 2 * gap,
      min(high * 3, most - buttons - gap),
    ).floorToDouble();
    final width = min(strip.width, pieces + gap + buttons + 2 * gap);
    stage = Rect.fromLTWH(
      (strip.center.dx - width / 2).floorToDouble(),
      strip.top,
      width,
      strip.height,
    );
    final inside = stage.deflate(gap);
    final top = (inside.center.dy - press / 2).floorToDouble();
    buy = Rect.fromLTWH(inside.right - act, top, act, press);
    reserve = Rect.fromLTWH(buy.left - gap - act, top, act, press);
    cancel = Rect.fromLTWH(reserve.left - gap - stop, top, stop, press);
    take = Rect.fromLTRB(reserve.left, top, buy.right, top + press);
    stagePieces = Rect.fromLTRB(
      inside.left,
      inside.top,
      max(inside.left + 1, cancel.left - gap),
      inside.bottom,
    );
    // A staged card is as high as the tray allows, and shaped exactly as
    // the cards on the table are.
    stageCard = Rect.fromLTWH(
      stagePieces.left + gap,
      stagePieces.top,
      high * card.width / card.height,
      high,
    );
    stageNote = Rect.fromLTRB(
      min(stageCard.right + gap, stagePieces.right - 1),
      stagePieces.top,
      stagePieces.right,
      stagePieces.bottom,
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

  /// Where a token in the staging area is seen. The tokens staged lie in a
  /// row, in the order of their kinds.
  Rect stagedToken(AmongStaged place) {
    var position = place.index;
    for (var kind = 0; kind < place.kind; kind++) {
      position += tokensOfKind(place.all, kind);
    }
    final zone = stagePieces;
    // Three is the most that are ever taken.
    final width = max(
      2.0,
      min(zone.height * 0.76, (zone.width - 2 * gap) / 3.24),
    );
    return Rect.fromLTWH(
      zone.left + gap + position * width * 1.12,
      zone.center.dy - width / 2,
      width,
      width,
    );
  }

  /// Where a place is, for a piece of the given type.
  Pose poseOf(Place place, PieceType type) {
    // What is off the table is on the screen: a symbol in a hand, or a spot
    // in the staging area. A piece there is held up to face the viewer, at
    // the point of the table that is seen behind the spot and at the size
    // of the spot. [clear] is how far it is from what its shadow falls on.
    Pose held(
      Rect spot,
      double width, {
      double turned = 0,
      double clear = 0,
      double opacity = 1,
    }) {
      final centre = camera.unproject(spot.center);
      return Pose(
        centre,
        scale: spot.width / (width * camera.scaleAt(centre)),
        turned: turned,
        ground: -clear,
        facing: 1,
        opacity: opacity,
      );
    }

    // A piece in a hand is not drawn: the symbol there stands for it.
    Pose inHand(int player, Rect spot, double width, {double turned = 0}) =>
        held(
          spot.shift(panels[player].topLeft),
          width,
          turned: turned,
          opacity: 0,
        );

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
      case OnStage(:final faceUp):
        return held(
          stageCard,
          card.width,
          turned: faceUp ? 0 : 1,
          clear: card.height * _stageClear,
        );
      case InLine(:final index):
        return Pose(
          patrons[index.clamp(0, patrons.length - 1)].center,
          tilt: _tilt(index + 40) * 0.6,
        );
      case InPile(:final kind, :final level):
        final under = level * tokenThickness;
        return Pose(pileToken(kind, level).center, lift: under, ground: under);
      case AmongStaged():
        return held(
          stagedToken(place),
          token,
          clear: card.height * _stageClear,
        );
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
    InLine() => 0,
    InMarket() => 1,
    InPile(:final kind, :final level) => 100 + kind * 20 + level,
    OnStage() => 300,
    AmongStaged(:final kind, :final index) => 310 + kind * 20 + index,
    _ => 500,
  };

  /// Nothing put down by hand lies quite straight.
  static double _tilt(int seed) => ((seed * 37) % 7 - 3) * 0.004;
}

/// How large the cards and the tokens can be on a table of a given size.
class _Fit {
  _Fit(this.room, double gap, this.leastMenu) {
    final single = _with(1, gap);
    final double = _with(2, gap);
    // Piles two abreast need less depth, so their tokens can be larger.
    // They are set out that way when it costs the cards next to nothing.
    final wide =
        double.card >= single.card * 0.97 && double.cell > single.cell * 1.05;
    abreast = wide ? 2 : 1;
    cell = (wide ? double : single).cell;
    cardWidth = (wide ? double : single).card;
  }

  /// The stretch of table there is room for.
  final Size room;

  /// The least depth of table to keep for the menu button.
  final double leastMenu;

  /// The depth of table kept for the menu button, beyond the first pile.
  double get menuRoom => max(leastMenu, (cell * _menuShare).floorToDouble());

  /// The space between that and the first pile, for a full pile to rise
  /// into.
  double get headroom => (cell * _headroom).ceilToDouble();

  static const double _menuShare = 0.7;
  static const double _headroom = 0.27;

  /// How many supply piles stand side by side.
  late final int abreast;

  /// The room for one supply pile.
  late final double cell;
  late final double cardWidth;

  ({double card, double cell}) _with(int abreast, double gap) {
    // The menu, the piles and the space between them, down the right edge:
    // that is the most the room for a pile can be.
    final ranks = tokenKinds ~/ abreast;
    final free = room.height - ranks * gap;
    var most = free / (ranks + _menuShare + _headroom);
    if (most * _menuShare < leastMenu) {
      most = (free - leastMenu) / (ranks + _headroom);
    }
    final deepest = max(8.0, most.floorToDouble());
    // First the cards as they would be beside piles as large as suits
    // them, then the piles, then the cards beside the piles there are.
    final beside = room.width - (abreast - 1) * gap - 6 - 7 * gap;
    final card = min(
      _byHeight(gap),
      beside / (_columns + BoardLayout._suitedCell * abreast),
    );
    final cell = min(
      deepest,
      max(8.0, (card * BoardLayout._suitedCell).floorToDouble()),
    );
    final areaW = room.width - (abreast * cell + (abreast - 1) * gap + 6) - gap;
    return (
      card: max(
        8.0,
        min(_byHeight(gap), (areaW - 6 * gap) / _columns).floorToDouble(),
      ),
      cell: cell,
    );
  }

  /// The decks, four cards of the market and the patrons, side by side.
  static const double _columns = 6 + BoardLayout._leanRoom;

  /// How wide a card can be for three rows of them to fit.
  double _byHeight(double gap) =>
      (room.height - 2 * gap) / (3 + 2 * BoardLayout._deckRoom) * cardShape;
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
