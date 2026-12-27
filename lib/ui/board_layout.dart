import 'dart:math';
import 'dart:ui';

import '../game/game.dart';
import 'arrangement.dart';
import 'camera.dart';
import 'clusters.dart';

/// The shape of a card: its width over its height.
const double cardShape = 0.72;

/// The shape of the panel in which a player chooses the tokens to hand back:
/// its width over its height.
const double handBackShape = 1.6;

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
    this.over = const Offset(1, 0),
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

  /// Which way it goes over in turning from face up to face down: one step to
  /// the right, to the left, towards the viewer or away. The edge on the other
  /// side comes up first. Turning face up again, it goes back the same way.
  final Offset over;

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
  /// over does so in the air. It sets off slowly and slows down to land,
  /// unless it is [steady]: then it keeps up with whatever moves it.
  static Pose between(
    Pose a,
    Pose b,
    double progress, {
    required double hop,
    bool steady = false,
  }) {
    final eased = steady ? progress : _ease(progress);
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
      over: _over(a, b),
      tilt: lerpDouble(a.tilt, b.tilt, eased)!,
      lift:
          lerpDouble(a.lift, b.lift, progress)! +
          min(hop, distance * 0.35) * sin(pi * progress),
      ground: lerpDouble(a.ground, b.ground, progress)!,
      facing: lerpDouble(a.facing, b.facing, eased)!,
      opacity: lerpDouble(a.opacity, b.opacity, fade)!,
    );
  }

  /// A card turns over the way it is going, as a wheel rolls: the edge that
  /// is furthest from where it is going comes up first. One that is turning
  /// over already when it is sent somewhere else goes on as it was.
  static Offset _over(Pose a, Pose b) {
    if (a.turned > 0 && a.turned < 1) return a.over;
    final Offset(:dx, :dy) = b.centre - a.centre;
    final going = dx.abs() >= dy.abs()
        ? Offset(dx < 0 ? -1 : 1, 0)
        : Offset(0, dy < 0 ? -1 : 1);
    return b.turned < a.turned ? -going : going;
  }

  /// Slow away, quick across, slow to land.
  static double _ease(double t) =>
      t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2;
}

/// Where the pieces of one player's move in the making lie: beside their
/// hand, between it and the table. It is on the screen, not on the table.
///
/// Each spot is always in the same place, whatever else is staged, so that
/// nothing staged ever moves to make room for something else.
class StageSpots {
  const StageSpots({
    required this.card,
    required this.wild,
    required this.tokens,
  });

  /// Where a staged card lies, and next to it the wild token that comes with
  /// reserving it.
  final Rect card;
  final Rect wild;

  /// Where staged tokens lie: a spot for each of the most that are ever
  /// taken, in the order they are filled.
  final List<Rect> tokens;
}

/// Where the buttons for a move are: in a row under the table. Each has one
/// place, whoever is to move and whatever they have staged. At the left end of
/// the row is the number of tokens that player has.
class MoveButtons {
  const MoveButtons({
    required this.count,
    required this.first,
    required this.second,
    required this.cancel,
  });

  /// How many tokens the player to move has, of the ten they may.
  final Rect count;

  /// The thing to do with what is staged, and to the right of it what can be
  /// done instead.
  final Rect first;
  final Rect second;

  /// The cross, at the right end.
  final Rect cancel;
}

/// The part of the screen the hands leave free, shared out: the [view] of
/// the table, the [lane] where a move is staged and the [bar] of buttons,
/// with how large the cards can be on that table.
typedef _Laid = ({Rect view, Rect lane, Rect bar, _Fit fit});

/// Where everything on the game screen goes, for a given screen size.
///
/// The hands are compact panels, flat on the screen and kept apart from the
/// table: stacked down the left side or, on a squarer screen where that
/// leaves the cards more room, in a row along the bottom. Between the hands
/// and the table a lane is kept clear, as wide as a card, for what the
/// player to move has staged; and under the table is a row of buttons to
/// make the move with. The rest of the screen is the [view] of the table,
/// which the [camera] shows in perspective.
///
/// The table itself is laid out flat, as on a plan, from its far left
/// corner. The market is a deck and four cards for each tier, and the token
/// supply is to the right of it. The patrons lie along the far edge, or one
/// behind another down the right edge, beyond the supply, whichever leaves
/// the cards larger. Nothing ever scrolls: the cards are made as large as the
/// view allows with a good space between and around them.
///
/// In a look whose tokens are vessels they are not in piles but in clusters
/// ([Clusters]), which have room for all the tokens that there are in the set-up of
/// the game. Those take more of the table, and so they are under the market on a
/// screen that is high enough for it. Of all the ways that there are to have them the
/// best is taken.
class BoardLayout {
  BoardLayout(
    Size size, {
    required int playerCount,
    required int patronCount,
    this.cornerCount = 2,
    List<Clusters>? clusters,
  }) {
    final w = size.width;
    final h = size.height;
    _across = Offset(w, h).distance;
    final pad = max(4.0, (h * 0.015).roundToDouble());
    gap = max(4.0, (h * 0.012).roundToDouble());
    // The symbols in a hand are as large as suits this screen where that
    // costs the table nothing, and give way to it down to the least that can
    // still be read well.
    final largest = max((h * 0.075).clamp(22.0, 34.0), h * 0.045);
    final least = max(18.4, h * 0.033);
    final inner = Rect.fromLTRB(pad, pad, w - pad, h - pad);
    final between = (playerCount - 1) * gap;

    // The buttons in the corner have room kept for them on the table, at the
    // far end of the supply. However small the tokens, it is deep enough for
    // them to be hit.
    final menuRoom = (min(w, h) * 0.105).roundToDouble();
    final leastButton = (min(w, h) * 0.09).clamp(28.0, 44.0).roundToDouble();
    _Fit piled(Rect view, double widest) =>
        _Fit(Camera.roomIn(view.size), gap, menuRoom, widest);

    // Whatever lies beside or under the table is kept a little further from
    // it than the hands are from each other.
    final tableRoom = 2 * gap;

    // The buttons under the table are as high as it takes to hit them.
    final press = (min(w, h) * 0.11).clamp(40.0, 60.0).roundToDouble();

    // What the staging area and the buttons take of the room that a hand of
    // that size leaves free, and how large the cards can be in the rest.
    _Laid around(
      Size hand, {
      required bool low,
      _Fit Function(Rect view, double widest)? fitted,
    }) {
      final fitIn = fitted ?? piled;
      final free = Rect.fromLTRB(
        inner.left + (low ? 0 : hand.width + gap),
        inner.top,
        inner.right,
        inner.bottom - (low ? hand.height + gap : 0),
      );
      // The lane is on the side of the table that the hands are on: beside
      // them when they are down the side, above them when they are along the
      // bottom. It holds a card as large as those on the table, so its size
      // and theirs depend on each other.
      Rect laneFor(double cardWidth) => low
          ? Rect.fromLTRB(
              free.left,
              free.bottom - (cardWidth / cardShape).floorToDouble(),
              free.right,
              free.bottom,
            )
          : Rect.fromLTWH(free.left, free.top, cardWidth, free.height);
      Rect barFor(Rect lane) {
        final bottom = low ? lane.top - gap : free.bottom;
        return Rect.fromLTRB(
          low ? free.left : lane.right + tableRoom,
          bottom - press,
          free.right,
          bottom,
        );
      }

      Rect viewFor(Rect bar) =>
          Rect.fromLTRB(bar.left, free.top, bar.right, bar.top - tableRoom);
      // The widest card that fits beside a lane made for it is found by
      // halving: one too wide gets too wide a lane, and no longer fits.
      var cardWidth = 8.0;
      var tooWide = fitIn(free, double.infinity).cardWidth + 1;
      while (tooWide - cardWidth > 1) {
        final tried = ((cardWidth + tooWide) / 2).floorToDouble();
        final view = viewFor(barFor(laneFor(tried)));
        if (fitIn(view, double.infinity).cardWidth >= tried) {
          cardWidth = tried;
        } else {
          tooWide = tried;
        }
      }
      // The cards are no larger than the lane was made for.
      final lane = laneFor(cardWidth);
      final bar = barFor(lane);
      final view = viewFor(bar);
      return (view: view, lane: lane, bar: bar, fit: fitIn(view, cardWidth));
    }

    // Hands down the left side. The narrower they are, the more room there
    // is for the table. Of all the panels that are large enough to read,
    // and have an avatar that is large enough for its face to be seen over
    // the cards it holds, the one chosen is a balance of the two, in which
    // the size of the cards on the table counts for a good deal more.
    final sideH = max(
      8.0,
      min(
        (inner.height - between) / playerCount,
        PanelLayout.tallest * largest,
      ).floorToDouble(),
    );
    final tried = [
      for (final panel in PanelLayout.choices(
        sideH,
        largest: largest,
        least: least,
        widest: w * 0.38,
      ))
        (panel: panel, laid: around(panel.size, low: false)),
    ];
    double balance(({PanelLayout panel, _Laid laid}) choice) =>
        pow(choice.laid.fit.cardWidth, 5) * choice.panel.merit;
    final faces = tried.where((choice) => choice.panel.showsFace);
    final side = (faces.isEmpty ? tried : faces).reduce(
      (a, b) => balance(b) > balance(a) ? b : a,
    );

    // Hands in a row along the bottom, each as low as its width lets it be.
    final rowW = max(
      8.0,
      ((inner.width - between) / playerCount).floorToDouble(),
    );
    final row = PanelLayout.inRow(rowW, largest: largest, highest: h * 0.4);
    final rowH = row.size.height;
    final bottom = around(row.size, low: true);

    handsBelow = bottom.fit.cardWidth > side.laid.fit.cardWidth * 1.08;
    hand = handsBelow ? row : side.panel;
    panels = [
      for (var i = 0; i < playerCount; i++)
        (handsBelow
                ? Offset(inner.left + i * (rowW + gap), inner.bottom - rowH)
                : Offset(inner.left, inner.top + i * (sideH + gap))) &
            hand.size,
    ];

    // Clusters take more room, but that is no business of the hands: they are the
    // same in every look.
    final _Laid laid;
    if (clusters == null) {
      laid = handsBelow ? bottom : side.laid;
    } else {
      laid = around(
        hand.size,
        low: handsBelow,
        fitted: (view, widest) => _Fit.clustered(
          Camera.roomIn(view.size),
          gap,
          menuRoom,
          widest,
          clusters,
          patrons: patronCount,
          // However many buttons there are, the cards are the same.
          corner: 3 * leastButton + 2 * gap,
        ),
      );
    }
    view = laid.view;
    _layTable(laid.fit, patronCount, leastButton: leastButton);
    _layStage(laid.lane);
    buttons = _layButtons(laid.bar);

    // No larger than it takes to hit each kind of token.
    final across = [
      (min(w, h) * 0.88).clamp(300.0, 440.0),
      view.width * 0.98,
      view.height * 0.98 * handBackShape,
    ].reduce(min).floorToDouble();
    handBack = Rect.fromCenter(
      center: view.center,
      width: across,
      height: across / handBackShape,
    );
  }

