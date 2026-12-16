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

/// Where a move is put together before it is made. More than one way is
/// being tried out, to be chosen between.
enum StagingStyle {
  /// Beside the hand of the player to move, in a lane kept clear for it
  /// between the hands and the table.
  beside('Beside the hand'),

  /// Beside that hand too, but held over the edge of the table. Nothing is
  /// kept clear for it, so the table is larger, and what is staged hides
  /// the edge of the table while it is there.
  over('Over the table'),

  /// On a tray of its own under the table, wherever the hands are.
  tray('Tray below');

  const StagingStyle(this.title);

  /// What the choice is called where it is made.
  final String title;
}

/// Where the pieces of one player's move in the making lie, and the buttons
/// that go with them. All of it is on the screen, not on the table.
class StageSpots {
  const StageSpots({
    required this.bounds,
    required this.card,
    required this.tokens,
    required this.cancel,
    required this.reserve,
    required this.buy,
  });

  /// The room all of it takes.
  final Rect bounds;

  /// Where a staged card lies.
  final Rect card;

  /// Where staged tokens lie, in the order of their kinds. Three is the
  /// most that are ever taken.
  final List<Rect> tokens;

  /// The buttons. Taking tokens has the room of buying and reserving a card
  /// together: the two are never there at once. So has the word that takes
  /// their place when a staged card can be neither bought nor reserved.
  final Rect cancel;
  final Rect reserve;
  final Rect buy;

  Rect get take => reserve.expandToInclude(buy);
}