  // How loosely things lie on the table: the least room between them, all as
  // shares of a card's width. The larger these are, the smaller everything
  // on the table is.

  /// Between everything and the edge of the table. A full deck there leans
  /// outward, and stays in view.
  static const double _around = 0.2;

  /// Between the cards of a row, and between the rows. Those are seen from
  /// the front, and a full deck would stand before the row behind it if they
  /// were no further apart than the cards. No card is nearer to another than
  /// two hands are to each other.
  static const double _cardsApart = 0.15;
  static const double _rowsApart = 0.25;

  /// Between the market, the supply and patrons that are in a column.
  static const double _groupsApart = 0.32;

  /// Between two patrons, and between two piles of tokens. That is a share of
  /// the room for a pile. The space between clusters is in [Clusters].
  static const double _tilesApart = 0.1;
  static const double _pilesApart = 0.12;

  /// Between the market and what is seen of clusters under it.
  static const double _clustersUnder = 0.25;

  /// Between clusters beside the market and the near edge of the table.
  static const double _clusterEdge = 0.14;

  /// How much further apart they are where there is room to spare, as a share of a
  /// token's width.
  static const double _clustersLoosened = 0.6;

  /// How much further apart cards and rows are where there is room to spare,
  /// and how much more is then left around everything, far and near.
  static const double _cardsLoosened = 0.08;
  static const double _rowsLoosened = 0.16;
  static const double _aroundLoosened = 0.12;

  /// How much higher each card makes a deck, as a share of a card's height.
  /// This is about what a real card measures.
  static const double _ply = 0.0034;

  /// How wide a patron tile is, as a share of a card's width. It is square
  /// on every screen, wherever it lies. The cards leave this much room for
  /// it. Where there is more to spare it is larger, up to a card's width.
  static const double _tileShare = 0.8;

  /// How wide a token is, as a share of the room its pile has.
  static const double _tokenShare = 0.86;

  /// How wide the room for a pile may be, as a share of a card's width.
  /// Tokens are no bigger than suits the cards.
  static const double _suitedCell = 0.72;

  /// How far what is staged is from what is behind it, as a share of a
  /// card's height: enough for it to throw a little shadow there. And how
  /// far reserved cards are above the table while they are looked at.
  static const double _stageClear = 0.05;
  static const double _showClear = 0.12;

  /// And how far the cards of a deck are above it that are laid out over the
  /// market.
  static const double _laidLift = 0.03;

  // ---- On the screen

  /// The space left between neighbouring things there.
  late final double gap;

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

  /// How far it is from one corner of the screen to the opposite one.
  late final double _across;

  /// How many buttons there are in the corner.
  final int cornerCount;

  /// Those buttons, side by side: in the far right corner of the view, where
  /// the table leaves room for them. The last is the furthest to the right.
  late final List<Rect> corner;

  /// Where each player's move in the making lies: beside their own hand,
  /// level with the middle of it.
  late final List<StageSpots> stages;

  /// The buttons to make it with, under the table.
  late final MoveButtons buttons;

  /// The panel in which a player chooses the tokens to hand back: over the
  /// middle of the table.
  late final Rect handBack;

  // ---- On the table, measured flat from its far left corner

  /// The table, all of it. What is seen beyond its edges is behind it.
  late final Rect table;

  /// The size of a card, and how thick a card lying by itself is drawn.
  /// That is thicker than life, or its edge would not show at all.
  late final Size card;
  late final double cardThickness;

  /// Where each deck stands, tier 1 first.
  late final List<Rect> decks;

  /// The market slots of each tier, tier 1 first.
  late final List<List<Rect>> cards;

  /// The patron tiles, which are square, and how thick they are. They lie in
  /// a row along the far edge, from the left, or one behind another down the
  /// right edge, the far one first.
  late final List<Rect> patrons;
  late final double patronThickness;

  /// The room for each supply pile: the five resources in order, then the
  /// wild tokens. They stand to the right of the market, one behind another,
  /// or two abreast where the table is wide enough for that to cost the cards
  /// nothing.
  ///
  /// Of a cluster it is all that it stands on.
  late final List<Rect> piles;

  /// How the tokens stand in clusters, if they do, and where the far left corner of
  /// each rank of them is.
  late final Clusters? clusters;
  late final List<Offset> _ranks;

  /// How far off on the table what is seen of each rank begins, and after those where
  /// the last ends, with half the space to the next.
  late final List<double> _borders;

  /// How wide a token is, and how thick.
  late final double token;
  late final double tokenThickness;

  Size get tokenSize => Size.square(token);

  /// How wide a patron tile is, and how deep.
  late final double patron;

  Size get patronSize => Size.square(patron);

  /// How high a deck of this many cards stands.
  double deckThickness(int cards) =>
      cards <= 0 ? 0 : cardThickness + (cards - 1) * card.height * _ply;

  void _layTable(_Fit fit, int patronCount, {required double leastButton}) {
    final room = fit.room;
    final cardW = fit.cardWidth;
    final cardH = (cardW / cardShape).floorToDouble();
    card = Size(cardW, cardH);
    cardThickness = max(1.6, cardH * 0.02);
    token = fit.token;
    tokenThickness = token * 0.09;
    final around = cardW * _around;

    // The supply is in a column of its own beside the market, or under that. It
    // takes some of the depth there, and so does what is kept for the buttons
    // beyond it all.
    final beneath = fit.clusters?.place == ClusterPlace.under;
    final underH = fit.supplyUnder;
    final beyondH = fit.menuBeyondAll ? fit.menuRoom : 0.0;
    final deepest = room.height - 2 * around - underH - beyondH;

    // The rows of the market, further apart where there is depth to spare.
    // Patrons in a row are one more, along the far edge.
    final inRow = fit.patronsInRow;
    final leastTile = (cardW * _tileShare).floorToDouble();
    final leastRowGap = cardW * _rowsApart;
    final spareH =
        deepest -
        3 * cardH -
        2 * leastRowGap -
        (inRow ? leastTile + leastRowGap : 0);
    final rowGap = max(
      1.0,
      leastRowGap + min(spareH / (inRow ? 3 : 2), cardW * _rowsLoosened),
    ).floorToDouble();
    final gridH = 3 * cardH + 2 * rowGap;

    // From the left: the decks and four columns of the market, the supply,
    // and the patrons where they are not in a row. Width to spare goes
    // between the columns first.
    final supplyW = fit.supplyWidth;
    final leastColGap = max(gap, cardW * _cardsApart);
    var spareW = max(
      0.0,
      room.width -
          2 * around -
          5 * cardW -
          4 * leastColGap -
          (beneath ? 0 : cardW * _groupsApart + supplyW) -
          (inRow ? 0 : cardW * _groupsApart + leastTile),
    );
    final looser = min(spareW / 4, cardW * _cardsLoosened);
    final colGap = (leastColGap + looser).floorToDouble();
    spareW -= 4 * looser;
    final marketW = 5 * cardW + 4 * colGap;

    // The tiles are as large as there is room for one way and the other: in
    // a row that is what the market leaves of the depth, and its width for
    // all of them; in a column, what it leaves of the width, and its depth.
    final tileGap = cardW * _tilesApart;
    double tileIn(double length) =>
        (length - (patronCount - 1) * tileGap) / patronCount;
    var tile = max(
      6.0,
      (inRow
              ? [cardW, deepest - gridH - rowGap, tileIn(marketW)]
              : [cardW, leastTile + spareW, tileIn(gridH)])
          .reduce(min)
          .floorToDouble(),
    );
    if (!inRow) spareW = max(0.0, spareW - max(0.0, tile - leastTile));

    // What is left after that goes between the market, the supply and the
    // patrons, and then to both sides of them all.
    final groups = (beneath ? 0 : 1) + (inRow ? 0 : 1);
    final further = min(spareW / (groups + 2), cardW * _groupsApart);
    final groupGap = cardW * _groupsApart + further;
    final left = (around + (spareW - groups * further) / 2).floorToDouble();
    final beyondMarket = left + marketW + groupGap;
    final supplyX = beneath ? (room.width - supplyW) / 2 : beyondMarket;
    final tileRoom = tile;

    // The table is as deep as the deeper of the two, the supply in its column
    // or all the rest, or a little more, with both in the middle of it.
    final tilesH = inRow ? tile + rowGap : 0.0;
    final blockH = tilesH + gridH + underH;
    final rest = beyondH + blockH + 2 * around;
    final least = max(rest, fit.supplyDepth);
    final depth =
        least + min(max(0.0, room.height - least), 2 * cardW * _aroundLoosened);
    table = Rect.fromLTWH(0, 0, room.width, depth);
    final blockTop = beyondH + ((depth - beyondH - blockH) / 2).floorToDouble();
    final gridTop = blockTop + tilesH;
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

    // The eye is placed to see all of this.
    camera = Camera.over(table, view);
    clusters = fit.clusters;
    if (clusters == null) {
      _layPiles(fit, supplyX, depth, rest);
    } else {
      _layClusters(
        supplyX,
        beneath
            ? gridTop + gridH + cardW * _clustersUnder
            : fit.menuRoom + fit.headroom,
        depth - (beneath ? around : cardW * _clusterEdge),
      );
    }

    // The buttons go in the far right corner of the view. They are over the
    // supply, or over patrons in a column beyond that or beyond the market. Where
    // a row of patrons reaches under them they are no wider than they need be.
    final cornerX = !beneath && (inRow || fit.menuRoom > 0)
        ? supplyX
        : inRow
        ? table.right - cardW * 1.4
        : beyondMarket + (beneath ? 0 : supplyW + groupGap) - tileGap;
    corner = _layCorner(
      Offset(cornerX, 0),
      Offset(cornerX, max(fit.menuRoom, fit.leastMenu)),
      leastButton,
    );
    final clear = corner.first.bottomLeft + Offset(-tileGap, tileGap);

    // The patrons lie along a line in the middle of the width of the market,
    // or of its depth, or of what the buttons leave of that where they reach
    // out over it. If that is too short for them they are all smaller.
    final double from;
    final double to;
    if (inRow) {
      final edge = cards[0].last.right;
      final near = camera.project(Offset(0, gridTop - rowGap)).dy;
      final under = camera.project(Offset(0, blockTop)).dy >= clear.dy;
      from = left;
      to = under
          ? edge
          : min(
              edge,
              camera.unproject(Offset(clear.dx, near)).dx.floorToDouble(),
            );
    } else {
      from = max(gridTop, camera.unproject(clear).dy.ceilToDouble());
      to = gridTop + gridH;
    }
    tile = max(6.0, min(tile, tileIn(to - from)).floorToDouble());
    patron = tile;
    patronThickness = max(2.0, tile * 0.08);
    final apart = patronCount < 2
        ? 0.0
        : max(
            0.0,
            min(
              (to - from - patronCount * tile) / (patronCount - 1),
              max(tileGap, tile * 0.25),
            ).floorToDouble(),
          );
    final line = patronCount * tile + (patronCount - 1) * apart;
    final middle = inRow ? (from + to) / 2 : gridTop + gridH / 2;
    final first = max(from, (middle - line / 2).floorToDouble());
    final columnX =
        beyondMarket +
        (beneath ? 0 : supplyW + groupGap) +
        (tileRoom - tile) / 2;
    patrons = [
      for (var i = 0; i < patronCount; i++)
        inRow
            ? Rect.fromLTWH(
                first + i * (tile + apart),
                gridTop - rowGap - tile,
                tile,
                tile,
              )
            : Rect.fromLTWH(columnX, first + i * (tile + apart), tile, tile),
    ];
  }

  /// The piles of tokens from [left] on, one behind another or two abreast, on a
  /// table that is so deep. What is beside them needs no more than [rest] of that.
  /// They have the room for the corner buttons beyond them, which reach to the
  /// edge, and a little space before the first pile for a full one to rise into.
  void _layPiles(_Fit fit, double left, double depth, double rest) {
    final cell = fit.cell;
    final abreast = fit.abreast;
    final ranks = tokenKinds ~/ abreast;
    final pileGap = cell * _pilesApart;
    final least = fit.supplyDepth;
    final spread =
        pileGap +
        max(
          0.0,
          min((rest - least) / (ranks - 1), cell * (abreast == 1 ? 0.25 : 0.5)),
        );
    final columnH = least + (ranks - 1) * (spread - pileGap);
    final first =
        fit.menuRoom + fit.headroom + ((depth - columnH) / 2).floorToDouble();
    _ranks = const [];
    piles = [
      for (var i = 0; i < tokenKinds; i++)
        Rect.fromLTWH(
          left + (i % abreast) * (cell + pileGap),
          first + (i ~/ abreast) * (cell + spread),
          cell,
          cell,
        ),
    ];
  }

  /// The clusters of tokens from [left] on, one rank of them behind another. They
  /// stand up and are seen further off than they are, and it is what is seen of them
  /// that begins at [far]. What there is to spare as far as [near] goes between them.
  void _layClusters(double left, double far, double near) {
    final Clusters(:ranks, :deep, :abreast, :kinds) = clusters!;
    final least = Clusters.apart * token;
    List<double> from(double first, double apart) =>
        clusters!.ranksFrom(first, camera, token: token, apart: apart);
    // They are as far from each other as there is room for, but not too far. Half as
    // much more is left before the first and after the last.
    double spare(double more) =>
        near - more / 2 - from(far + more / 2, least + more).last;
    var more = token * _clustersLoosened;
    if (spare(more) < 0) {
      var most = more;
      more = 0;
      while (most - more > 0.1) {
        final tried = (more + most) / 2;
        if (spare(tried) < 0) {
          most = tried;
        } else {
          more = tried;
        }
      }
    }
    final apart = least + more;
    final first = far + more / 2 + max(0.0, spare(more) / 2);
    final places = from(first, apart).take(ranks);
    _ranks = [for (final y in places) Offset(left, y)];
    _borders = [
      first - apart / 2,
      for (final (rank, y) in places.indexed)
        y + deep[rank] * token + apart / 2,
    ];
    piles = [
      for (final Cluster(:kind, :foot) in kinds)
        _measured(foot).shift(_ranks[kind ~/ abreast]),
    ];
  }

  /// What is so large in widths of a token, on the table.
  Rect _measured(Rect inTokens) => Rect.fromLTRB(
    inTokens.left * token,
    inTokens.top * token,
    inTokens.right * token,
    inTokens.bottom * token,
  );

  /// Where the tokens of a kind can be tapped. That is where they are seen, which
  /// is some way beyond where they stand if they are high.
  Path reach(int kind) {
    final clusters = this.clusters;
    if (clusters == null) {
      final Rect(:left, :top, :right, :bottom) = piles[kind];
      return Path()
        ..addRect(Rect.fromLTRB(left, top - token * 0.25, right, bottom));
    }
    // From the nearest of their feet to the top of the highest there can be, and half
    // way to the clusters on every side.
    final rank = kind ~/ clusters.abreast;
    final room = _measured(
      clusters.kinds[kind].room.inflate(Clusters.between / 2),
    ).shift(_ranks[rank]);
    final far = _borders[rank];
    final near = _borders[rank + 1];
    double above(double x) =>
        camera.topOf(Offset(x, room.center.dy), clusters.high * token).dx;
    return Path()..addPolygon([
      Offset(above(room.left), far),
      Offset(above(room.right), far),
      Offset(room.right, near),
      Offset(room.left, near),
    ], true);
  }

  /// The buttons in the far right corner of the view, over the room kept for
  /// them on the table, of which the left edge runs from [far] to [near]:
  /// no further down than that room is seen, and no higher than a button
  /// needs to be, however much of the view is to spare. Where that room is
  /// too narrow for all of them, each as wide as the [least] that can be hit,
  /// they reach out beyond it.
  List<Rect> _layCorner(Offset far, Offset near, double least) {
    final end = camera.project(near);
    final seen = end.dy - camera.project(far).dy;
    final apart = gap * (cornerCount - 1);
    final room = max(least, (view.right - end.dx - apart) / cornerCount);
    final high = max(
      8.0,
      [end.dy - view.top, seen * 1.4, room * 1.1].reduce(min),
    );
    final wide = min(room, max(least, high * 1.25));
    return [
      for (var i = cornerCount - 1; i >= 0; i--)
        Rect.fromLTWH(
          view.right - (i + 1) * wide - i * gap,
          view.top,
          wide,
          high,
        ),
    ];
  }