/// Where everything on the game screen goes, for a given screen size.
///
/// The hands are compact panels, flat on the screen and kept apart from the
/// table: stacked down the left side or, on a squarer screen where that
/// leaves the cards more room, in a row along the bottom. The rest of the
/// screen is the [view] of the table, which the [camera] shows in
/// perspective, less whatever the staging area takes: see [StagingStyle].
///
/// The table itself is laid out flat, as on a plan, from its far left
/// corner. The market is a deck and four cards for each tier, and the token
/// supply is at the right edge. The patrons lie along the far edge or one
/// behind another beside the market, whichever leaves the cards larger.
/// Nothing ever scrolls: the cards are made as large as the view allows.
class BoardLayout {
  BoardLayout(
    Size size, {
    required int playerCount,
    required int patronCount,
    this.staging = StagingStyle.beside,
  }) {
    final w = size.width;
    final h = size.height;
    final pad = max(4.0, (h * 0.015).roundToDouble());
    gap = max(4.0, (h * 0.012).roundToDouble());
    // The symbols in a hand grow with the screen up to a comfortable size,
    // and only on a really large screen beyond it.
    final unitCap = max((h * 0.085).clamp(27.0, 46.0), h * 0.06);
    final inner = Rect.fromLTRB(pad, pad, w - pad, h - pad);
    final between = (playerCount - 1) * gap;

    // The menu button has room kept for it on the table, at the far end of
    // the supply. However small the tokens, it is deep enough to be hit.
    final menuRoom = (min(w, h) * 0.105).roundToDouble();
    final patronRow = (h * 0.1).clamp(30.0, 84.0).roundToDouble();
    _Fit fitIn(Rect view, {double widest = double.infinity}) =>
        _Fit(Camera.roomIn(view.size), gap, menuRoom, patronRow, widest);

    // The cloth reaches a little past the view of the table, so whatever
    // lies under the view is kept that much further from it.
    final clothRoom = (gap * 2.5).roundToDouble();

    // What the staging area takes of the room the hands leave free, and how
    // large the cards can be in the rest.
    ({Rect view, Rect lane, _Fit fit}) around(Rect free, {required bool low}) {
      if (staging == StagingStyle.tray) {
        // A tray under the table, as high as it takes to show a card
        // clearly.
        final high = max(
          (h * 0.19).clamp(min(60.0, h * 0.3), 110.0),
          h * 0.13,
        ).roundToDouble();
        final view = Rect.fromLTRB(
          free.left,
          free.top,
          free.right,
          free.bottom - high - clothRoom,
        );
        return (
          view: view,
          lane: Rect.fromLTWH(free.left, free.bottom - high, free.width, high),
          fit: fitIn(view),
        );
      }
      // A lane on the side of the table that the hands are on: beside them
      // when they are down the side, above them when they are along the
      // bottom. It holds a card as large as those on the table, so its size
      // and theirs depend on each other. Held over the table, what is
      // staged needs no lane, except above the hands: there it would hide
      // the nearest row of the market.
      Rect laneFor(double cardWidth) => low
          ? Rect.fromLTRB(
              free.left,
              free.bottom - (cardWidth / cardShape).floorToDouble() - 2 * gap,
              free.right,
              free.bottom,
            )
          : Rect.fromLTWH(
              free.left,
              free.top,
              cardWidth + 2 * gap,
              free.height,
            );
      Rect viewFor(Rect lane) => low
          ? Rect.fromLTRB(free.left, free.top, free.right, lane.top - clothRoom)
          : staging == StagingStyle.over
          ? free
          : Rect.fromLTRB(lane.right + gap, free.top, free.right, free.bottom);
      // The widest card that fits beside a lane made for it is found by
      // halving: one too wide gets too wide a lane, and no longer fits.
      var cardWidth = 8.0;
      var tooWide = fitIn(free).cardWidth + 1;
      while (tooWide - cardWidth > 1) {
        final tried = ((cardWidth + tooWide) / 2).floorToDouble();
        if (fitIn(viewFor(laneFor(tried))).cardWidth >= tried) {
          cardWidth = tried;
        } else {
          tooWide = tried;
        }
      }
      // The cards are no larger than the lane was made for.
      final lane = laneFor(cardWidth);
      return (
        view: viewFor(lane),
        lane: lane,
        fit: fitIn(viewFor(lane), widest: cardWidth),
      );
    }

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
    ({double width, double unit, ({Rect view, Rect lane, _Fit fit}) laid})
    atSideWith(double wanted) {
      final most = min(wanted, w * 0.38).ceilToDouble();
      final panel = PanelLayout(Size(most, sideH), unitCap: unitCap);
      final width = min(most, panel.contentWidth.ceilToDouble());
      return (
        width: width,
        unit: panel.unit,
        laid: around(
          Rect.fromLTRB(
            inner.left + width + gap,
            inner.top,
            inner.right,
            inner.bottom,
          ),
          low: false,
        ),
      );
    }

    final widths = PanelLayout.widthsFor(sideH, unitCap: unitCap);
    var side = atSideWith(widths.first);
    for (final width in widths.skip(1)) {
      final narrow = atSideWith(width);
      final cards = narrow.laid.fit.cardWidth / side.laid.fit.cardWidth;
      if (cards > 1.06 || (cards >= 1 && narrow.unit >= side.unit * 0.95)) {
        side = narrow;
      }
    }
    final sideW = side.width;

    // Hands in a row along the bottom, each as low as its width lets it be.
    final rowW = max(
      8.0,
      ((inner.width - between) / playerCount).floorToDouble(),
    );
    final rowH = min(
      PanelLayout.heightFor(rowW, unitCap: unitCap),
      h * 0.4,
    ).ceilToDouble();
    final bottom = around(
      Rect.fromLTRB(
        inner.left,
        inner.top,
        inner.right,
        inner.bottom - rowH - gap,
      ),
      low: true,
    );

    handsBelow = bottom.fit.cardWidth > side.laid.fit.cardWidth * 1.08;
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
    final laid = handsBelow ? bottom : side.laid;
    view = laid.view;
    _layTable(laid.fit, patronCount);
    _layStage(laid.lane);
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

  /// How far what is staged is from what is behind it, as a share of a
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

  /// Where a move is put together.
  final StagingStyle staging;

  /// The staging area of each player: where what they have staged lies, and
  /// the buttons for it. With a tray it is the same for everyone. Otherwise
  /// it is beside the player's own hand.
  late final List<StageSpots> stages;

  /// The tray, where the staging area is one.
  late final Rect? tray;

  /// Whether what is staged lies over the table rather than clear of it.
  bool get stagesOverTable => staging == StagingStyle.over && !handsBelow;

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

  /// The patron tiles, and how thick they are. They lie in a row along the
  /// far edge, from the left, or one behind another beside the market, the
  /// far one first.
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
    // Patrons in a row lie beyond them, along the far edge.
    final inRow = fit.patronsInRow;
    final rowDepth = inRow ? fit.patronHeight + gap : 0.0;
    var rowGap = gap + (cardH * _deckRoom).ceilToDouble();
    final spareH = room.height - rowDepth - 3 * cardH - 2 * rowGap;
    if (spareH < 0) {
      rowGap = max(
        1.0,
        ((room.height - rowDepth - 3 * cardH) / 2).floorToDouble(),
      );
    } else {
      rowGap += min(spareH / 2, cardH * 0.06).floorToDouble();
    }
    final gridH = 3 * cardH + 2 * rowGap;
    final blockH = rowDepth + gridH;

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
            (blockH - fixed - (ranks - 1) * gap) / (ranks - 1),
            cell * (abreast == 1 ? 0.25 : 0.5),
          ).floorToDouble(),
        );
    final columnH = fixed + (ranks - 1) * spread;

    // The table is as deep as the deeper of the two, with the other in the
    // middle of it.
    final depth = max(blockH, columnH);
    table = Rect.fromLTWH(0, 0, room.width, depth);
    final blockTop = ((depth - blockH) / 2).floorToDouble();
    final gridTop = blockTop + rowDepth;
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

    // The columns: the decks and four of the market, and the patrons where
    // they are not in a row. Width to spare goes between the columns first.
    final columns = inRow ? 5 : 6;
    final areaW = supplyX - gap;
    final lean = (cardW * _leanRoom).ceilToDouble();
    var spareW = max(0.0, areaW - lean - columns * cardW - (columns - 1) * gap);
    final colGap =
        gap + min(spareW / (columns - 1), cardW * 0.1).floorToDouble();
    spareW -= (columns - 1) * (colGap - gap);
    // Patrons in a column may be a little wider than a card.
    final besideW = inRow
        ? 0.0
        : cardW + min(spareW, cardW * 0.2).floorToDouble();
    if (!inRow) spareW -= besideW - cardW;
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

    if (inRow) {
      // The patrons: low, wide tiles in a row beyond the market, in the
      // middle of its width.
      final patronH = fit.patronHeight;
      patronThickness = max(2.0, patronH * 0.1);
      final across = cards[0].last.right - left;
      final patronW = max(
        8.0,
        min(
          (across - (patronCount - 1) * gap) / patronCount,
          patronH * 2.6,
        ).floorToDouble(),
      );
      final lineW = patronCount * patronW + (patronCount - 1) * gap;
      final firstPatron = left + ((across - lineW) / 2).floorToDouble();
      patrons = [
        for (var i = 0; i < patronCount; i++)
          Rect.fromLTWH(
            firstPatron + i * (patronW + gap),
            blockTop,
            patronW,
            patronH,
          ),
      ];
    } else {
      // The patrons: tiles nearly square, one behind another beside the
      // market, in the middle of its depth.
      final patronH = max(
        6.0,
        min(
          besideW * _tileShape,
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
            besideW,
            patronH,
          ),
      ];
    }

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

  /// Lays out the staging area of each player in the [lane] there is for it:
  /// the strip of the screen under the view of the table, or the one on the
  /// side that the hands are on.
  void _layStage(Rect lane) {
    if (staging == StagingStyle.tray) {
      // One tray for everyone, no wider than what it holds, in the middle
      // of the strip. What lies on it is as large as the tray allows.
      final spots = _across(lane, fill: true);
      tray = spots.bounds;
      stages = List.filled(panels.length, spots);
      return;
    }
    tray = null;
    stages = [
      for (final panel in panels)
        handsBelow ? _across(lane, over: panel) : _down(lane, beside: panel),
    ];
  }

  /// A staging area set out from left to right in a [strip] of the screen:
  /// the staged pieces, the cross, reserving, buying.
  ///
  /// With [fill], the pieces are as large as the strip is high and the whole
  /// lies in the middle of it. Otherwise they are as large as on the table,
  /// and it starts over the left edge of the hand [over] which it lies.
  StageSpots _across(Rect strip, {bool fill = false, Rect? over}) {
    final high = max(8.0, strip.height - 2 * gap);
    final most = max(16.0, strip.width - 2 * gap);
    // A button is as easy to hit as it need be, not as high as the strip.
    final press = min(high, max(52.0, min(high * 0.62, 64.0))).floorToDouble();
    final act = min(press * 1.9, most * 0.24).floorToDouble();
    final stop = min(press, most * 0.13).floorToDouble();
    final buttons = 2 * act + stop + 2 * gap;
    final room = max(8.0, most - buttons - gap);
    // A staged card is shaped exactly as the cards on the table are. On a
    // tray it is as high as the tray allows, and tokens lie in a row beside
    // where it would be; otherwise both lie in one place, at their size on
    // the table.
    final cardSize = fill ? Size(high * card.width / card.height, high) : card;
    final pieces = fill
        ? max(cardSize.width + 2 * gap, min(high * 3, room)).floorToDouble()
        : min(room, cardSize.width + 2 * gap);
    final width = min(strip.width, pieces + gap + buttons + 2 * gap);
    final left = over == null
        ? strip.center.dx - width / 2
        : over.left.clamp(strip.left, max(strip.left, strip.right - width));
    final bounds = Rect.fromLTWH(
      left.floorToDouble(),
      strip.top,
      width,
      strip.height,
    );
    final inside = bounds.deflate(gap);
    final top = (inside.center.dy - press / 2).floorToDouble();
    final buy = Rect.fromLTWH(inside.right - act, top, act, press);
    final reserve = Rect.fromLTWH(buy.left - gap - act, top, act, press);
    final cancel = Rect.fromLTWH(reserve.left - gap - stop, top, stop, press);
    final zone = Rect.fromLTRB(
      inside.left,
      inside.top,
      max(inside.left + 1, cancel.left - gap),
      inside.bottom,
    );
    final lies = Rect.fromLTWH(
      fill ? zone.left + gap : zone.center.dx - cardSize.width / 2,
      zone.center.dy - cardSize.height / 2,
      cardSize.width,
      cardSize.height,
    );
    final chip = max(2.0, min(high * 0.76, (zone.width - 2 * gap) / 3.24));
    return StageSpots(
      bounds: bounds,
      card: lies,
      tokens: fill
          ? [
              for (var i = 0; i < 3; i++)
                Rect.fromLTWH(
                  zone.left + gap + i * chip * 1.12,
                  zone.center.dy - chip / 2,
                  chip,
                  chip,
                ),
            ]
          : _cluster(lies, zone.width),
      cancel: cancel,
      reserve: reserve,
      buy: buy,
    );
  }

  /// Where up to three tokens lie in the place of a card: two side by side
  /// and one under them, as large as on the table if there is [width] for
  /// that.
  List<Rect> _cluster(Rect lies, double width) {
    final chip = max(2.0, min(token, (width - gap) / 2));
    final middle = lies.center;
    return [
      Rect.fromLTWH(middle.dx - chip - gap / 4, middle.dy - chip, chip, chip),
      Rect.fromLTWH(middle.dx + gap / 4, middle.dy - chip, chip, chip),
      Rect.fromLTWH(middle.dx - chip / 2, middle.dy + gap / 2, chip, chip),
    ];
  }

  /// A staging area set out along a [lane] one card wide: the staged pieces
  /// at the height of the hand they lie [beside], and the buttons going on
  /// from there towards the middle of the lane, where there is most room.
  /// Buying comes nearest the pieces, then reserving, then the cross.
  StageSpots _down(Rect lane, {required Rect beside}) {
    // Beside a hand in the upper half, the pieces lie level with its top
    // and the buttons come under them. In the lower half it is the other
    // way up.
    final upper = beside.center.dy <= lane.center.dy;
    final lies = Rect.fromLTWH(
      lane.center.dx - card.width / 2,
      (upper ? beside.top : beside.bottom - card.height)
          .clamp(lane.top, max(lane.top, lane.bottom - card.height))
          .floorToDouble(),
      card.width,
      card.height,
    );
    final wide = max(8.0, lane.width - gap);
    final room = upper ? lane.bottom - lies.bottom : lies.top - lane.top;
    final press = max(
      8.0,
      min(
        (wide * 0.62).clamp(40.0, 54.0),
        (room - 3 * gap) / 3,
      ).floorToDouble(),
    );
    Rect button(int place) => Rect.fromLTWH(
      lane.center.dx - wide / 2,
      upper
          ? lies.bottom + gap + place * (press + gap)
          : lies.top - gap - press - place * (press + gap),
      wide,
      press,
    );
    final buy = button(0);
    final reserve = button(1);
    final cancel = button(2);
    return StageSpots(
      bounds: lies
          .expandToInclude(cancel)
          .inflate(gap)
          .intersect(lane.inflate(gap)),
      card: lies,
      tokens: _cluster(lies, wide),
      cancel: cancel,
      reserve: reserve,
      buy: buy,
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

  /// Where a token in the staging area is seen. The tokens staged lie in the
  /// order of their kinds.
  Rect stagedToken(AmongStaged place) {
    var position = place.index;
    for (var kind = 0; kind < place.kind; kind++) {
      position += tokensOfKind(place.all, kind);
    }
    final spots = stages[place.player.clamp(0, stages.length - 1)].tokens;
    return spots[position.clamp(0, spots.length - 1)];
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
      case OnStage(:final player, :final faceUp):
        return held(
          stages[player.clamp(0, stages.length - 1)].card,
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

/// How large the cards and the tokens can be on a table of a given size,
/// and how the table is best set out for that.
class _Fit {
  _Fit(
    this.room,
    double gap,
    this.leastMenu,
    this.patronHeight, [
    double widest = double.infinity,
  ]) {
    // The patrons lie in a row along the far edge unless the cards are
    // larger with them in a column beside the market, which takes width
    // instead of depth.
    final row = _with(gap, inRow: true);
    final column = _with(gap, inRow: false);
    final best = column.card > row.card * 1.02 ? column : row;
    patronsInRow = identical(best, row);
    abreast = best.abreast;
    cell = best.cell;
    cardWidth = min(best.card, widest);
  }

  /// The stretch of table there is room for.
  final Size room;

  /// The least depth of table to keep for the menu button.
  final double leastMenu;

  /// How deep a patron tile is where the patrons lie in a row.
  final double patronHeight;

  /// Whether the patrons lie in a row along the far edge, rather than one
  /// behind another beside the market.
  late final bool patronsInRow;

  /// How many supply piles stand side by side.
  late final int abreast;

  /// The room for one supply pile.
  late final double cell;
  late final double cardWidth;

  /// The depth of table kept for the menu button, beyond the first pile.
  double get menuRoom => max(leastMenu, (cell * _menuShare).floorToDouble());

  /// The space between that and the first pile, for a full pile to rise
  /// into.
  double get headroom => (cell * _headroom).ceilToDouble();

  static const double _menuShare = 0.7;
  static const double _headroom = 0.27;

  /// The best that can be done with the patrons one way or the other.
  ({double card, double cell, int abreast}) _with(
    double gap, {
    required bool inRow,
  }) {
    final single = _piles(1, gap, inRow: inRow);
    final double = _piles(2, gap, inRow: inRow);
    // Piles two abreast need less depth, so their tokens can be larger.
    // They are set out that way when it costs the cards next to nothing.
    final wide =
        double.card >= single.card * 0.97 && double.cell > single.cell * 1.05;
    return wide
        ? (card: double.card, cell: double.cell, abreast: 2)
        : (card: single.card, cell: single.cell, abreast: 1);
  }

  ({double card, double cell}) _piles(
    int abreast,
    double gap, {
    required bool inRow,
  }) {
    // The menu, the piles and the space between them, down the right edge:
    // that is the most the room for a pile can be.
    final ranks = tokenKinds ~/ abreast;
    final free = room.height - ranks * gap;
    var most = free / (ranks + _menuShare + _headroom);
    if (most * _menuShare < leastMenu) {
      most = (free - leastMenu) / (ranks + _headroom);
    }
    final deepest = max(8.0, most.floorToDouble());
    // The decks and four cards of the market side by side, and the patrons
    // too where they are in a column; three rows of them, behind the
    // patrons where those are in a row.
    final columns = (inRow ? 5 : 6) + BoardLayout._leanRoom;
    final between = (inRow ? 5 : 6) * gap;
    final byHeight =
        (room.height - (inRow ? patronHeight + gap : 0) - 2 * gap) /
        (3 + 2 * BoardLayout._deckRoom) *
        cardShape;
    // First the cards as they would be beside piles as large as suits
    // them, then the piles, then the cards beside the piles there are.
    final beside = room.width - (abreast - 1) * gap - 6 - gap - between;
    final card = min(
      byHeight,
      beside / (columns + BoardLayout._suitedCell * abreast),
    );
    final cell = min(
      deepest,
      max(8.0, (card * BoardLayout._suitedCell).floorToDouble()),
    );
    final areaW = room.width - (abreast * cell + (abreast - 1) * gap + 6) - gap;
    return (
      card: max(
        8.0,
        min(byHeight, (areaW - between) / columns).floorToDouble(),
      ),
      cell: cell,
    );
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