  /// Lays out what each player stages, along the [lane] between the hands
  /// and the table. It is as large as on the table, and in the middle both
  /// ways: level with the middle of their hand, as near as the lane lets it
  /// be, and half way between the hand and the table.
  ///
  /// It is a card by itself that is level with the middle of the hand, or
  /// three tokens together. The wild token has its place beyond the card. Tokens that
  /// stand up have room for all that is seen of them.
  void _layStage(Rect lane) {
    // All of them have as much as whichever is seen to be the highest.
    final (beyond, before) = [
      for (final resource in Resource.values) _seenBeyond(resource.index),
    ].reduce((a, b) => (max(a.$1, b.$1), max(a.$2, b.$2)));
    final (wildBeyond, wildBefore) = _seenBeyond(wildKind);
    Rect rimIn(Rect spot, double beyond) =>
        spot.topLeft.translate(0, beyond) & tokenSize;
    stages = [
      for (final panel in panels)
        () {
          final [card, wild] = _inLane(lane, panel, [
            this.card,
            Size(token, wildBeyond + token + wildBefore),
          ], level: 1);
          final tokens = _inLane(
            lane,
            panel,
            List.filled(takeLimit, Size(token, beyond + token + before)),
            level: takeLimit,
          );
          return StageSpots(
            card: card,
            wild: rimIn(wild, wildBeyond),
            tokens: [for (final spot in tokens) rimIn(spot, beyond)],
          );
        }(),
    ];
  }

  /// From where a kind of token is seen, on the table and wherever it goes from there:
  /// how far a point of it is seen from what is one unit under it.
  Offset leanOf(int kind) => camera.leanAt(piles[kind].center);

  /// How much more is seen of a token than there would be of a chip, beyond that and
  /// before it: what is higher than its rim, and its side. A lid that is open may go
  /// on beyond the room that a chip has as well.
  (double, double) _seenBeyond(int kind) {
    if (clusters == null) return (0, 0);
    final Cluster(:footing, stature: (:rim, step: _, :top)) =
        clusters!.kinds[kind];
    final lean = leanOf(kind).dy.abs();
    final lid = max(0.0, (footing.lid ?? 0) - 0.5);
    return ((lid + (top - rim) * lean) * token, rim * lean * token);
  }

  /// All that is seen of a token of that [kind] that is staged in a [spot].
  Rect stagedIn(Rect spot, int kind) {
    final (beyond, before) = _seenBeyond(kind);
    return Rect.fromLTRB(
      spot.left,
      spot.top - beyond,
      spot.right,
      spot.bottom + before,
    );
  }

  /// Where things of these [sizes] lie one after another along the [lane],
  /// with the middle of the first few of them, [level] in number, by the
  /// middle of [panel].
  List<Rect> _inLane(
    Rect lane,
    Rect panel,
    List<Size> sizes, {
    required int level,
  }) {
    final apart = (gap * 0.75).roundToDouble();
    double along(Size size) => handsBelow ? size.width : size.height;
    double together(Iterable<Size> sizes) =>
        sizes.map(along).reduce((a, b) => a + b) + (sizes.length - 1) * apart;
    final length = together(sizes);
    final first = together(sizes.take(level));
    // Whatever would stick out at the end of the lane is moved back into it.
    double from(double middle, double start, double end) =>
        max(start, min(middle - first / 2, end - length));
    var at = handsBelow
        ? from(panel.center.dx, lane.left, lane.right)
        : from(panel.center.dy, lane.top, lane.bottom);
    final across = handsBelow
        ? lane.center.dy
        : (panel.right + _tableEdgeAt(at + first / 2)) / 2;
    return [
      for (final size in sizes)
        () {
          final middle = at + along(size) / 2;
          at += along(size) + apart;
          return Rect.fromCenter(
            center: handsBelow
                ? Offset(middle, across)
                : Offset(across, middle),
            width: size.width,
            height: size.height,
          );
        }(),
    ];
  }

  /// Where a player's reserved cards are held up to be looked at: in the
  /// middle of the view of the table, side by side, and as large as the
  /// cards on it. This is number [index] of [count].
  Rect shown(int index, int count) {
    final apart = card.width * 0.22;
    final across = count * card.width + (count - 1) * apart;
    return Rect.fromLTWH(
      view.center.dx - across / 2 + index * (card.width + apart),
      view.center.dy - card.height / 2,
      card.width,
      card.height,
    );
  }

  /// How far apart the cards of a deck are that are laid out: as far as those
  /// of the market.
  double get _deckStep => cards[0][1].left - cards[0][0].left;

  /// How many places there are for them, side by side: over the market and as
  /// far beyond it as the table goes. The last is where they pile up.
  late final int deckRow =
      marketSize +
      max(
        0,
        ((table.right - card.width * _around - cards[0].last.right) / _deckStep)
            .floor(),
      );

  /// How far a finger goes to move the cards of the deck of [tier] along by
  /// one.
  double deckStepOf(int tier) =>
      _deckStep *
      camera.scaleAt(cards[tier - 1].first.center, card.height * _laidLift);

  /// Where a card is that has come off its deck to be looked at.
  ///
  /// It lifts off the deck, turns over and lies down over the nearest place
  /// of the market. From there it goes from one place to the next as others
  /// follow, and at the last it lies on those that came before it. All that
  /// goes by how many places it has [OffDeck.passed], so that a finger can
  /// hold it anywhere on the way.
  Pose _offDeck(OffDeck place) {
    final OffDeck(:tier, :height, :order, :passed) = place;
    final row = cards[tier - 1].first.center;
    Pose after(int places) {
      if (places == 0) return poseOf(OnDeck(tier, height), PieceType.card);
      final piled = places < deckRow ? 0.0 : deckThickness(order);
      return Pose(
        row + Offset(_deckStep * (min(places, deckRow) - 1), 0),
        lift: card.height * _laidLift + piled,
        ground: piled == 0 ? 0 : card.height * _laidLift + piled,
      );
    }

    final places = passed.floor();
    if (places >= deckRow || passed == places) return after(places);
    return Pose.between(
      after(places),
      after(places + 1),
      passed - places,
      hop: places == 0 ? hopOf(PieceType.card) : 0,
      steady: true,
    );
  }

  /// About where on the screen such a card is seen.
  Rect seenOffDeck(OffDeck place) {
    final pose = _offDeck(place);
    final corner = card.bottomRight(Offset.zero) / 2;
    return Rect.fromPoints(
      camera.project(pose.centre - corner, pose.lift),
      camera.project(pose.centre + corner, pose.lift),
    );
  }

  /// Where a card or patron that scores is held up while everyone looks at
  /// the scores, and how far it is turned.
  ///
  /// What a player has lies next to their hand: along it to the right, or
  /// upwards where the hands are along the bottom. Nearest to the hand are
  /// the cards of the first tier, then those of the next, and the patrons
  /// are furthest out. The groups of all the players are in line, and one
  /// that nobody has anything in takes no room. The cards of a group are
  /// fanned out a little, each over the one before it but for its left edge,
  /// where its points are.
  ({Rect spot, double tilt}) scored(OnScores place) {
    var laid = _scores;
    if (laid == null || laid.spread != place.spread) {
      laid = _scores = _ScoreLayout(this, place.spread);
    }
    return laid.of(place);
  }

  /// How things were laid out for that the last time.
  _ScoreLayout? _scores;

  /// Next to the hand of [player], where it says that nothing of theirs
  /// scores.
  Rect noScore(int player) {
    final strip = scoreStrip(player);
    final size = Size(min(strip.width, card.width * 2), card.height * 0.4);
    return handsBelow
        ? Rect.fromLTWH(
            strip.center.dx - size.width / 2,
            strip.bottom - size.height,
            size.width,
            size.height,
          )
        : Rect.fromLTWH(
            strip.left,
            strip.center.dy - size.height / 2,
            size.width,
            size.height,
          );
  }

  /// The part of the screen for what [player] has that scores.
  Rect scoreStrip(int player) {
    final panel = panels[player];
    final apart = 3 * gap;
    return handsBelow
        ? Rect.fromLTRB(panel.left, view.top, panel.right, panel.top - apart)
        : Rect.fromLTRB(
            panel.right + apart,
            panel.top,
            view.right,
            panel.bottom,
          );
  }

  /// How far to the left the table is seen to reach at a height on the
  /// screen: less the higher up, since its edges draw together into the
  /// distance.
  double _tableEdgeAt(double y) {
    final at = camera.unproject(Offset(view.left, y)).dy;
    return camera
        .project(Offset(table.left, at.clamp(table.top, table.bottom)))
        .dx;
  }

  /// The buttons, in the [bar] under the table, and the number of tokens at
  /// the left end of it. The first button is under the middle of the table
  /// where there is room for the others to the right of that, and further to
  /// the left where there is not.
  MoveButtons _layButtons(Rect bar) {
    final apart = 2 * gap;
    final stop = min(bar.height * 1.3, bar.width * 0.15).floorToDouble();
    final number = min(bar.height * 2.4, bar.width * 0.2).floorToDouble();
    final act = min(
      bar.height * 3.2,
      (bar.width - number - stop - 4 * apart) / 2,
    ).floorToDouble();
    final others = 2 * apart + act + stop + gap;
    final left = max(
      bar.left + number + apart,
      min(bar.center.dx - act / 2, bar.right - others - act),
    ).floorToDouble();
    Rect button(double from, double width) =>
        Rect.fromLTWH(from, bar.top, width, bar.height);
    final first = button(left, act);
    final second = button(first.right + apart, act);
    return MoveButtons(
      count: button(bar.left, number),
      first: first,
      second: second,
      cancel: button(second.right + apart + gap, stop),
    );
  }

  /// Where the token at [level] of a supply pile lies, seen from above.
  /// Level 0 is on the table. No pile is quite straight. Those in a cluster have
  /// levels too: the highest is the first to be taken.
  Rect pileToken(int kind, int level) {
    if (clusters case final clusters?) {
      return Rect.fromCenter(
        center:
            _ranks[kind ~/ clusters.abreast] +
            _spotOf(clusters, kind, level).at * token,
        width: token,
        height: token,
      );
    }
    final sway = ((kind * 3 + level * 5) % 5 - 2) * token * 0.012;
    return Rect.fromCenter(
      center: piles[kind].center.translate(sway, 0),
      width: token,
      height: token,
    );
  }

  static Spot _spotOf(Clusters clusters, int kind, int level) {
    final spots = clusters.kinds[kind].spots;
    return spots[level % spots.length];
  }

  /// How high what it stands or lies on is.
  double pileLift(int kind, int level) => switch (clusters) {
    null => level * tokenThickness,
    final clusters => _spotOf(clusters, kind, level).lift * token,
  };

  /// Where a place is, for a piece of the given type.
  Pose poseOf(Place place, PieceType type) {
    // What is off the table is on the screen: a symbol in a hand, a spot in
    // the staging area, or a card held up over the table. A piece there is
    // held up to face the viewer, at the point of the table that is seen
    // behind the spot and at the size of the spot. [clear] is how far it is
    // from what its shadow falls on.
    Pose held(
      Rect spot,
      double width, {
      double turned = 0,
      double clear = 0,
      double tilt = 0,
      double opacity = 1,
    }) {
      final centre = camera.unproject(spot.center);
      return Pose(
        centre,
        scale: spot.width / (width * camera.scaleAt(centre)),
        turned: turned,
        tilt: tilt,
        ground: -clear,
        facing: 1,
        opacity: opacity,
      );
    }

    // A piece in a hand is not drawn: the symbol there stands for it.
    Pose inHand(
      int player,
      Rect spot,
      double width, {
      double turned = 0,
      double tilt = 0,
    }) => held(
      spot.shift(panels[player].topLeft),
      width,
      turned: turned,
      tilt: tilt,
      opacity: 0,
    );

    StageSpots spotsOf(int player) =>
        stages[player.clamp(0, stages.length - 1)];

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
          spotsOf(player).card,
          card.width,
          turned: faceUp ? 0 : 1,
          clear: card.height * _stageClear,
        );
      case OffDeck():
        return _offDeck(place);
      case OnShow(:final index, :final count):
        return held(
          shown(index, count),
          card.width,
          clear: card.height * _showClear,
        );
      case OnScores():
        final (:spot, :tilt) = scored(place);
        return held(
          spot,
          type == PieceType.patron ? patron : card.width,
          clear: card.height * _stageClear,
          tilt: tilt,
        );
      case InLine(:final index):
        return Pose(
          patrons[index.clamp(0, patrons.length - 1)].center,
          tilt: _tilt(index + 40) * 0.6,
        );
      case InPile(:final kind, :final level):
        final under = pileLift(kind, level);
        return Pose(pileToken(kind, level).center, lift: under, ground: under);
      case AmongStaged(:final player, :final index):
        return held(
          spotsOf(player).tokens[index],
          token,
          clear: card.height * _stageClear,
        );
      case WithStaged(:final player):
        return held(
          spotsOf(player).wild,
          token,
          clear: card.height * _stageClear,
        );
      case HeldTokens(:final player, :final kind):
        return inHand(player, hand.tokens[kind], token);
      case HeldCards(:final player, :final resource):
        final spot = hand.bonuses[resource.index];
        return inHand(player, spot.deflate(spot.width * 0.1), card.width);
      case HeldReserved(:final player, :final index, :final count):
        final (:spot, :tilt) = hand.reserved(index, count);
        return inHand(player, spot, card.width, turned: 1, tilt: tilt);
      // A patron is shown in a hand by nothing but the points it is worth.
      case HeldPatrons(:final player):
        final spot = Rect.fromCenter(
          center: hand.points.center,
          width: hand.points.height,
          height: hand.points.height,
        );
        return inHand(player, spot.deflate(spot.width * 0.1), patron);
      case Midway(:final from, :final to, :final progress):
        return Pose.between(
          poseOf(from, type),
          poseOf(to, type),
          progress,
          hop: hopOf(type),
        );
    }
  }

  /// How far a piece of this type is seen to go from one place to another, as
  /// a share of the way from one corner of the screen to the opposite one.
  double wayBetween(PieceType type, Place from, Place to) {
    Offset seen(Place place) {
      final pose = poseOf(place, type);
      return camera.project(pose.centre, pose.lift);
    }

    return (seen(to) - seen(from)).distance / _across;
  }

  /// Where the number of tokens of a kind is, on the table and above it, if there
  /// are so many of them: over the far left of the top of their pile, or before the
  /// left side of their cluster, wherever that ends.
  (Offset, double) countAt(int kind, int count) {
    if (clusters case final clusters?) {
      final Cluster(:label, :stature) = clusters.kinds[kind];
      return (
        _ranks[kind ~/ clusters.abreast] + label * token,
        stature.rim * token * 0.63,
      );
    }
    final top = pileToken(kind, count - 1);
    return (
      top.center - Offset(0.33, 0.33) * top.width,
      count * tokenThickness,
    );
  }

  /// How high a piece of this type rises from the table on its way.
  double hopOf(PieceType type) => switch (type) {
    PieceType.card => card.height * 0.3,
    PieceType.token => token * 0.55,
    PieceType.patron => patron * 0.5,
  };

  /// Which of two pieces at rest is drawn over the other: the one with the
  /// higher number. Things nearer the viewer, and higher in a pile, hide
  /// what is behind and beneath them.
  int depthOf(Place place) => switch (place) {
    InLine() => 0,
    InMarket() => 1,
    InPile(:final kind, :final level) =>
      100 + (_behind[(kind, level)] ?? kind * 20 + level),
    OnStage() => 300,
    AmongStaged(:final index) => 310 + index,
    WithStaged() => 320,
    OnShow(:final index) => 400 + index,
    OffDeck(:final order) => 400 + order,
    OnScores(:final index) => 400 + index,
    _ => 500,
  };

  /// How many of the tokens in clusters are behind each of them, or under it.
  late final Map<(int, int), int> _behind = () {
    final clusters = this.clusters;
    if (clusters == null) return const <(int, int), int>{};
    // Whatever stands up leans outward, so of two side by side the outer is behind.
    double outward(Offset at) => (at.dx - camera.lookAt.dx).abs();
    int compare((int, int) a, (int, int) b) {
      final ((kind, level), (other, higher)) = (a, b);
      final here = pileToken(kind, level).center;
      final there = pileToken(other, higher).center;
      return [
        if (kind != other) ...[
          kind ~/ clusters.abreast - other ~/ clusters.abreast,
          outward(piles[other].center).compareTo(outward(piles[kind].center)),
        ],
        pileLift(kind, level).compareTo(pileLift(other, higher)),
        (here.dy - outward(here) * 0.2).compareTo(
          there.dy - outward(there) * 0.2,
        ),
      ].firstWhere((order) => order != 0, orElse: () => 0);
    }

    final all = [
      for (final Cluster(:kind, :spots) in clusters.kinds)
        for (var level = 0; level < spots.length; level++) (kind, level),
    ]..sort(compare);
    return {for (final (i, token) in all.indexed) token: i};
  }();

  /// Nothing put down by hand lies quite straight.
  static double _tilt(int seed) => ((seed * 37) % 7 - 3) * 0.004;
}

/// Where everything lies that is out of the hands to show what everyone's
/// points are made of, on a screen laid out in a given way.
///
/// The groups follow one another away from the hands, and all the cards of a
/// group lie in one fan. Upright, where there is little room across and much
/// along, a group can be several fans one above another instead.
class _ScoreLayout {
  _ScoreLayout(this.board, this.spread) {
    final below = board.handsBelow;
    final strip = board.scoreStrip(0);
    final along = below ? strip.height : strip.width;
    final across = (below ? strip.width : strip.height) - board.gap;
    final most = [
      for (var tier = 0; tier < tierCount; tier++) spread.most(tier),
    ];
    final present = most.where((count) => count > 0).length;
    final tiles = spread.most(ScoreSpread.patrons);
    final pairs = (tiles / 2).ceil();
    final apart = _apart * max(0, present - (tiles > 0 ? 0 : 1));

    /// Whether everything fits with cards [w] wide and at the most [fan] of
    /// them in a fan. If so, that is how it is laid out, with the cards
    /// spread as far as shows enough of each, or as far as there is room.
    bool fits(double w, int fan) {
      final high = w / cardShape * _fanned;
      final tile = _patronFor(w, across);
      final patrons = tiles == 0 ? 0.0 : pairs * tile + (pairs - 1) * board.gap;
      final free = along - patrons - w * apart;
      final double spare;
      final int hidden;
      if (below) {
        final fans = most.fold(0, (all, count) => all + (count / fan).ceil());
        if (fans * high > free) return false;
        spare = across - w;
        hidden = min(fan, most.reduce(max)) - 1;
      } else {
        if (high > across) return false;
        spare = free - present * w;
        hidden = most.fold(0, (all, count) => all + max(0, count - 1));
      }
      if (spare < hidden * w * _closest) return false;
      card = Size(w, w / cardShape);
      patron = tile;
      largestFan = fan;
      step = hidden == 0 ? 0 : min(_widest, spare / (hidden * w));
      return true;
    }

    // The cards are as large as they can be, and in as few fans. Upright,
    // they still leave room for a few of them side by side.
    final whole = max(1, most.reduce(max));
    var w =
        (below
                ? min(board.card.width * _largestUpright, across * _fanRoom)
                : board.card.width * _largest)
            .floorToDouble();
    bool laid() {
      if (!below) return fits(w, whole);
      for (var fan = whole; fan > 0; fan--) {
        if (fits(w, fan)) return true;
      }
      return false;
    }

    while (!laid() && w > 4) {
      w--;
    }

    var at = 0.0;
    for (var tier = 0; tier < tierCount; tier++) {
      starts.add(at);
      if (most[tier] == 0) continue;
      at +=
          w * _apart +
          (below
              ? (most[tier] / largestFan).ceil() * card.height * _fanned
              : w * (1 + step * (most[tier] - 1)));
    }
    starts.add(at);
  }

  final BoardLayout board;
  final ScoreSpread spread;

  /// The size of the cards, and how wide the patrons are, which are square.
  Size card = Size.zero;
  double patron = 0;

  /// How many cards there are in a fan at the most, and how far each is
  /// beyond the one before it, as a share of its width.
  int largestFan = 1;
  double step = 0;

  /// How far from the hand each group begins.
  final List<double> starts = [];

  /// The space between two groups, as a share of the width of a card.
  static const double _apart = 0.3;

  /// How much higher a fan is than a card, for those at its ends are turned
  /// a little.
  static const double _fanned = 1.1;

  /// The largest a card is, next to those on the table. On an upright screen
  /// those are small, and there is more room here than there.
  static const double _largest = 1.15;
  static const double _largestUpright = 1.4;

  /// The widest a card is on an upright screen, as a share of the room
  /// across: with three in a fan, that shows enough of each.
  static const double _fanRoom = 0.58;

  /// The most and the least of a card that is left to be seen under the
  /// next, as a share of its width: at the least, its points.
  static const double _widest = 0.42;
  static const double _closest = 0.27;

  /// How much further each card of a fan is turned than the one before it,
  /// in radians, and how far they are turned from first to last at the most.
  static const double _turn = 0.05;
  static const double _mostTurned = 0.2;

  /// How large a patron is next to cards [w] wide: as next to those on the
  /// table, as long as two of them can lie side by side [across] the strip.
  double _patronFor(double w, double across) =>
      min((across - board.gap) / 2, w * board.patron / board.card.width);

  ({Rect spot, double tilt}) of(OnScores place) {
    final count = spread.counts[place.player][place.group];
    final from = starts[place.group];
    return place.group == ScoreSpread.patrons
        ? _patron(place, count, from)
        : _card(place, count, from);
  }

  /// The patrons lie two by two, and the last by itself in the middle if it
  /// is alone.
  ({Rect spot, double tilt}) _patron(OnScores place, int count, double from) {
    final strip = board.scoreStrip(place.player);
    final index = place.index;
    final alone = index.isEven && index == count - 1;
    final side = alone ? 0.0 : (index.isEven ? -0.5 : 0.5);
    final pair = index ~/ 2 + 0.5;
    final gap = board.gap;
    final centre = board.handsBelow
        ? Offset(
            strip.center.dx + side * (patron + gap),
            strip.bottom - from - pair * (patron + gap) + gap / 2,
          )
        : Offset(
            strip.left + from + pair * (patron + gap) - gap / 2,
            strip.center.dy + side * (patron + gap),
          );
    return (
      spot: Rect.fromCenter(center: centre, width: patron, height: patron),
      tilt: 0,
    );
  }

  /// The cards of a fan are turned about one point, well below them. Where a
  /// group is in several fans, the first is on top, and all are about as
  /// large.
  ({Rect spot, double tilt}) _card(OnScores place, int count, double from) {
    final strip = board.scoreStrip(place.player);
    final fans = (count / largestFan).ceil();
    final each = (count / fans).ceil();
    final fan = place.index ~/ each;
    final index = place.index % each;
    final inFan = min(each, count - fan * each);

    final turn = inFan < 2 ? 0.0 : min(_turn, _mostTurned / (inFan - 1));
    final tilt = (index - (inFan - 1) / 2) * turn;
    final apart = step * card.width;
    final drop = turn == 0 ? 0.0 : apart / turn * (1 - cos(tilt));
    final wide = card.width + (inFan - 1) * apart;
    final high = card.height * _fanned;
    final (left, middle) = board.handsBelow
        ? (
            strip.center.dx - wide / 2,
            strip.bottom - from - (fans - fan - 0.5) * high,
          )
        : (strip.left + from, strip.center.dy);
    return (
      spot: Rect.fromCenter(
        center: Offset(left + index * apart + card.width / 2, middle + drop),
        width: card.width,
        height: card.height,
      ),
      tilt: tilt,
    );
  }
}

/// One of the ways to set out a table with the tokens in clusters: which way those
/// are, whether the patrons are in a row, how much depth is kept for the buttons in
/// the corner, and how wide the cards are.
typedef _Setting = ({Clusters way, bool inRow, double menu, double card});

/// How large the cards and the tokens can be on a table of a given size,
/// and how the table is best set out for that.
class _Fit {
  /// With the tokens in piles.
  _Fit(this.room, this.gap, this.leastMenu, double widest) {
    // The patrons lie in a row along the far edge unless the cards are
    // larger with them in a column at the right edge, which takes width
    // instead of depth.
    final row = _with(inRow: true);
    final column = _with(inRow: false);
    final best = column.card > row.card * 1.02 ? column : row;
    patronsInRow = identical(best, row);
    abreast = best.abreast;
    cell = best.cell;
    cardWidth = min(best.card, widest);
    token = (cell * BoardLayout._tokenShare).floorToDouble();
    clusters = null;
    menuRoom = max(leastMenu, (cell * _menuShare).floorToDouble());
    headroom = (cell * _headroom).ceilToDouble();
    final ranks = tokenKinds ~/ abreast;
    supplyWidth = cell * (abreast + (abreast - 1) * BoardLayout._pilesApart);
    supplyDepth =
        menuRoom +
        headroom +
        cell * (ranks + (ranks - 1) * BoardLayout._pilesApart) +
        cardWidth * BoardLayout._around;
    supplyUnder = 0;
    menuBeyondAll = false;
  }

  /// With the tokens in clusters, in the best of so many [ways]. The larger the
  /// cards are the less room is left to the tokens, so it is a balance of the two.
  ///
  /// The buttons in the [corner] are at the least so wide on the screen. Where no
  /// depth is kept for them the [patrons] make way for them.
  _Fit.clustered(
    this.room,
    this.gap,
    this.leastMenu,
    double widest,
    List<Clusters> ways, {
    required int patrons,
    required double corner,
  }) {
    // How high things are seen to be goes by how deep the table is. They need the
    // most room on the deepest.
    final camera = Camera.over(Offset.zero & room, Offset.zero & room);
    ({_Setting where, double token})? best;
    var good = 0.0;
    // First with tokens that are large enough to see what is in them, then with
    // whatever there is room for.
    for (final least in const [_leastToken, 0.0]) {
      if (best != null) break;
      for (final inRow in const [true, false]) {
        final most = min(widest, (room.height / _deep(inRow)).floorToDouble());
        for (final way in ways) {
          final beside = way.place == ClusterPlace.beside;
          // With the patrons in a column beyond the clusters the buttons can be over
          // that alone.
          for (final menu in [if (!beside || !inRow) 0.0, leastMenu]) {
            for (var card = most; card >= 8; card--) {
              final weight = pow(card, _cardsCount).toDouble();
              // With cards that small it is no better however large the tokens.
              if (weight * card * _suitedToken <= good) break;
              if (inRow) {
                // They are over the supply, or beside the patrons.
                if (menu == 0 &&
                    _lineOf(patrons) * card + corner > room.width) {
                  continue;
                }
              } else {
                // They are over the patrons, which are not to be too small for it.
                final less = beside || menu == 0 ? leastMenu : 0.0;
                if (_tileIn(card, patrons, less: less) < _leastTile) continue;
                if (menu == 0 &&
                    Camera.reachOver(room, corner) > card * _besideMarket) {
                  continue;
                }
              }
              final tried = (way: way, inRow: inRow, menu: menu, card: card);
              final token = _tokenIn(
                tried,
                camera,
                larger: max(card * least, good / weight),
              );
              if (token == null) continue;
              good = weight * token;
              best = (where: tried, token: token);
            }
          }
        }
      }
    }
    final (:where, :token) =
        best ??
        (
          where: (way: ways.first, inRow: true, menu: leastMenu, card: 8.0),
          token: 4.0,
        );
    final (:way, :inRow, :menu, :card) = where;
    clusters = way;
    patronsInRow = inRow;
    cardWidth = card;
    this.token = token;
    supplyWidth = way.place == ClusterPlace.beside
        ? _acrossOf(where, camera, token)
        : way.wide * token;
    menuRoom = menu;
    final (:from, :end, :after) = _alongOf(where, camera, token);
    final beside = way.place == ClusterPlace.beside;
    menuBeyondAll = !beside;
    headroom = beside ? from - menu : 0;
    supplyDepth = beside ? end + after : 0;
    supplyUnder = beside ? 0 : end + after - menu - card * _deep(inRow);
  }

  /// The stretch of table there is room for.
  final Size room;

  /// The least space between two cards side by side.
  final double gap;

  /// The least depth of table to keep for the buttons in the corner.
  final double leastMenu;

  /// Whether the patrons lie in a row along the far edge, rather than one
  /// behind another down the right edge.
  late final bool patronsInRow;

  /// How many supply piles stand side by side, and the room for one of them.
  late final int abreast;
  late final double cell;

  /// How the tokens stand side by side, if they are not in piles.
  late final Clusters? clusters;

  late final double cardWidth;
  late final double token;

  /// The depth of table kept for those buttons, beyond the supply. Or beyond all
  /// that there is, where the supply is not in a column of its own.
  late final double menuRoom;
  late final bool menuBeyondAll;

  /// The space between that and the supply, for a full pile to rise into.
  late final double headroom;

  /// How wide the supply is, and the least that the table can be deep for it
  /// where it is in a column of its own beside the market; or how much of the
  /// depth it takes under that, with the space before it.
  late final double supplyWidth;
  late final double supplyDepth;
  late final double supplyUnder;

  static const double _menuShare = 0.7;
  static const double _headroom = 0.27;

  /// How much more the size of the cards counts than that of the tokens.
  static const double _cardsCount = 2.6;

  /// How wide a token is at the most, as a share of a card's width, and how wide it
  /// has to be among others for what is in it to be seen.
  static const double _suitedToken =
      BoardLayout._tokenShare * BoardLayout._suitedCell;
  static const double _leastToken = 0.42;

  /// And how wide a patron tile has to be, as a share of a card's width.
  static const double _leastTile = 0.71;

  /// What there is beyond the market, or beyond the clusters beside that, with
  /// patrons in a column, in cards. A little of it is left clear.
  static const double _besideMarket =
      BoardLayout._groupsApart +
      BoardLayout._tileShare +
      BoardLayout._around -
      BoardLayout._tilesApart;

  /// How long a row of so many patrons is, with the space round it, in cards.
  static double _lineOf(int patrons) =>
      patrons * BoardLayout._tileShare +
      (patrons - 1) * BoardLayout._tilesApart +
      2 * BoardLayout._around;

  /// How wide a tile can be with so many in a column, as a share of the width of a
  /// [card]. They have the depth of the market [less] what the buttons reach out
  /// over that.
  double _tileIn(double card, int patrons, {double less = 0}) {
    const market = 3 / cardShape + 2 * BoardLayout._rowsApart;
    // There is as much between them and the buttons as from one to the next.
    final over = less == 0
        ? 0.0
        : max(0.0, less / card + BoardLayout._tilesApart - BoardLayout._around);
    return (market - over - (patrons - 1) * BoardLayout._tilesApart) / patrons;
  }

  /// What the market takes with the patrons and the space round them, from the far
  /// edge to the near one, in cards.
  static double _deep(bool inRow) =>
      3 / cardShape +
      2 * BoardLayout._rowsApart +
      2 * BoardLayout._around +
      (inRow ? BoardLayout._rowsApart + BoardLayout._tileShare : 0);

  /// And from side to side, with the space before the supply if that is [beside]
  /// it, but without the least there is between two cards.
  static double _across(bool inRow, {bool beside = true}) =>
      5 +
      2 * BoardLayout._around +
      (beside ? BoardLayout._groupsApart : 0) +
      (inRow ? 0 : BoardLayout._groupsApart + BoardLayout._tileShare);

  /// How wide a token can be at the most with the clusters like that, if that is
  /// [larger] than so much.
  double? _tokenIn(_Setting where, Camera camera, {required double larger}) {
    final (:way, :inRow, :menu, :card) = where;
    final beside = way.place == ClusterPlace.beside;
    final wide =
        room.width -
        card * _across(inRow, beside: beside) -
        4 * max(gap, card * BoardLayout._cardsApart);
    if (wide < 0) return null;
    if (room.height < (beside ? 0 : menu) + card * _deep(inRow)) return null;
    final across = beside ? wide : room.width;
    bool fits(double token) {
      if (_acrossOf(where, camera, token) > across) return false;
      final (from: _, :end, :after) = _alongOf(where, camera, token);
      return end + after <= room.height;
    }

    final suited = card * _suitedToken;
    var token = larger + 0.01;
    if (token > suited || !fits(token)) return null;
    if (fits(suited)) return suited;
    var tooWide = suited;
    while (tooWide - token > 0.05) {
      final tried = (token + tooWide) / 2;
      if (fits(tried)) {
        token = tried;
      } else {
        tooWide = tried;
      }
    }
    return token;
  }

  /// How much of the width of the table clusters like that take. They lean outward,
  /// and are not to be seen beyond its edge, nor over the patrons.
  double _acrossOf(_Setting where, Camera camera, double token) {
    final (:way, :inRow, menu: _, :card) = where;
    final wide = way.wide * token;
    if (way.place == ClusterPlace.under) {
      return wide +
          2 * way.overhang((room.width + wide) / 2, camera, token) +
          card * BoardLayout._around;
    }
    final clear =
        card * (inRow ? BoardLayout._around : BoardLayout._groupsApart * 0.6);
    final beyond = inRow
        ? BoardLayout._around
        : BoardLayout._around +
              BoardLayout._tileShare +
              BoardLayout._groupsApart;
    final lean = way.overhang(room.width - card * beyond, camera, token);
    return wide + max(0.0, lean - clear);
  }

  /// From where to where they are seen on the table, from its far edge on, and how
  /// much there has to be after that.
  ({double from, double end, double after}) _alongOf(
    _Setting where,
    Camera camera,
    double token,
  ) {
    final (:way, :inRow, :menu, :card) = where;
    final beside = way.place == ClusterPlace.beside;
    final from = beside
        ? max(menu, card * BoardLayout._clusterEdge) + token * Clusters.apart
        : menu +
              card *
                  (_deep(inRow) -
                      BoardLayout._around +
                      BoardLayout._clustersUnder);
    return (
      from: from,
      end: way.endFrom(from, camera, token),
      after: card * (beside ? BoardLayout._clusterEdge : BoardLayout._around),
    );
  }

  /// The best that can be done with the patrons one way or the other.
  ({double card, double cell, int abreast}) _with({required bool inRow}) {
    final single = _piles(1, inRow: inRow);
    final double = _piles(2, inRow: inRow);
    // Piles two abreast need less depth, so their tokens can be larger.
    // They are set out that way when it costs the cards next to nothing.
    final wide =
        double.card >= single.card * 0.97 && double.cell > single.cell * 1.05;
    return wide
        ? (card: double.card, cell: double.cell, abreast: 2)
        : (card: single.card, cell: single.cell, abreast: 1);
  }

  /// The largest cards there is room for with the piles that many abreast,
  /// and the room for a pile that goes with them.
  ({double card, double cell}) _piles(int abreast, {required bool inRow}) {
    // The buttons, the piles and the space between them, from the far edge
    // to the near one: that is the most the room for a pile can be.
    final ranks = tokenKinds ~/ abreast;
    final share = ranks + (ranks - 1) * BoardLayout._pilesApart + _headroom;
    double cellBeside(double card) {
      final free = room.height - card * BoardLayout._around;
      var most = free / (share + _menuShare);
      if (most * _menuShare < leastMenu) most = (free - leastMenu) / share;
      final suited = card * BoardLayout._suitedCell;
      return max(8.0, min(most, suited).floorToDouble());
    }

    // The decks and four cards of the market side by side, then the piles,
    // then the patrons where they are in a column; and three rows of cards,
    // with the patrons as one more where they are in a row.
    final across = _across(inRow);
    final deep = _deep(inRow);
    bool fits(double card) =>
        card * deep <= room.height &&
        card * across +
                4 * max(gap, card * BoardLayout._cardsApart) +
                cellBeside(card) *
                    (abreast + (abreast - 1) * BoardLayout._pilesApart) <=
            room.width;
    var card = 8.0;
    var tooWide = max(9.0, room.width / across + 1).ceilToDouble();
    while (tooWide - card > 1) {
      final tried = ((card + tooWide) / 2).floorToDouble();
      if (fits(tried)) {
        card = tried;
      } else {
        tooWide = tried;
      }
    }
    return (card: card, cell: cellBeside(card));
  }
}

/// The two ways to put a hand together, for lower panels and for higher
/// ones.
enum HandShape {
  /// Side by side: the avatar with the name over it, and the columns with a
  /// line over them for the rest.
  low,

  /// The avatar with the name over it, the rest to the right of it, and the
  /// columns under both.
  tall,
}

/// Where things are inside the panel of one hand.
///
/// A hand has the avatar of the player, large, with their name over it and
/// their reserved cards held in front of it, and their points on a tile in
/// the top right corner. Then there is a column for each resource, with the
/// cards owned above and the tokens held below. The wild tokens are near the
/// points. Everything is a multiple of one unit, the width of a column. The
/// columns stand close together, so that the panel is no wider than its
/// symbols need.
class PanelLayout {
  PanelLayout._(this.size, this.unit, this.shape) {
    final w = size.width;
    final h = size.height;
    final u = unit;
    final pad = u * _pad;
    final symbols = u * _symbols;
    // Where the panel is wider than it needs to be, all is in the middle.
    final left = pad + ((w - u * _across(shape)) / 2).floorToDouble();
    final right = left + u * (_across(shape) - 2 * _pad);

    final double columns;
    final double chipTop;
    if (shape == HandShape.low) {
      final beside = u * _avatar;
      final disc = min(beside, h - 2 * pad - u * _name).floorToDouble();
      final top = ((h - u * _name - disc) / 2).floorToDouble();
      name = Rect.fromLTWH(left, top, beside, u * _name);
      avatar = Rect.fromLTWH(
        left + (beside - disc) / 2,
        name.bottom,
        disc,
        disc,
      );

      // The line over the columns has what height they leave, up to what it
      // needs, and then a little more goes between the two.
      columns = left + beside + u * _afterAvatar;
      final free = h - 2 * pad - symbols - u * _underLine;
      final line = min(free, u * _broadLine);
      final apart = min((free - line) / 3, u * _spread);
      final from = ((h - line - apart - u * _underLine - symbols) / 2)
          .floorToDouble();
      chipTop = from + line + apart + u * _underLine;
      points = Rect.fromLTRB(right - u * _tile, from, right, from + line);
      tokens = _tokens(
        columns,
        chipTop,
        wild: Offset(columns + u / 2, points.center.dy),
      );
    } else {
      // The avatar is as large as the height and the tile beside it let it
      // be. What height is still left goes above and under the columns.
      columns = left;
      final free = h - 2 * pad - u * (_name + _underLine) - symbols;
      final disc = [
        free,
        u * _avatar,
        right - left - u * (_afterAvatar + _leastTile),
      ].reduce(min).floorToDouble();
      final apart = min((free - disc) / 3, u * _spread);
      final top = ((h - u * (_name + _underLine) - disc - apart - symbols) / 2)
          .floorToDouble();
      name = Rect.fromLTWH(left, top, disc, u * _name);
      avatar = Rect.fromLTWH(left, name.bottom, disc, disc);
      chipTop = avatar.bottom + apart + u * _underLine;

      final side = avatar.right + u * _afterAvatar;
      points = Rect.fromLTRB(
        max(side, right - u * _tile),
        top + u * 0.06,
        right,
        top + u * (0.06 + _broadLine),
      );
      tokens = _tokens(
        columns,
        chipTop,
        wild: Offset(points.center.dx, (points.bottom + avatar.bottom) / 2),
      );
    }
    bonuses = [
      for (var i = 0; i < Resource.values.length; i++)
        Rect.fromLTWH(
          columns + u * (i + (1 - _chipWidth) / 2),
          chipTop,
          u * _chipWidth,
          u * _chip,
        ),
    ];

    finished = Rect.fromLTRB(
      avatar.left,
      avatar.bottom - avatar.height * _signShare,
      avatar.right,
      avatar.bottom,
    );
    place = Rect.fromLTRB(
      avatar.left + avatar.width * 0.12,
      avatar.bottom - avatar.height * _placeShare,
      avatar.right - avatar.width * 0.12,
      avatar.bottom,
    );
    first = Rect.fromLTWH(avatar.left, avatar.top, u * 0.92, u * 0.56);
  }

  /// The tokens in the columns, and those that are [wild] about that point.
  List<Rect> _tokens(
    double columns,
    double chipTop, {
    required Offset wild,
  }) => [
    for (var i = 0; i < Resource.values.length; i++)
      Rect.fromLTWH(
        columns + unit * (i + (1 - _dot) / 2),
        chipTop + unit * (_chip + _betweenRows),
        unit * _dot,
        unit * _dot,
      ),
    Rect.fromCenter(center: wild, width: unit * _wild, height: unit * _wild),
  ];

  /// The panels there could be of this [height], each as wide as what is in
  /// it: of both shapes, for units from the [largest] down to the [least].
  ///
  /// Where there is so little room that neither shape has a unit as large as
  /// that, there is one panel: of the shape that comes nearest.
  static List<PanelLayout> choices(
    double height, {
    required double largest,
    required double least,
    required double widest,
  }) {
    double most(HandShape shape) => max(
      1.0,
      [largest, height / _least(shape), widest / _across(shape)].reduce(min),
    );
    PanelLayout panel(HandShape shape, double unit) => PanelLayout._(
      Size((unit * _across(shape)).ceilToDouble(), height),
      unit,
      shape,
    );
    final nearest = HandShape.values.reduce(
      (a, b) => most(b) > most(a) ? b : a,
    );
    return [
      if (most(nearest) < least) panel(nearest, most(nearest)),
      for (final shape in HandShape.values)
        for (var unit = most(shape); unit >= least; unit -= 0.5)
          panel(shape, unit),
    ];
  }

  /// The panel of this [width] for hands in a row: of the lower shape if the
  /// symbols can be read comfortably in that, as low as it can be, and no
  /// higher than [highest].
  static PanelLayout inRow(
    double width, {
    required double largest,
    required double highest,
  }) {
    double widest(HandShape shape) => min(width / _across(shape), largest);
    final shape = widest(HandShape.low) >= _fairUnit
        ? HandShape.low
        : HandShape.tall;
    final needed = _least(shape) + _avatar - _leastAvatar;
    final unit = max(1.0, min(widest(shape), highest / needed));
    return PanelLayout._(
      Size(width, (unit * needed).ceilToDouble()),
      unit,
      shape,
    );
  }

  /// How high a panel is at the least, in units, and how wide it is.
  static double _least(HandShape shape) =>
      2 * _pad +
      switch (shape) {
        HandShape.low => max(
          _name + _leastAvatar,
          _leastLine + _underLine + _symbols,
        ),
        HandShape.tall => _name + _leastAvatar + _underLine + _symbols,
      };

  static double _across(HandShape shape) =>
      2 * _pad +
      Resource.values.length +
      (shape == HandShape.low ? _avatar + _afterAvatar : 0);

  // Sizes in units.
  static const double _pad = 0.2;
  static const double _name = 0.8;

  /// How wide the avatar is, and the least that will do.
  static const double _avatar = 2.9;
  static const double _leastAvatar = 2.4;
  static const double _afterAvatar = 0.22;

  static const double _chip = 1.12;
  static const double _chipWidth = 0.9;
  static const double _betweenRows = 0.12;
  static const double _dot = 0.92;

  /// The symbols of a column: the cards owned over the tokens held.
  static const double _symbols = _chip + _betweenRows + _dot;

  /// The points are on a tile as wide as this, and as high as the line over
  /// the columns: this much, or down to the least that will do. Beside an
  /// avatar that is over the columns it may be a little narrower.
  static const double _tile = 2.1;
  static const double _leastTile = 1.75;
  static const double _broadLine = 1.72;
  static const double _leastLine = 1.3;
  static const double _underLine = 0.12;

  /// The wild tokens are a little larger than the others.
  static const double _wild = 1;

  /// The most that is left free between the parts of a panel where there is
  /// height to spare.
  static const double _spread = 0.35;

  /// A reserved card in the fan is as high as this. Each is this much
  /// further along than the one before it, as a share of its width, and
  /// turned this much further, in radians; and those at the ends are a little
  /// lower than the middle.
  static const double _fanned = 1.12;
  static const double _fanStep = 0.8;
  static const double _fanTurn = 0.24;
  static const double _fanDrop = 0.03;

  /// How far a reserved card that can be afforded sticks up out of the fan,
  /// as a share of its height.
  static const double reservedRise = 0.13;

  /// How much of the height of the avatar the sign over its foot takes up:
  /// that the player has finished, or the place they are in.
  static const double _signShare = 0.28;
  static const double _placeShare = 0.34;

  /// The height of the tallest panel that is of any use.
  static const double tallest =
      2 * _pad + _name + _avatar + _underLine + _symbols + 3 * _spread;

  /// Below this, the symbols are too small to read comfortably.
  static const double _fairUnit = 21;

  /// The width of the smallest avatar whose face can be made out over the
  /// cards held in front of it.
  static const double _leastFace = 52;

  final Size size;

  /// The width of a column.
  final double unit;

  final HandShape shape;

  bool get showsFace => avatar.width >= _leastFace;

  /// How good a panel is to look at: the larger its symbols and its avatar
  /// the better.
  double get merit => unit + 0.3 * avatar.width;

  /// The avatar of whose hand it is, and over it, as wide, their name.
  late final Rect avatar;
  late final Rect name;

  /// Over the foot of the avatar, and as wide: where it says that the player
  /// has had their last turn.
  late final Rect finished;

  /// There too, and larger, for it has less to say: which place the player is
  /// in when the game is over.
  late final Rect place;

  /// At the top left of the avatar: where it says that the player went first.
  late final Rect first;

  /// The tile with the points, in the top right corner.
  late final Rect points;

  /// The cards owned that give each resource.
  late final List<Rect> bonuses;

  /// The tokens held of each kind, the wild ones last. Those are not in a
  /// column of their own but near the points.
  late final List<Rect> tokens;

  /// Where number [index] of [count] reserved cards is, and how far it is
  /// turned. They are held in front of the avatar, in a small fan if there is
  /// more than one.
  ({Rect spot, double tilt}) reserved(int index, int count) {
    final height = unit * _fanned;
    final width = height * cardShape;
    final from = index - (count - 1) / 2;
    return (
      spot: Rect.fromCenter(
        center: Offset(
          avatar.center.dx + from * _fanStep * width,
          avatar.bottom - height * (0.5 - from * from * _fanDrop),
        ),
        width: width,
        height: height,
      ),
      tilt: from * _fanTurn,
    );
  }
}
