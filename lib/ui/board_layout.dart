import 'dart:math';
import 'dart:ui';

import '../game/game.dart';
import 'arrangement.dart';
import 'camera.dart';
import 'clusters.dart';
import 'shapes.dart';

/// The shape of a card: its width over its height.
const double cardShape = 0.72;

/// The shape of the panel in which a player chooses the tokens to hand back:
/// its width over its height.
const double handBackShape = 1.6;

/// Where the light comes from: how far to the right and towards the viewer the shadow of
/// a thing lies, for each unit of its height. It comes from the far right, so that no
/// draw pile throws its shadow on the cards beside it. The pictures of the looks are lit
/// from there too (`SUN` in tool/art/vessels.py).
const Offset lightSlant = Offset(-0.3, 0.42);

/// Where a piece is, and how it is turned. Places are measured on the table,
/// as on a plan; the [Camera] says where on the screen that is.
class Pose {
  const Pose(
    this.centre, {
    this.scale = 1,
    this.turned = 0,
    this.over = 1,
    this.tilt = 0,
    this.lift = 0,
    this.sunk = 0,
    this.ground = 0,
    this.facing = 0,
    this.opacity = 1,
  });

  /// The point of the table its middle is over.
  final Offset centre;

  /// Its size, as a multiple of the size it has lying on the table.
  final double scale;

  /// For a card: 0 is face up, 1 is face down, and in between it is turning
  /// over. In a draw pile it is half way, and stands on its edge.
  final double turned;

  /// Which way it goes over in turning from face up to face down: 1 is to the
  /// right and -1 to the left. The edge on the other side comes up first.
  /// Turning face up again, it goes back the same way.
  final double over;

  /// How far it is turned on the table, in radians.
  final double tilt;

  /// How high its underside is above the table.
  final double lift;

  /// For a card on its edge: how much of it is out of sight at the foot, in what it
  /// stands in.
  final double sunk;

  /// How high above the table the thing is that it would lie on if it came
  /// straight down: the top of the pile underneath. Its shadow falls there.
  final double ground;

  /// How far it is turned up from the table to face the viewer. At 0 it
  /// lies on the table and is seen in perspective like everything there. At
  /// 1 it is held up and seen face on, as whatever is off the table is: the
  /// staging area and the hands.
  final double facing;

  final double opacity;

  /// Whether it is in between face up and face down.
  bool get isOnEdge => turned > 0 && turned < 1;

  /// The pose [progress] of the way from [a] to [b]. A travelling piece
  /// rises and comes down again, at most [hop] high, or as high as it takes to
  /// be [clear] of what there is on the way. A card that has to turn
  /// over does so in the air. It sets off slowly and slows down to land,
  /// unless it is [steady]: then it keeps up with whatever moves it.
  ///
  /// Out of a draw pile it goes straight up before anything else, and into one straight
  /// down after everything else.
  static Pose between(
    Pose a,
    Pose b,
    double progress, {
    required double hop,
    double clear = 0,
    bool steady = false,
  }) {
    final from = a.sunk > 0 ? _drawn : 0.0;
    final to = b.sunk > 0 ? 1 - _drawn : 1.0;
    if (progress < from) return a._pulled(progress / _drawn);
    if (progress > to) return b._pulled((1 - progress) / _drawn);
    return _flown(
      a.sunk > 0 ? a._pulled(1) : a,
      b.sunk > 0 ? b._pulled(1) : b,
      (progress - from) / (to - from),
      hop: hop,
      clear: clear,
      steady: steady,
    );
  }

  /// How much of the way out of a draw pile, or into one, is straight up or down.
  static const double _drawn = 0.2;

  /// The same card, drawn so far out of its pile.
  Pose _pulled(double out) => Pose(
    centre,
    scale: scale,
    turned: turned,
    over: over,
    tilt: tilt,
    lift: lift + sunk * out,
    sunk: sunk * (1 - out),
    ground: ground,
    facing: facing,
    opacity: opacity,
  );

  static Pose _flown(
    Pose a,
    Pose b,
    double progress, {
    required double hop,
    required double clear,
    required bool steady,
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
          max(min(hop, distance * 0.35), clear) * sin(pi * progress),
      ground: lerpDouble(a.ground, b.ground, progress)!,
      facing: lerpDouble(a.facing, b.facing, eased)!,
      opacity: lerpDouble(a.opacity, b.opacity, fade)!,
    );
  }

  /// A card turns over sideways, and the way it is going, as a wheel rolls: the
  /// edge that is furthest from where it is going comes up first. If that is up
  /// or down rather than across, it turns as if it went to the right to be face
  /// up, and to the left to be face down, as it does out of a draw pile and back.
  ///
  /// One that is turning over already when it is sent somewhere else goes on as it
  /// was, and one that is to stand on its edge gets there the right way round.
  static double _over(Pose a, Pose b) {
    if (a.isOnEdge) return a.over;
    if (b.isOnEdge) return b.over;
    final Offset(:dx, :dy) = b.centre - a.centre;
    if (dx.abs() < dy.abs()) return -1;
    final going = dx < 0 ? -1.0 : 1.0;
    return b.turned < a.turned ? -going : going;
  }

  /// Slow away, quick across, slow to land.
  static double _ease(double t) =>
      t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2;
}

/// The ways to share the screen out between the hands, what is staged, and the table,
/// which gets all the rest. The buttons that make a move have a row to themselves along the
/// bottom. Only four hands down the left side, and a strip, go on down beside that.
enum Sharing {
  /// The hands are at the top of the left side, and what is staged is under
  /// them. On a phone there is only room for that with two hands.
  underHands,

  /// The hands are down the left side: three of them close together at the top,
  /// and four over all of the height. What is staged has a strip of its own
  /// between them and the table.
  strip,

  /// The hands are in a row along the bottom. What is staged is in a band over
  /// them, right over the hand of whoever is to move.
  band,
}

/// Where the pieces of one player's move in the making lie: between the hands
/// and the table, or under the hands. It is on the screen, not on the table.
///
/// Each spot is always in the same place, whatever else is staged, so that
/// nothing staged ever moves to make room for something else.
class StageSpots {
  const StageSpots({
    required this.count,
    required this.card,
    required this.wild,
    required this.tokens,
  });

  /// How many tokens the player has, of the ten they may: at the left end of
  /// the row of the buttons, and as high as those. Only with four hands down
  /// the left side it is in the strip beside them, by that of the player.
  final Rect count;

  /// Where a staged card lies, and next to it the wild token that comes with
  /// reserving it.
  final Rect card;
  final Rect wild;

  /// Where staged tokens lie: a spot for each of the most that are ever
  /// taken, in the order they are filled.
  final List<Rect> tokens;
}

/// Where the buttons for a move are. Each has one place and one size, whoever is to
/// move and whatever they have staged. The one that makes the move is in the middle of
/// the screen, and the other two are at the right.
class MoveButtons {
  const MoveButtons({
    required this.first,
    required this.second,
    required this.cancel,
  });

  /// The thing to do with what is staged, and what can be done instead.
  final Rect first;
  final Rect second;

  /// The cross.
  final Rect cancel;
}

/// Where everything on the game screen goes, for a given screen size.
///
/// The hands are slim panels, flat on the screen and kept apart from the
/// table, and all alike. They are down the left side or, on an upright screen,
/// in a row along the bottom. What the player to move has staged is next to
/// them ([Sharing]), and never over the table. The buttons to make the move with
/// are in a row at the very bottom. The rest of the screen is the [view] of the
/// table, which the [camera] shows in perspective.
///
/// The table itself is laid out flat, as on a plan, from its far left corner.
/// The market is a draw pile and four cards for each tier. A pile stands on its
/// long edge at the left end of its row, with the backs of the cards towards
/// the market, and so it takes little of the width. The supply is to the right
/// of the market, with the patrons beyond it, in rows under the buttons in the
/// corner or the first of them beside those. Or, where that leaves the cards
/// larger, the supply is under the market and the patrons are in a row beyond
/// it. Nothing ever scrolls: the cards are made as large as the view allows, and
/// the patrons as large as that leaves room for.
///
/// How the tokens stand is a matter of the look: chips lie in piles, and vessels
/// stand in neat stacks ([Clusters]). Of all the ways that there are to have them
/// the best is taken.
class BoardLayout {
  /// The [size] is that of the part of the screen that can be used. Some of it may be kept
  /// clear on one side, as beside a camera, and then the [middle] of all of it is not that
  /// of this part. It is counted from the left of the part.
  BoardLayout(
    this.size, {
    required int playerCount,
    required int patronCount,
    this.cornerCount = 2,
    double? middle,
    List<Clusters>? clusters,
  }) {
    middle ??= size.width / 2;
    final short = size.shortestSide;
    _across = size.bottomRight(Offset.zero).distance;
    gap = max(4.0, (short * 0.012).roundToDouble());
    final pad = max(4.0, (short * 0.015).roundToDouble());
    final inner = (Offset.zero & size).deflate(pad);

    // On a larger screen everything is larger, but not by as much as that is: what
    // is there to be read or hit is not looked at from much further off.
    final growth = pow(short / _phone, _growth).toDouble();
    final press = (short * 0.11).clamp(40.0, 60.0).roundToDouble();
    final search = _Search(
      inner: inner,
      players: playerCount,
      patrons: patronCount,
      ways:
          clusters ??
          Clusters.piles(
            Setup(
              players: playerCount,
              tokensPerResource: 7,
              wildTokens: 5,
              patrons: patronCount,
            ),
          ),
      gap: gap,
      press: press,
      unit: _unit * growth,
      corner: (_corner * growth).roundToDouble(),
      cornerCount: cornerCount,
      leastTile: _leastTile * min(1, growth),
      low: size.height < _phoneOnSide,
      middle: middle,
    );
    final fit = search.best;

    sharing = fit.sharing;
    hand = fit.hand;
    view = fit.view;
    panels = _layPanels(search.handsIn(fit.sharing), playerCount);
    _layTable(fit, cornerWide: search.corner * _cornerShape);
    _cornerReach = view.top + search.corner;

    Seen seen(int kind) => this.clusters.kinds[kind].seenFrom(leanOf(kind));
    final all = [for (final resource in Resource.values) seen(resource.index)];
    final stage = _Stage(
      sharing,
      fit.stage,
      players: playerCount,
      across: hand.size.width,
      press: press,
      gap: gap,
      card: card,
      token: token,
      // All of them have as much room as whichever is seen to be the highest.
      coloured: (
        beyond: all.map((seen) => seen.beyond).reduce(max),
        before: all.map((seen) => seen.before).reduce(max),
      ),
      wild: seen(wildKind),
      level: camera.project(cards.first.first.center).dy,
      screen: inner,
      middle: middle,
    );
    buttons = stage.buttonsUnder(corner.last);
    stages = [for (final panel in panels) stage.spotsBy(panel)];

    // No larger than it takes to hit each kind of token.
    final across = [
      (short * 0.88).clamp(300.0, 440.0),
      view.width * 0.98,
      view.height * 0.98 * handBackShape,
    ].reduce(min).floorToDouble();
    handBack = Rect.fromCenter(
      center: view.center,
      width: across,
      height: across / handBackShape,
    );
  }

  // How large things are on a phone that is so high on its side, in points, and how
  // much they grow with the screen.

  static const double _phone = 360;
  static const double _growth = 0.68;

  /// The unit of a hand ([PanelLayout.unit]), a button in the corner, and the least
  /// that a patron tile may be.
  static const double _unit = 17.4;
  static const double _corner = 38;
  static const double _leastTile = 36;

  // How loosely things lie on the table: the least room between them, all as
  // shares of a card's width. The larger these are, the smaller everything
  // on the table is.

  /// Between everything and the edge of the table, but for the draw piles. They are
  /// seen to lean out over what there is to the left of them ([_Plan.left]).
  static const double _around = 0.1;
  static const double _leftOfDecks = 0.2;

  /// How much of the width a draw pile has. The pile itself is as thick as there are
  /// cards in it.
  static const double _deckRoom = 0.24;

  /// Between the cards of a row, and between the rows.
  static const double _cardsApart = 0.12;
  static const double _rowsApart = 0.16;

  /// What there is at the least beyond the market and before it, both together, and
  /// how much of it is before it. The rest is what the pile of the far row is seen to
  /// stand out over, as far as there is room for that: the very top of it may be cut off.
  static const double _ends = 0.2;
  static const double _before = 0.08;

  /// Between the market and what is to the right of it. Vessels can stand closer to it, as
  /// they lean away from it, and so can a patron beside the buttons in the corner. Stacks
  /// with numbers on both sides can stand closer still, as those may lie over them.
  static const double _groupsApart = 0.24;
  static const double _vesselsApart = 0.16;
  static const double _stacksApart = 0.07;

  /// Between two patrons, between them and the buttons over them, and between them
  /// and the supply that is before them.
  static const double _tilesApart = 0.1;
  static const double _underCorner = 0.05;
  static const double _underTiles = 0.12;

  /// Between a patron that is beside those buttons and the far edge of the table. Most
  /// tables have a border there, that is as wide as [_around].
  static const double _tileFromEdge = 0.15;

  /// Between patrons that are beyond the market and that, and between the market and
  /// what is seen of a supply under it.
  static const double _tilesBeyond = 0.2;
  static const double _clustersUnder = 0.22;

  /// Between a patron and the top of the far draw pile, if that is seen right before it.
  static const double _overDeck = 0.05;

  /// Between the supply and the near edge of the table.
  static const double _clusterEdge = 0.14;

  /// Vessels are to be as wide as that, as a share of a card's width, even if they are
  /// so high that some of what is behind them is hidden then. That goes for others of
  /// them, and for the patrons, but of one of those for no more than its edge.
  static const double _fullVessel = 0.4;
  static const double _overTiles = 0.1;

  /// How far round a stack a tap counts as well, in widths of a token.
  static const double _roundStacks = 0.16;

  /// How wide the label is with the number of tokens: on a pile and by a stack, as a share
  /// of a token's width. By a stack it is no less than that share of a card's width, which
  /// is what each number has in what a card costs. And how high up it is there, for as much
  /// as a vessel is: that low it lies over the sides of them and not over what is in them.
  static const double _countOnPile = 0.42;
  static const double _countByStack = 0.6;
  static const double _costOnCard = 0.28;
  static const double _leastCount = 13;
  static const double _countUp = 0.2;

  /// How much of its width the number at the right of a stack would lie over what is seen
  /// of that, if it went by nothing else.
  static const double _countOver = 0.05;

  /// The number of cards in a draw pile is as large as those in what a card costs too. It
  /// is by the near end of the pile: how far the middle of it is to the left of the slot, as
  /// a share of a card's width, and how far up the pile, as a share of how high that is.
  static const double _countLeftOfDeck = 0.14;
  static const double _countUpDeck = 0.65;

  /// How much further apart clusters are that are side by side under the market, where
  /// there is room to spare, as a share of a token's width.
  static const double _columnsLoosened = 1.2;

  /// How much further apart cards and rows are where there is room to spare. And how much of
  /// the width that there is to spare beside the market goes between two of its columns.
  static const double _cardsLoosened = 0.08;
  static const double _rowsLoosened = 0.1;
  static const double _toEachColumn = 1 / 7;

  /// How thick each card makes a pile, as a share of a card's width. That is about what
  /// a real card measures.
  static const double _ply = 0.0045;

  /// How far a pile stands from the side of its room that is towards the market. And how
  /// much nearer the viewer than its row it is, as whatever stands up is seen further off
  /// than it is.
  static const double _beforeDeck = 0.05;
  static const double _deckNearer = 0.035;

  /// How much of a card in a draw pile stands out over the table, as a share of its width.
  /// The rest is in a slot, and that is a little longer than the pile at both ends.
  static const double deckOut = 0.5;
  static const double _slotLonger = 0.022;

  /// How wide a patron tile is to be, and is at the most, as a share of a card's
  /// width. It is square on every screen, wherever it lies.
  static const double _tileShare = 0.8;

  /// Beside the market on a phone on its side it can be as wide as a card instead. Every
  /// screen that is lower than that counts as one.
  static const double _phoneOnSide = 480;

  /// How wide the buttons in the corner are where there is room for that, as a share of how
  /// high they are beside hands at the left. And how wide they are at the least if a patron
  /// is beside them, or a whole row of those: three buttons, and two. There are only two on
  /// the phones whose pages are the lowest for their width, so there they make more room.
  static const double _cornerShape = 1.25;
  static const double _cornerLeast = 0.9;
  static const double _threeByRow = 1;
  static const double _twoByRow = 0.8;

  /// How far what is staged is from what is behind it, as a share of a
  /// card's height: enough for it to throw a little shadow there. And how
  /// far reserved cards are above the table while they are looked at.
  static const double _stageClear = 0.05;
  static const double _showClear = 0.12;

  /// And how far the cards of a deck are above it that are laid out over the
  /// market.
  static const double _laidLift = 0.03;

  // ---- On the screen

  /// The part of it that all of this is in.
  final Size size;

  /// The space left between neighbouring things there.
  late final double gap;

  /// How the screen is shared out.
  late final Sharing sharing;

  /// Whether the hands are in a row along the bottom, rather than down the
  /// left side.
  bool get handsBelow => sharing == Sharing.band;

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

  /// Where each player's move in the making lies.
  late final List<StageSpots> stages;

  /// The buttons to make it with.
  late final MoveButtons buttons;

  /// Where a tap is meant for one of those [button]s. They are not as high as a finger is
  /// wide, so what is right beside one counts as well: over it no further than there is
  /// nothing on the table, under it as far as the screen goes, and a little to the sides.
  Rect reachOf(Rect button) => Rect.fromLTRB(
    button.left - gap / 2,
    button.top - gap,
    button == buttons.cancel ? size.width : button.right + gap / 2,
    size.height,
  );

  /// As far down as the buttons in the [corner] go where there is room for that.
  late final double _cornerReach;

  /// The same for one of the buttons in the [corner]: as far as the edge of the screen, and
  /// half way to the next. Where they had to be lower, a tap a little under one counts as
  /// well. That may be on the edge of a patron, as those are not for tapping, but not on a
  /// card.
  Rect reachOfCorner(int index) {
    final button = corner[index];
    final cardsFrom = camera
        .project(cards.last.first.topLeft, cardThickness)
        .dy;
    double after(int i) => (corner[i].right + corner[i + 1].left) / 2;
    return Rect.fromLTRB(
      index == 0 ? button.left : after(index - 1),
      0,
      index == cornerCount - 1 ? size.width : after(index),
      max(button.bottom, min(_cornerReach, cardsFrom)),
    );
  }

  /// The panel in which a player chooses the tokens to hand back: over the
  /// middle of the table.
  late final Rect handBack;

  // ---- On the table, measured flat from its far left corner

  /// The table, all of it, as much as is seen in the view. What is seen beyond its
  /// edges is behind it.
  late final Rect table;

  /// The size of a card, and how thick a card lying by itself is drawn.
  /// That is thicker than life, or its edge would not show at all.
  late final Size card;
  late final double cardThickness;

  /// The room that each draw pile has to stand in, tier 1 first.
  late final List<Rect> decks;

  /// The market slots of each tier, tier 1 first.
  late final List<List<Rect>> cards;

  /// The patron tiles, which are square, and how thick they are. They lie beyond the
  /// supply, in rows of two or three, or all in one row beyond the market.
  late final List<Rect> patrons;
  late final double patronThickness;

  /// What the tokens of each kind stand on: the five resources in order, then the
  /// wild ones.
  late final List<Rect> piles;

  /// How the tokens stand, and where the far left corner of each rank of them is.
  late final Clusters clusters;
  late final List<Offset> _ranks;

  /// How far off on the table what is seen of each rank begins, and after those where
  /// the last ends, with half the space to the next.
  late final List<double> _borders;

  /// How wide a token is, and how thick if it is a chip.
  late final double token;
  double get tokenThickness => token * Clusters.chip;

  Size get tokenSize => Size.square(token);

  /// How wide a patron tile is, and how deep.
  late final double patron;

  Size get patronSize => Size.square(patron);

  /// How high the draw piles are over the table.
  double get deckHigh => card.width * deckOut;

  /// How thick a draw pile of this many cards is.
  double deckThickness(int cards) =>
      cards <= 0 ? 0 : max(cardThickness, cards * card.width * _ply);

  /// The panels: side by side in the middle of the width; or one under another, close
  /// together if something is under them, and else with the same space between any two
  /// down the whole height.
  List<Rect> _layPanels(Rect inner, int count) {
    final Size(:width, :height) = hand.size;
    if (sharing == Sharing.band) {
      final left = inner.center.dx - (count * (width + gap) - gap) / 2;
      return [
        for (var i = 0; i < count; i++)
          Offset(left + i * (width + gap), inner.bottom - height) & hand.size,
      ];
    }
    final apart = _Stage.countsInRow(sharing, count)
        ? gap
        : ((inner.height - count * height) / (count - 1)).floorToDouble();
    return [
      for (var i = 0; i < count; i++)
        Offset(inner.left, inner.top + i * (height + apart)) & hand.size,
    ];
  }

  void _layTable(_Fit fit, {required double cornerWide}) {
    final room = Camera.roomIn(view.size);
    table = Offset.zero & room;
    camera = Camera.over(table, view);
    final wide = fit.card;
    card = Size(wide, (wide / cardShape).floorToDouble());
    cardThickness = max(1.6, card.height * 0.02);
    token = fit.token;
    if (fit.way.place == ClusterPlace.beside) {
      _layBeside(fit, room);
    } else {
      _layUnder(fit, room);
    }
    patron = patrons.first.width;
    patronThickness = max(2.0, patron * 0.08);

    // However many buttons there are, they are clear of what is on the table.
    final high = fit.cornerHigh;
    final end = camera.unproject(Offset(view.right, view.top + high)).dy;
    final taken = [
      for (final thing in [...cards.last, ...patrons])
        if (thing.top < end)
          camera.project(Offset(thing.right, min(end, thing.bottom))).dx + gap,
    ].fold(view.left, max);
    final apart = gap * (cornerCount - 1);
    final most = (view.right - taken - apart) / cornerCount;
    final across = min(cornerWide, most);
    corner = [
      for (var i = cornerCount - 1; i >= 0; i--)
        Rect.fromLTWH(
          view.right - (i + 1) * across - i * gap,
          view.top,
          across,
          high,
        ),
    ];
  }

  /// The market, with its draw piles to the left of it.
  void _layMarket(
    double left,
    double top, {
    required double colGap,
    required double rowGap,
  }) {
    final Size(:width, :height) = card;
    final room = (width * _deckRoom).roundToDouble();
    double rowY(int tier) => top + (tierCount - tier) * (height + rowGap);
    decks = [
      for (var tier = 1; tier <= tierCount; tier++)
        Rect.fromLTWH(left, rowY(tier) + width * _deckNearer, room, height),
    ];
    cards = [
      for (var tier = 1; tier <= tierCount; tier++)
        [
          for (var slot = 0; slot < marketSize; slot++)
            Offset(left + room + colGap + slot * (width + colGap), rowY(tier)) &
                card,
        ],
    ];
  }

  /// The supply to the right of the market, and the patrons beyond it.
  void _layBeside(_Fit fit, Size room) {
    final Size(:width, :height) = card;
    clusters = fit.way;

    // The rows are further apart where there is depth to spare. Most of what is left
    // is beyond them, as far as the piles need it, and the rest on both sides.
    final spareH =
        room.height - 3 * height - 2 * width * (_rowsApart + _around);
    final looser = min(spareH / 2.6, width * _rowsLoosened);
    final further = min((spareH - 2.6 * looser) / 5, width * 0.2);
    final rowGap = (width * _rowsApart + looser + further).floorToDouble();
    final ends = room.height - 3 * height - 2 * rowGap;
    final close = min(ends, width * 0.6);
    final top = (close - width * _before + (ends - close) / 2).floorToDouble();

    // Of the width, what the supply and the patrons do not need goes to the left of the
    // draw piles first, as far as the numbers there need it, and then between the columns.
    final (wide: tile, :abreast, :beside) = fit.tiles;
    final leastGap = max(gap, width * _cardsApart);
    final near = top + 3 * height + 2 * rowGap + width * _deckNearer;
    final aside = min(fit.spareWidth, _tooFarLeft(Offset(fit.left, near)));
    final colGap =
        (leastGap +
                min(
                  (fit.spareWidth - aside) * _toEachColumn,
                  width * _cardsLoosened,
                ))
            .floorToDouble();
    _layMarket(fit.left + aside, top, colGap: colGap, rowGap: rowGap);

    // The supply and the patrons are in the middle of what is left. The number of
    // tokens is at the left of a cluster. One that leans outward may have to be further
    // to the left for all of it to be seen.
    final market = cards.first.last.right;
    final middle = (market + room.width) / 2;
    final centred = middle - clusters.wide * token / 2;
    final least = market + width * _vesselsApart;
    final nearest = clusters.countedRight(1)
        ? market + width * _stacksApart
        : least;
    final taken = aside + marketSize * (colGap - leastGap);
    final most = least + fit.spare - taken;
    final ranks = _spread(
      fit.supplyFrom,
      room.height - width * _clusterEdge,
      over: overTiles(width, tile),
    );
    double from(double left) => max(nearest, min(most, left));
    var left = clusters.piled ? centred : from(centred + token * 0.1);
    // With numbers on both sides, there is as much room beyond those at the right, up to
    // the edge of the screen, as there is before those at the left.
    for (var i = 0; i < 3 && clusters.countedRight(1); i++) {
      final counts = _countsBy(left, ranks.places);
      final beyond = counts.roomUpTo(size.width);
      final further = (beyond - _roomBefore(counts.atLeft)) / 2;
      left = from(left + further / camera.scaleAt(Offset(left, 0)));
    }
    _layClusters(left, ranks);

    // A patron beside the buttons in the corner is in line with the first of the rows
    // under it, and all of them are as far to the left as it takes for that.
    final between = max(gap, width * _tilesApart);
    double line(int count) => count * tile + (count - 1) * between;
    final first = min(
      middle - line(abreast) / 2,
      least + fit.spareTiles - taken,
    );
    patrons = [
      for (final (row, (:from, :count)) in fit.tileRows.indexed)
        for (var i = 0; i < count; i++)
          Rect.fromLTWH(
            first +
                (beside && row == 0 ? 0 : (line(abreast) - line(count)) / 2) +
                i * (tile + between),
            from,
            tile,
            tile,
          ),
    ];
  }

  /// The supply under the market, and the patrons in a row beyond that.
  void _layUnder(_Fit fit, Size room) {
    final Size(:width, :height) = card;
    final leastGap = max(gap, width * _cardsApart);
    final deck = (width * _deckRoom).roundToDouble();
    final spareW =
        room.width -
        fit.left -
        width * (marketSize + _around) -
        deck -
        marketSize * leastGap;
    final colGap = (leastGap + min(spareW / 6, width * _cardsLoosened))
        .floorToDouble();
    final market = deck + marketSize * (width + colGap);
    final left =
        fit.left + (room.width - fit.left - width * _around - market) / 2;

    // The clusters share out the width of the market among them.
    final wider = market / token - fit.way.wide;
    clusters = fit.way.looser(
      clampDouble(wider / fit.way.abreast, 0, _columnsLoosened),
    );

    // The depth that there is to spare goes between the rows, and between the market
    // and what is beyond it and before it.
    final tile = fit.tiles.wide;
    final row = fit.tileRows.single;
    final from = row.from + tile + width * _tilesBeyond + fit.forDeck;
    final least = 3 * height + 2 * width * _rowsApart;
    final end = clusters.endFrom(
      from + least + width * _clustersUnder,
      camera,
      token,
      closer: closest(fit.way, width, token),
    );
    final spareH = max(0.0, room.height - width * _clusterEdge - end);
    final looser = min(spareH / 7, width * _rowsLoosened);
    final top = (from + 1.5 * looser).floorToDouble();
    final rowGap = (width * _rowsApart + looser).floorToDouble();
    _layMarket(left, top, colGap: colGap, rowGap: rowGap);
    _layClusters(
      (room.width - clusters.wide * token) / 2,
      _spread(
        decks.first.bottom + width * _clustersUnder + 1.5 * looser,
        room.height - width * _clusterEdge,
      ),
    );

    // The patrons begin over the first card or after that, as the far pile is seen to stand
    // out over what is beyond it. Only if there is too little room for them then, beside the
    // buttons in the corner, they begin further to the left.
    final between = max(gap, width * _tilesApart);
    final line = row.count * tile + (row.count - 1) * between;
    final last = min(fit.tilesTo, cards.last.last.right) - line;
    final first = min(cards.last.first.left, last);
    patrons = [
      for (var i = 0; i < row.count; i++)
        Rect.fromLTWH(
          (first + last) / 2 + i * (tile + between),
          row.from,
          tile,
          tile,
        ),
    ];
  }

  /// How much closer to each other the ranks of tokens may be at the most than it takes
  /// to see all of them, if they are so wide ([Clusters.ranksFrom]). In a single column of
  /// them there would be hardly one that is not partly hidden.
  static double closest(Clusters way, double card, double token) =>
      !way.piled && way.abreast > 1 && token <= card * _fullVessel ? 1 : 0;

  /// How far they may be seen over what there is before the patrons, and over those.
  static double overTiles(double card, double tile) =>
      card * _underTiles + tile * _overTiles;

  /// One rank of the clusters of tokens behind another. They stand up and are seen
  /// further off than they are, and it is what is seen of them that begins at [far]. If
  /// there is too little room as far as [near], they may be seen [over] some of what is
  /// before that.
  _Ranks _spread(double far, double near, {double over = 0}) => clusters.spread(
    far,
    near,
    camera,
    token: token,
    closest: closest(clusters, card.width, token),
    over: over,
  );

  /// The clusters of tokens from [left] on, in those ranks.
  void _layClusters(double left, _Ranks ranks) {
    final Clusters(:deep, :abreast, :kinds) = clusters;
    final (:places, :apart) = ranks;
    _ranks = [for (final y in places) Offset(left, y)];
    _borders = [
      places.first - apart / 2,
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

  /// Where each kind of token can be tapped, if there are so [many] of each there. That is
  /// where they are seen, which is some way beyond where they stand if they are high.
  ///
  /// Of a token that is a vessel, [cornersOf] says how far its corners are from the middle
  /// of its foot and how high they are, in widths of a token.
  List<Path> reaches(
    List<int> many,
    List<(Offset, double)> Function(int kind) cornersOf,
  ) => clusters.piled
      ? [for (var kind = 0; kind < tokenKinds; kind++) _reachOfPile(kind)]
      : _reachesOfStacks(many, cornersOf);

  /// From the nearest of their feet to the top of the highest there can be, and half
  /// way to the piles on every side.
  Path _reachOfPile(int kind) {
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

  /// Stacks may hide some of each other. All that is seen of one is its own, and so are a
  /// little round that and where the ones have stood that are gone, but not what is seen
  /// of others there. The number of each lies over all of them, and is its own as well.
  List<Path> _reachesOfStacks(
    List<int> many,
    List<(Offset, double)> Function(int kind) cornersOf,
  ) {
    List<Offset> round(Iterable<Offset> points) =>
        outermost(points, (point) => point);
    Path shape(Iterable<Offset> points) =>
        Path()..addPolygon(round(points), true);

    final seen = <List<Offset>>[];
    final wider = <Path>[];
    for (final Cluster(:kind, :spots) in clusters.kinds) {
      final corners = cornersOf(kind);
      final feet = [
        for (final corner in corners)
          if (corner.$2 == 0) corner,
      ];
      // Those that are at the outside of a token as it is seen there.
      final outside = outermost(
        corners,
        (corner) => corner.$1 + leanOf(kind) * corner.$2,
      );
      Iterable<Offset> of(int level, List<(Offset, double)> corners) {
        final at = pileToken(kind, level).center;
        final lift = pileLift(kind, level);
        return [
          for (final (corner, high) in corners)
            camera.topOf(at + corner * token, lift + high * token),
        ];
      }

      seen.add(
        round([
          for (var level = 0; level < min(many[kind], spots.length); level++)
            ...of(level, outside),
        ]),
      );
      final all = round([
        ...seen.last,
        for (final (level, spot) in spots.indexed)
          if (spot.lift == 0) ...of(level, feet),
      ]);
      wider.add(
        shape([
          for (final point in all)
            for (var way = 0; way < 8; way++)
              point + Offset.fromDirection(way * pi / 4, token * _roundStacks),
        ]),
      );
    }

    final whole = [for (final points in seen) shape(points)];
    // What is seen of each beside those that are before it.
    final shown = [...whole];
    for (final (i, kind) in _fromBehind.indexed) {
      for (final nearer in _fromBehind.skip(i + 1)) {
        shown[kind] = _without(shown[kind], whole[nearer]);
      }
    }
    final counts = [
      for (final (kind, count) in many.indexed)
        _underRound(countAt(kind, count)),
    ];
    return [
      for (final (kind, path) in wider.indexed)
        Path.combine(
          PathOperation.union,
          [
            for (var other = 0; other < tokenKinds; other++)
              if (other != kind) ...[shown[other], counts[other]],
          ].fold(path, _without),
          counts[kind],
        ),
    ];
  }

  static Path _without(Path path, Path other) =>
      path.getBounds().overlaps(other.getBounds())
      ? Path.combine(PathOperation.difference, path, other)
      : path;

  /// The part of the table that a circle on the screen lies over.
  Path _underRound(Rect circle) => Path()
    ..addPolygon([
      for (var i = 0; i < 16; i++)
        camera.unproject(
          circle.center + Offset.fromDirection(i * pi / 8, circle.width / 2),
        ),
    ], true);

  /// The part of the table that a box on the screen lies over.
  Path _under(Rect box) => Path()
    ..addPolygon([
      for (final corner in [
        box.topLeft,
        box.topRight,
        box.bottomRight,
        box.bottomLeft,
      ])
        camera.unproject(corner),
    ], true);

  /// What a draw pile of so many [cards] stands on. Its front, which is the back of the
  /// first card, is always in the same place, at the side of the market.
  Rect pileOf(int tier, int cards) {
    final deck = decks[tier - 1];
    final front = deck.right - card.width * _beforeDeck;
    return Rect.fromLTRB(
      front - deckThickness(cards),
      deck.top,
      front,
      deck.bottom,
    );
  }

  /// The slot in the table that it stands in.
  Rect deckSlot(int tier) {
    final Rect(:left, :top, :right, :bottom) = decks[tier - 1];
    final longer = card.width * _slotLonger;
    return Rect.fromLTRB(left, top - longer, right, bottom + longer);
  }

  /// Where each draw pile can be tapped, if there are so [many] cards in them. That too is
  /// where it is seen, half way to the market, and to the edge of the table. The number of
  /// one is a part of it, and lies over all of them.
  List<Path> deckReaches(List<int> many) {
    final counts = [
      for (final (i, count) in many.indexed)
        count > 0 ? _under(deckCountAt(i + 1)) : Path(),
    ];
    return [
      for (final (i, deck) in decks.indexed)
        Path.combine(
          PathOperation.union,
          [
            for (final (other, count) in counts.indexed)
              if (other != i) count,
          ].fold(_deckReach(deck, cards[i].first.left), _without),
          counts[i],
        ),
    ];
  }

  Path _deckReach(Rect deck, double market) {
    final right = (deck.right + market) / 2;
    final (far, near) = (
      camera.topOf(deck.topLeft, deckHigh),
      camera.topOf(deck.bottomLeft, deckHigh),
    );
    return Path()..addPolygon([
      Offset(right, deck.bottom),
      Offset(min(deck.left, near.dx), deck.bottom),
      near,
      far,
      camera.topOf(deck.topRight, deckHigh),
      Offset(right, deck.top),
    ], true);
  }

  /// From where a kind of token is seen, on the table and wherever it goes from there:
  /// how far a point of it is seen from what is one unit under it.
  Offset leanOf(int kind) => camera.leanAt(piles[kind].center);

  /// All that is seen of a token of that [kind] that is staged in a [spot].
  Rect stagedIn(Rect spot, int kind) {
    final (:beyond, :before) = clusters.kinds[kind].seenFrom(leanOf(kind));
    return Rect.fromLTRB(
      spot.left,
      spot.top - beyond * token,
      spot.right,
      spot.bottom + before * token,
    );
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
  /// It comes out of the deck, turns over and lies down over the nearest place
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

  /// Where the token at [level] of a supply pile lies, seen from above.
  /// Level 0 is on the table. The highest is the first to be taken, whether they are
  /// chips in a pile or vessels in a cluster.
  Rect pileToken(int kind, int level) => Rect.fromCenter(
    center:
        _ranks[kind ~/ clusters.abreast] +
        Cluster.standing(_spotOf(kind, level), leanOf(kind)) * token,
    width: token,
    height: token,
  );

  Spot _spotOf(int kind, int level) {
    final spots = clusters.kinds[kind].spots;
    return spots[level % spots.length];
  }

  /// How high what it stands or lies on is.
  double pileLift(int kind, int level) => _spotOf(kind, level).lift * token;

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
      case OnDeck(:final tier):
        // It stands on its long edge before all the others, with its back towards the
        // market. That is half way between lying face up to the right of the deck and
        // face down to the left of it.
        final front = pileOf(tier, 1);
        return Pose(
          front.centerRight,
          turned: 0.5,
          over: -1,
          lift: card.width * (deckOut - 0.5) - cardThickness,
          sunk: card.width * (1 - deckOut),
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
      // A vessel stands on whatever is there.
      case AmongStaged(:final player, :final index):
        return held(
          spotsOf(player).tokens[index],
          token,
          clear: clusters.piled ? card.height * _stageClear : 0,
        );
      case WithStaged(:final player):
        return held(
          spotsOf(player).wild,
          token,
          clear: clusters.piled ? card.height * _stageClear : 0,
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
        return poseBetween(type, from, to, progress);
    }
  }

  /// Where a piece is that is so far on its way from one place to another. On the
  /// table and over it that is clear of the draw piles.
  Pose poseBetween(PieceType type, Place from, Place to, double progress) {
    final (a, b) = (poseOf(from, type), poseOf(to, type));
    return Pose.between(
      a,
      b,
      progress,
      hop: hopOf(type),
      clear: _overDecks(type, a, b),
    );
  }

  /// How high a piece has to rise on its way for that, or nothing if it meets none of
  /// them. The one that it comes from or goes to does not count.
  double _overDecks(
    PieceType type,
    Pose a,
    Pose b,
  ) => _rises[(type, a.centre, b.centre)] ??= () {
    final size = switch (type) {
      PieceType.card => card,
      PieceType.token => tokenSize,
      PieceType.patron => patronSize,
    };
    final high = deckHigh + card.width * 0.1;
    var most = 0.0;
    for (final deck in decks) {
      if (deck.contains(a.centre) || deck.contains(b.centre)) continue;
      for (var i = 1; i < _steps; i++) {
        final at = Pose.between(a, b, i / _steps, hop: 0);
        final under = Rect.fromCenter(
          center: at.centre,
          width: size.width * at.scale,
          height: size.height * at.scale,
        );
        if (deck.overlaps(under)) {
          most = max(most, (high - at.lift) / sin(pi * i / _steps));
        }
      }
    }
    // One that meets a deck as soon as it sets off cannot be over it by then.
    return min(most, high * 1.8);
  }();
  final Map<(PieceType, Offset, Offset), double> _rises = {};
  static const int _steps = 60;

  /// How far a piece of this type is seen to go from one place to another, as
  /// a share of the way from one corner of the screen to the opposite one.
  double wayBetween(PieceType type, Place from, Place to) {
    Offset seen(Place place) {
      final pose = poseOf(place, type);
      return camera.project(pose.centre, pose.lift);
    }

    return (seen(to) - seen(from)).distance / _across;
  }

  /// Where the number of tokens of a kind is on the screen, if there are so many of
  /// them: over the far left of the top of their pile, or by their stack, where it stays
  /// however many are left. It keeps clear of the cards, and of the edge of the view.
  Rect countAt(int kind, int count) {
    if (!clusters.piled) return _byStacks[kind];
    final at =
        pileToken(kind, count - 1).center - const Offset(0.33, 0.33) * token;
    final high = count * tokenThickness;
    final wide = token * _countOnPile * camera.scaleAt(at, high);
    return _clear(
      Rect.fromCircle(
        center: camera.project(at, high),
        radius: max(_leastCount, wide) / 2,
      ),
    );
  }

  /// The numbers by the stacks. In a line of them that has too little room, all give way,
  /// so that it stays one. They lie over the stacks then.
  late final List<Rect> _byStacks = () {
    final counts = _countsBy(_ranks.first.dx, [
      for (final rank in _ranks) rank.dy,
    ]);
    if (clusters.place == ClusterPlace.under) {
      return [for (final count in counts.all) _clear(count)];
    }
    final before = max(0.0, gap - _roomBefore(counts.atLeft));
    final after = min(0.0, counts.roomUpTo(view.right));
    return [
      for (final (kind, count) in counts.all.indexed)
        count.translate(clusters.countedRight(kind) ? after : before, 0),
    ];
  }();

  /// Where they would be if there were room everywhere, and the supply began at [left] and
  /// its ranks at those [places].
  _StackCounts _countsBy(double left, List<double> places) => _StackCounts(
    clusters,
    camera,
    card: card.width,
    token: token,
    left: left,
    places: places,
  );

  /// How much of the screen there is between the cards and all of those numbers.
  double _roomBefore(Iterable<Rect> counts) => [
    for (final count in counts)
      count.left -
          camera
              .project(
                Offset(
                  cards.first.last.right,
                  camera.unproject(count.center).dy,
                ),
              )
              .dx,
  ].reduce(min);

  /// A number, moved to the right as far as it takes to be clear of the cards, or of the
  /// edge of the view if those are not beside it.
  Rect _clear(Rect count) => count.translate(
    max(
      0,
      clusters.place == ClusterPlace.beside
          ? gap - _roomBefore([count])
          : view.left - count.left,
    ),
    0,
  );

  /// Where the number of cards in the draw pile of a [tier] is on the screen: to the left of
  /// the pile, by its near end. It stays there however many there are. All three are the
  /// same way from their piles, and no further to the left than there is room for beside
  /// what the nearest is next to. Where there is too little, they lie a little over them.
  /// Each is in the shape of a card, and can lie over a corner of the next pile as well.
  Rect deckCountAt(int tier) =>
      _countBySlot(decks[tier - 1].bottomLeft.translate(_countsAside, 0));

  late final double _countsAside = _tooFarLeft(decks.first.bottomLeft);

  /// The same for a slot with its near left [corner] there, if there is room for that.
  Rect _countBySlot(Offset corner) {
    final at = corner.translate(-card.width * _countLeftOfDeck, 0);
    final wide = max(
      _leastCount,
      card.width * _costOnCard * camera.scaleAt(at),
    );
    final seen = camera.project(at, deckHigh * _countUpDeck);
    return Rect.fromCenter(
      center: Offset(seen.dx, min(seen.dy, view.bottom + (gap - wide) / 2)),
      width: wide,
      height: wide / cardShape,
    );
  }

  /// How much too far to the left the number is then, on the table. It is not to come
  /// closer than half the usual space to the hands, or to what is staged, beside the table.
  double _tooFarLeft(Offset corner) {
    final short = view.left - gap / 2 - _countBySlot(corner).left;
    return max(0, short / camera.scaleAt(corner, deckHigh * _countUpDeck));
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

  /// The kinds of tokens in the supply, those that are behind others first. Whatever stands
  /// up leans outward, so of two that are side by side the outer is behind.
  late final List<int> _fromBehind =
      [for (var kind = 0; kind < tokenKinds; kind++) kind]..sort((a, b) {
        final rank = (a ~/ clusters.abreast).compareTo(b ~/ clusters.abreast);
        if (rank != 0) return rank;
        return _outward(piles[b].center).compareTo(_outward(piles[a].center));
      });

  double _outward(Offset at) => (at.dx - camera.lookAt.dx).abs();

  /// How many of the tokens in the supply are behind each of them, or under it.
  late final Map<(int, int), int> _behind = {
    for (final token in [
      for (final kind in _fromBehind)
        ...[
          for (
            var level = 0;
            level < clusters.kinds[kind].spots.length;
            level++
          )
            (kind, level),
        ]..sort((a, b) {
          double depth((int, int) token) {
            final at = pileToken(token.$1, token.$2).center;
            return at.dy - _outward(at) * 0.2;
          }

          final lift = pileLift(a.$1, a.$2).compareTo(pileLift(b.$1, b.$2));
          return lift != 0 ? lift : depth(a).compareTo(depth(b));
        }),
    ].indexed)
      token.$2: token.$1,
  };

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

/// What is staged, in the [room] that there is for it, and the buttons to make a move of it
/// with. Those have a row of their own at the very bottom of the [screen].
class _Stage {
  _Stage(
    this.sharing,
    this.room, {
    required this.players,
    required this.across,
    required this.press,
    required this.gap,
    required this.card,
    required this.token,
    required this.coloured,
    required this.wild,
    required this.level,
    required this.screen,
    required this.middle,
  });

  final Sharing sharing;
  final Rect room;

  /// How many play, and how wide a hand is.
  final int players;
  final double across;

  /// How high a button is to be where there is room for that, and the space between two
  /// things.
  final double press;
  final double gap;

  final Size card;

  /// How wide a token is, and how much more is seen of one than that, beyond it and
  /// before it, in widths of a token.
  final double token;
  final Seen coloured;
  final Seen wild;

  /// How far down the near row of the market is seen.
  final double level;

  /// All of the screen but for a little space round everything, and how far to the right the
  /// middle of it is, with whatever is kept clear of it.
  final Rect screen;
  final double middle;

  /// How high the buttons are, as a share of how high a button is to be: on an upright screen
  /// as low as can be, as whatever they have is taken from everything else, and on any other
  /// a little higher. And how high the line with the number of tokens is.
  static const double _lowest = 0.65;
  static const double _low = 0.8;
  static const double _line = 0.55;

  /// How wide the button is that makes the move, for how high a button is to be, and at the
  /// most over hands along the bottom, as a share of the screen. How wide the second is, as a
  /// share of that. And how wide the number is in a row with them, for its height.
  static const double _wide = 3.25;
  static const double _ofScreen = 0.28;
  static const double _second = 0.75;
  static const double _lineWide = 3.5;

  /// How high the row is that the buttons have for themselves on that [screen].
  static double rowOf(double press, Rect screen) =>
      _whole(press * (screen.height > screen.width ? _lowest : _low));

  /// Whether the number of tokens is in line with the buttons, at the left end of their row.
  /// Under four hands it would look as if it was that of the last of them.
  static bool countsInRow(Sharing sharing, int players) =>
      sharing != Sharing.strip || players < 4;
  bool get _inRow => countsInRow(sharing, players);

  /// How wide what is under the hands has to be for a card with a token beside it.
  static double widthUnder(double card, double gap) => card * 1.36 + 1.5 * gap;

  static double _whole(double size) => size.roundToDouble();

  double _highOf(Seen seen) => (1 + seen.beyond + seen.before) * token;

  /// The space between two staged things that are seen one over another.
  double get _apart => _whole(gap * 0.75);

  /// How high the line with the number of tokens is.
  late final double _lineHigh = _whole(press * _line);

  /// How high all is that is staged in a strip, one thing under another: a card with the
  /// token that comes with it, or three tokens.
  late final double _along = max(
    card.height + _apart + _highOf(wild),
    takeLimit * (_highOf(coloured) + _apart) - _apart,
  );

  /// How wide it is in a band: a card with a token beside it, and three tokens.
  double get _cardAcross => card.width + gap + token;
  double get _tokensAcross => takeLimit * (token + gap) - gap;

  /// The button that makes the move: in the middle of the screen, and always as wide,
  /// whatever is on it.
  late final Rect _first = () {
    final high = rowOf(press, screen);
    final most = sharing == Sharing.band
        ? (screen.width * _ofScreen).floorToDouble()
        : double.infinity;
    final wide = min(_whole(press * _wide), most);
    return Rect.fromLTWH(middle - wide / 2, screen.bottom - high, wide, high);
  }();

  /// Where the number of tokens is if it is in line with the buttons: at the left end of
  /// their row, and so wide if there is room for that.
  Rect _countInRow(double wide) => Rect.fromLTWH(
    screen.left,
    _first.top,
    min(wide, _first.left - 1.5 * gap - screen.left),
    _first.height,
  );

  /// A strip goes on down to the edge of the screen, beside the first of the buttons, if that
  /// leaves room for it.
  late final Rect _strip = room.right + gap <= _first.left
      ? Rect.fromLTRB(room.left, room.top, room.right, screen.bottom)
      : room;

  /// All the buttons. The other two are at the right end: the cross, which is under the last
  /// of the buttons in the [corner], and the second beside it. Both are as wide. But where the
  /// second leaves too little room for that, the cross may be only as wide as the one over it.
  MoveButtons buttonsUnder(Rect corner) {
    final Rect(:top, :bottom, :right) = _first;
    final apart = 1.5 * gap;
    final room = corner.right - right - 2 * apart;
    final wide = _whole(_first.width * _second);
    final cross = max(corner.width, min(wide, room - wide));
    final second = min(wide, max(0.0, room - cross));
    final from = corner.right - cross;
    return MoveButtons(
      first: _first,
      second: Rect.fromLTRB(from - apart - second, top, from - apart, bottom),
      cancel: Rect.fromLTRB(from, top, corner.right, bottom),
    );
  }

  /// Whether there is room for all of it. The table is not seen any further to the left
  /// than [tableFrom] at some height on the screen.
  bool holdsAll(double Function(double y) tableFrom) {
    switch (sharing) {
      case Sharing.strip:
        return (_inRow ? 0 : _lineHigh + _apart) + _along <= _strip.height;
      case Sharing.underHands:
        // The wild token may be seen beyond the hands, but not over the table.
        final spots = spotsBy(room);
        final foot = spots.wild.top + token * (1 + wild.before);
        return spots.wild.right + gap <= tableFrom(foot) &&
            _tokensUnder != null;
      case Sharing.band:
        return max(card.height, max(_highOf(coloured), _highOf(wild))) <=
                room.height &&
            max(_cardAcross, _tokensAcross) <= room.width;
    }
  }

  /// Where the pieces lie that are staged by the player whose [hand] is there.
  StageSpots spotsBy(Rect hand) {
    final size = Size.square(token);
    final (many, one) = (_highOf(coloured), _highOf(wild));
    switch (sharing) {
      case Sharing.strip:
        // The number is at the top of the strip by that hand, and the rest is under it: the
        // card with the token that comes with it under that, or three tokens. Where there is
        // too little room for that, as by the last hand, it is all the other way up: the
        // number is by the foot of the hand, and the rest is over it. While the number is in
        // line with the buttons there is only the rest, which begins at the top of the hand.
        final line = _inRow ? 0.0 : _lineHigh + _apart;
        final all = line + _along;
        final from = min(hand.top, _strip.bottom - all);
        final over = !_inRow && from + _lineHigh <= hand.top;
        final foot = max(min(hand.bottom, _strip.bottom), _strip.top + all);
        final count = _inRow
            ? _countInRow(across)
            : Rect.fromLTWH(
                room.left,
                over ? foot - _lineHigh : from,
                room.width,
                _lineHigh,
              );
        final top = over ? foot - line - card.height : from + line;
        final each = many + _apart;
        final first = over ? foot - line + _apart - takeLimit * each : top;
        final left = room.center.dx - token / 2;
        return StageSpots(
          count: count,
          card: Offset(room.center.dx - card.width / 2, top) & card,
          wild:
              Offset(
                left,
                (over ? top - _apart - one : top + card.height + _apart) +
                    wild.beyond * token,
              ) &
              size,
          tokens: [
            for (var i = 0; i < takeLimit; i++)
              Offset(left, first + i * each + coloured.beyond * token) & size,
          ],
        );
      case Sharing.underHands:
        // The wild token is beside the card. The number is under them, in line with the
        // buttons: anywhere else it would look as if it was that of the hand it is nearest to.
        final spot = Offset(room.left, _cardTop) & card;
        final beside = max(
          (spot.right + gap / 2 + room.right - token) / 2,
          spot.right + gap,
        );
        return StageSpots(
          count: _countInRow(across),
          card: spot,
          wild: Offset(beside, spot.top + wild.beyond * token) & size,
          tokens:
              _tokensUnder ??
              List.filled(takeLimit, Offset(room.left, spot.top) & size),
        );
      case Sharing.band:
        // All of it is right over the hand of the player, and in the middle of that as far as
        // the screen goes. What stands there does so at the foot of the band. The number is
        // in line with the buttons here as well.
        double from(double wide) =>
            max(room.left, min(hand.center.dx - wide / 2, room.right - wide));
        double level(Seen seen) => room.bottom - (1 + seen.before) * token;
        final left = from(_cardAcross);
        final first = from(_tokensAcross);
        return StageSpots(
          count: _countInRow(_whole(_first.height * _lineWide)),
          card: Offset(left, room.bottom - card.height) & card,
          wild: Offset(left + card.width + gap, level(wild)) & size,
          tokens: [
            for (var i = 0; i < takeLimit; i++)
              Offset(first + i * (token + gap), level(coloured)) & size,
          ],
        );
    }
  }

  /// Under the hands a card is level with the near row of the market, as far as there is
  /// room for that.
  late final double _cardTop = min(
    room.bottom - card.height,
    max(room.top, level - card.height / 2),
  );

  /// Where three tokens lie under the hands, in the place of a card: two of them side by
  /// side and the third before the first, or if there is no room for that, all in a row.
  /// Null if neither will do.
  late final List<Rect>? _tokensUnder = () {
    final high = _highOf(coloured);
    final size = Size.square(token);
    final (from, to) = (_cardTop, _cardTop + card.height);
    Rect spot(double left, double top) =>
        Offset(left, top + coloured.beyond * token) & size;
    // Those that are high are seen a little from the side, and need more space.
    final step =
        token + max(gap, min(token * 0.35, room.width * 0.8 - 2 * token));
    final left = room.center.dx - (step + token) / 2;
    final top = (from + to - 2 * high - _apart) / 2;
    if (left >= room.left && top >= from) {
      return [
        spot(left, top),
        spot(left + step, top),
        spot(left, top + high + _apart),
      ];
    }
    final row = takeLimit * (token + gap) - gap;
    if (row > room.width) return null;
    final first = room.center.dx - row / 2;
    final level = (from + to - high) / 2;
    return [
      for (var i = 0; i < takeLimit; i++)
        spot(first + i * (token + gap), level),
    ];
  }();
}

/// The best there was of all the ways to lay everything out: how the screen is
/// shared out, how the tokens stand, and how large everything is.
class _Fit {
  _Fit(
    _Shares shares, {
    required this.way,
    required this.card,
    required this.token,
    required this.left,
    required this.cornerHigh,
    required this.tiles,
    required this.tileRows,
    required this.supplyFrom,
    this.tilesTo = 0,
    this.forDeck = 0,
    this.spareTiles = 0,
    this.spare = 0,
    double? spareWidth,
  }) : spareWidth = spareWidth ?? max(0, min(spare, spareTiles)),
       sharing = shares.sharing,
       hand = shares.hand,
       view = shares.view,
       stage = shares.stage;

  final Sharing sharing;
  final PanelLayout hand;

  /// The part of the screen for the table, and that for what is staged.
  final Rect view;
  final Rect stage;

  _Shares get shares =>
      (sharing: sharing, hand: hand, view: view, stage: stage);

  /// How the tokens stand.
  final Clusters way;

  /// How wide a card and a token are.
  final double card;
  final double token;

  /// How much there is at the least to the left of the draw piles.
  final double left;

  /// How high the buttons in the corner are.
  final double cornerHigh;

  /// How the patrons lie, how far off each row of them begins and how many are in it. And
  /// if they are in one beyond the market, how far to the right they can go, and how much
  /// further from it than usual they are for the far draw pile to be seen before them.
  final _Tiles tiles;
  final List<({double from, int count})> tileRows;
  final double tilesTo;
  final double forDeck;

  /// How far off the supply is seen to begin, if that is beside the market.
  final double supplyFrom;

  /// How much further from the market a supply beside that could be, and the patrons. It
  /// is less than nothing for stacks that stand nearer to it than others may.
  final double spare;
  final double spareTiles;

  /// How much of the width of the table there is to spare for the market and for the
  /// numbers by the draw piles.
  final double spareWidth;

  /// How far apart the cards can lie for that: 1 is as far as they may.
  double get loose =>
      (min(spare, spareTiles) *
              BoardLayout._toEachColumn /
              (card * BoardLayout._cardsLoosened))
          .clamp(0.0, 1.0);
}

/// How wide the patrons are, how many of them are side by side, and whether they begin
/// beside the buttons in the corner and not under those. Next to the market that is only
/// the first of them, and the others are in rows under it.
typedef _Tiles = ({double wide, int abreast, bool beside});

/// The screen shared out for cards of some size.
typedef _Shares = ({Sharing sharing, PanelLayout hand, Rect view, Rect stage});

/// Looks for the best way to lay everything out: the one with the largest cards. The
/// larger those are, the less room is left to the tokens, so it is a balance of the
/// two, in which the cards count for a good deal more. The patrons need little room at
/// first. How large they are to be is a matter between them and the tokens alone, once the
/// size of the cards is settled. Hands that are along the bottom get what height is left.
class _Search {
  _Search({
    required this.inner,
    required this.players,
    required this.patrons,
    required this.ways,
    required this.gap,
    required this.press,
    required this.unit,
    required this.corner,
    required this.cornerCount,
    required this.leastTile,
    required this.low,
    required this.middle,
  });

  /// The screen but for a little space round everything.
  final Rect inner;

  /// How far to the right the middle of the whole screen is.
  final double middle;

  final int players;
  final int patrons;

  /// All the ways that there are for the tokens to stand.
  final List<Clusters> ways;

  /// The space between neighbouring things on the screen, and how high the button that
  /// makes a move is.
  final double gap;
  final double press;

  /// The unit of a hand where there is room for that.
  final double unit;

  /// How high the buttons in the corner are beside hands at the left, how many there are,
  /// and the least that a patron may be.
  final double corner;
  final int cornerCount;
  final double leastTile;

  /// Whether the screen is as low as that of a phone on its side.
  final bool low;

  /// How high they are at the least if the screen is shared out like that. Over hands along
  /// the bottom that is as low as the buttons that make a move, for the patrons to have the
  /// room.
  double cornerIn(Sharing sharing) =>
      sharing == Sharing.band ? _Stage.rowOf(press, inner) : corner;

  /// How much more the size of the cards counts than that of the tokens. On an upright
  /// screen all of it is one under another, and it is the tokens that are to give way.
  late final double _cardsCount = inner.height > inner.width ? 6 : 4;

  /// Of the patrons and the tokens, how much the one counts that is nearer to the width it
  /// is to have than the other. How good patrons are that do not fill their last row, next
  /// to those that do. And how much better it is if the cards can lie as far apart as they
  /// may.
  static const double _otherCounts = 0.4;
  static const double _ragged = 0.9;
  static const double _looseCounts = 0.05;

  /// How much larger the cards have to be for what is staged to have a strip of its own,
  /// or for the hands to go along the bottom.
  static double _worth(Sharing sharing) => switch (sharing) {
    Sharing.underHands => 1,
    Sharing.strip => 1.04,
    Sharing.band => 1.02,
  };

  /// How wide a token is at the most, as a share of a card's width, and how wide it
  /// has to be among others for what is in it to be seen.
  static const double _suitedToken = 0.62;
  static const double _leastToken = 0.28;

  /// How wide a token is to be: chips as wide as they can, and vessels up to where they can
  /// hide some of each other.
  static double _fullToken(Clusters way) =>
      way.piled ? _suitedToken : BoardLayout._fullVessel;

  /// Over hands along the bottom the tokens give way to the patrons: it is enough if they
  /// have so much of that. So they do beside the market on a phone on its side, but there
  /// they never get narrower for it than so many points.
  static const double _enough = 0.7;
  static const double _enoughOnSide = 0.8;
  static const double _leastOnSide = 20;

  /// How wide a patron has to be among cards of that width. Over hands along the bottom the
  /// cards would leave it too little of the depth. So there it is nearly as wide from the
  /// start as it is to be, in a row beyond the market or beside that.
  double leastTileFor(double card, Sharing sharing, ClusterPlace place) {
    final share = switch ((sharing, place)) {
      (Sharing.band, ClusterPlace.under) => 0.72,
      (Sharing.band, ClusterPlace.beside) => 0.6,
      _ => 0.4,
    };
    return max(leastTile, card * share);
  }

  /// How much larger the hands may be where they are along the bottom, if there is height
  /// to spare.
  static const double _larger = 1.25;

  /// The size of the cards is found first, and nothing makes them smaller after that.
  _Fit get best {
    final fit = _withLargestCards;
    if (fit == null) return _tiny;
    final larger = _withLargerTokens(_withLargerTiles(fit));
    return _withLargerHands(_withHigherCorner(larger));
  }

  /// The best balance of the cards and the tokens, with patrons that need little room.
  _Fit? get _withLargestCards {
    _Fit? best;
    var good = 0.0;
    // First with patrons and tokens that are large enough to see what is on them, and in
    // them, then with whatever there is room for.
    for (final (least, leastTile) in const [
      (_leastToken, 1.0),
      (_leastToken, 0.75),
      (0.0, 0.75),
      (0.0, 0.0),
    ]) {
      if (best != null) break;
      for (final sharing in Sharing.values) {
        final hands = _unitFor(sharing);
        final liked =
            (sharing == Sharing.band ? hands / unit : 1.0) /
            pow(_worth(sharing), _cardsCount);
        final most = inner.height / (3 / cardShape);
        for (var card = most.floorToDouble(); card >= 8; card--) {
          final weight = liked * pow(card, _cardsCount);
          // With cards that small it is no better however large the tokens.
          if (weight * card * _suitedToken <= good) break;
          final shares = _shareOut(sharing, hands, card);
          if (shares == null) continue;
          for (final way in ways) {
            final tile = leastTile * leastTileFor(card, sharing, way.place);
            final plan = _Plan.of(this, shares, way, card, leastTile: tile);
            final token = plan.largest(max(card * least, good / weight));
            if (token == null) continue;
            good = weight * token;
            best = plan.withTokens(token);
          }
        }
      }
    }
    return best;
  }

  /// The same cards with larger patrons, for which the tokens may have to be smaller. Each
  /// of the two has a width that it is to have: patrons and chips the most that they may
  /// have, and vessels that up to which they can hide some of each other.
  ///
  /// Beside the market on a phone on its side such patrons are still hard to read. So they
  /// are made larger from there on, up to the width of a card, for which the tokens give
  /// way. No patron is any smaller for that than it would be without, and nor is a token
  /// that would be narrower than [_leastOnSide] anyway.
  _Fit _withLargerTiles(_Fit fit) {
    final _Fit(:sharing, :way, :card) = fit;
    final overHands = sharing == Sharing.band;
    final wide = card * _fullToken(way);
    final least = card * _leastToken;
    final even = _balanced(
      fit,
      fullTile: (card * BoardLayout._tileShare).floorToDouble(),
      fullToken: overHands ? wide * _enough : wide,
      leastToken: fit.token < least ? 0 : least,
    );
    if (!low || overHands || way.place == ClusterPlace.under) return even;
    return _balanced(
      even,
      likedSoFar: _likedIn(way.place, even.tiles.abreast, even.tiles.beside),
      fullTile: card,
      fullToken: wide * _enoughOnSide,
      leastToken: min(_withLargerTokens(even).token, max(least, _leastOnSide)),
    );
  }

  /// How good it is for the patrons to lie like that: as many as that [abreast], and maybe
  /// the first of them beside the buttons in the corner.
  double _likedIn(ClusterPlace place, int abreast, bool besideCorner) {
    final apart = place == ClusterPlace.beside && besideCorner ? 1 : 0;
    return (patrons - apart) % abreast == 0 ? 1.0 : _ragged;
  }

  /// The same with patrons that are larger, but no wider than [fullTile], and with tokens
  /// that are to be as wide as [fullToken]. Where there is too little room for both, they
  /// are smaller than that by about the same share, but no token is narrower than
  /// [leastToken]. Of what is about as good, that is best which leaves the market the most
  /// of the width. [likedSoFar] is how good it is for the patrons to lie as they did before.
  _Fit _balanced(
    _Fit fit, {
    double likedSoFar = 1,
    required double fullTile,
    required double fullToken,
    required double leastToken,
  }) {
    final _Fit(:shares, :card) = fit;
    final beside = fit.way.place == ClusterPlace.beside;

    // The one that is further from its width counts for the most, and how loosely the cards
    // lie then for a little.
    double rated(double token, double tile, double loose) {
      final (one, other) = (token / fullToken, tile / fullTile);
      return min(one, other) *
          pow(max(one, other), _otherCounts) *
          (1 + _looseCounts * loose);
    }

    var best = fit;
    var good = likedSoFar * rated(fit.token, fit.tiles.wide, fit.loose);
    for (final way in ways.where((way) => way.place == fit.way.place)) {
      for (final abreast in beside ? const [2, 3] : [patrons]) {
        for (final besideCorner in const [false, true]) {
          final liked = _likedIn(fit.way.place, abreast, besideCorner);
          for (var wide = fullTile; wide > fit.tiles.wide; wide--) {
            // With patrons that small it is no better however large the tokens.
            if (liked * rated(card * _suitedToken, wide, 1) <= good) break;
            final tiles = (wide: wide, abreast: abreast, beside: besideCorner);
            final plan = _Plan.of(this, shares, way, card, tiles: tiles);
            final token = plan.largest(leastToken);
            if (token == null) continue;
            final tried = plan.withTokens(token);
            final now = liked * rated(token, wide, tried.loose);
            // Of those that are as good as each other the first is taken.
            if (now < good * 1.002) continue;
            good = now;
            best = tried;
          }
        }
      }
    }
    return best;
  }

  /// The same with larger tokens, if there are numbers on both sides of the stacks. As they
  /// may lie over those, the stacks can begin nearer to the cards. Nothing but the tokens is
  /// any different for that.
  _Fit _withLargerTokens(_Fit fit) {
    if (!fit.way.countedRight(1)) return fit;
    final plan = _again(fit, fit.shares);
    final token = plan.largest(fit.token);
    return token == null ? fit : plan.withTokens(token);
  }

  /// The same with larger hands, if those are along the bottom. They have the height that
  /// nothing else needs. Of the tokens only such as are wider than they are to be make room
  /// for that.
  _Fit _withLargerHands(_Fit fit) {
    if (fit.sharing != Sharing.band) return fit;
    final wide = min(fit.token, fit.card * _fullToken(fit.way));
    var larger = min(unit * _larger, _mostInRow);
    for (; larger > fit.hand.unit + 0.2; larger -= 0.2) {
      final shares = _shareOut(Sharing.band, larger, fit.card);
      if (shares == null) continue;
      final plan = _again(fit, shares, cornerHigh: fit.cornerHigh);
      final token = plan.largest(wide - 0.06);
      if (token != null) return plan.withTokens(token);
    }
    return fit;
  }

  /// The same with higher buttons in the corner, if those are lower than beside hands at the
  /// left. Beside the patrons there is room for that, and they go no lower than those, so
  /// that nothing moves for it. Where they are over the patrons they have what is to spare,
  /// and of the tokens only such as are wider than they are to be make room for it.
  _Fit _withHigherCorner(_Fit fit) {
    final wide = min(fit.token, fit.card * _fullToken(fit.way));
    for (var high = corner; high > fit.cornerHigh; high--) {
      final plan = _again(fit, fit.shares, cornerHigh: high);
      final foot = plan.tilesFrom + fit.tiles.wide;
      if (fit.tiles.beside && plan.underCorner > foot) continue;
      final token = plan.holdsAll(fit.token)
          ? fit.token
          : plan.largest(wide - 0.06);
      if (token != null) return plan.withTokens(token);
    }
    return fit;
  }

  /// The table set out as it is in that, on a screen that may be shared out otherwise, or
  /// with other buttons in the corner.
  _Plan _again(_Fit fit, _Shares shares, {double? cornerHigh}) => _Plan.of(
    this,
    shares,
    fit.way,
    fit.card,
    tiles: fit.tiles,
    spareWidth: fit.way.countedRight(1) ? fit.spareWidth : null,
    cornerHigh: cornerHigh,
  );

  /// What there is on a screen that has no room for anything.
  _Fit get _tiny => _Fit(
    (
      sharing: Sharing.strip,
      hand: PanelLayout(1),
      view: Rect.fromLTRB(
        inner.center.dx,
        inner.top,
        max(inner.center.dx + 8, inner.right),
        max(inner.top + 8, inner.bottom),
      ),
      stage: inner,
    ),
    way: ways.first,
    card: 8,
    token: 4,
    left: 2,
    cornerHigh: corner,
    tiles: (wide: 6, abreast: patrons, beside: false),
    tileRows: [(from: 0, count: patrons)],
    supplyFrom: 8,
  );

  /// Where the row of the buttons begins, and what there is over it for the hands and for
  /// what is staged.
  double get _floor => inner.bottom - _Stage.rowOf(press, inner);
  Rect get overButtons =>
      Rect.fromLTRB(inner.left, inner.top, inner.right, _floor - gap);

  /// What there is for the hands. Four of them have all of the height, down to the very
  /// bottom, as there is nothing under them then.
  Rect handsIn(Sharing sharing) =>
      _Stage.countsInRow(sharing, players) ? overButtons : inner;

  /// How large the hands are: as large as they are to be, if they can.
  double _unitFor(Sharing sharing) {
    if (sharing == Sharing.band) return min(unit, _mostInRow);
    final high = (handsIn(sharing).height - (players - 1) * gap) / players;
    return min(unit, high / PanelLayout.deep);
  }

  /// How large they can be at the most in a row along the bottom.
  double get _mostInRow {
    final wide = (inner.width - (players - 1) * gap) / players;
    return min(wide / PanelLayout.across, inner.height / 3 / PanelLayout.deep);
  }

  /// The screen shared out like that, or null if there is no room for cards as wide as
  /// that where they are staged.
  _Shares? _shareOut(Sharing sharing, double unit, double card) {
    final high = card / cardShape;
    switch (sharing) {
      case Sharing.strip:
        final hand = PanelLayout(unit);
        final stage = Rect.fromLTWH(
          inner.left + hand.size.width + 2 * gap,
          inner.top,
          card,
          overButtons.height,
        );
        return (
          sharing: sharing,
          hand: hand,
          view: _viewFrom(stage.right + gap),
          stage: stage,
        );
      case Sharing.underHands:
        // A card with a token beside it may be wider than the hands. Those go by the screen
        // alone, and not by the cards, so that they are the same in every look.
        final hand = PanelLayout(unit);
        final Size(:width, :height) = hand.size;
        final stage = Rect.fromLTRB(
          inner.left,
          inner.top + players * (height + gap) - gap / 2,
          inner.left + max(width, _Stage.widthUnder(card, gap)),
          overButtons.bottom,
        );
        if (stage.height < high.floorToDouble() + gap / 2) return null;
        return (
          sharing: sharing,
          hand: hand,
          view: _viewFrom(stage.right + gap),
          stage: stage,
        );
      case Sharing.band:
        // They share the width evenly, but none is much wider than what is in it.
        final each = (inner.width - (players - 1) * gap) / players;
        final hand = PanelLayout(
          unit,
          width: min(each, unit * PanelLayout.across * 1.3).floorToDouble(),
        );
        final bottom = overButtons.bottom - hand.size.height - 2 * gap;
        final stage = Rect.fromLTRB(
          inner.left,
          bottom - high,
          inner.right,
          bottom,
        );
        return (
          sharing: sharing,
          hand: hand,
          view: Rect.fromLTRB(
            inner.left,
            inner.top,
            inner.right,
            stage.top - gap,
          ),
          stage: stage,
        );
    }
  }

  /// The part of the screen for the table if that begins there, over the row of buttons.
  Rect _viewFrom(double left) =>
      Rect.fromLTRB(left, inner.top, inner.right, _floor);

  /// What there is for them to the right of the market, on a table that has so much
  /// [room], if the columns of that are as close together as they may be.
  static double besideMarket(Size room, double card, double gap, double left) =>
      room.width -
      left -
      card *
          (BoardLayout._deckRoom +
              marketSize +
              BoardLayout._groupsApart +
              BoardLayout._around) -
      marketSize * max(gap, card * BoardLayout._cardsApart);
}

/// The table set out in one of the ways there are, with cards of some size.
abstract class _Plan {
  _Plan(
    this.search,
    this.shares,
    this.way,
    this.card,
    this._asked,
    this.leastTile,
    this.cornerHigh,
  ) : room = Camera.roomIn(shares.view.size) {
    camera = Camera.over(Offset.zero & room, shares.view);
  }

  factory _Plan.of(
    _Search search,
    _Shares shares,
    Clusters way,
    double card, {
    _Tiles? tiles,
    double leastTile = 0,
    double? spareWidth,
    double? cornerHigh,
  }) {
    final high = cornerHigh ?? search.cornerIn(shares.sharing);
    return way.place == ClusterPlace.beside
        ? _Beside(
            search,
            shares,
            way,
            card,
            tiles,
            leastTile,
            high,
            spareWidth: spareWidth,
          )
        : _Under(search, shares, way, card, tiles, leastTile, high);
  }

  final _Search search;
  final _Shares shares;
  final Clusters way;
  final double card;

  /// How the patrons lie: as they are asked to, or else so that they need little room. And
  /// the least that they may be wide then.
  final _Tiles? _asked;
  final double leastTile;
  late final _Tiles tiles = _asked ?? small;
  _Tiles get small;

  /// How much of the table there is to be seen, and how.
  final Size room;
  late final Camera camera;

  double get gap => search.gap;
  double get high => card / cardShape;

  /// What there is to the left of the draw piles. Even the highest and thickest of them,
  /// seen from the right as they are, is not to reach as far as what is beside the table.
  late final double left =
      card *
      max(
        BoardLayout._leftOfDecks,
        -camera.leanAt(Offset(0, room.height)).dx * BoardLayout.deckOut - 0.03,
      );

  /// The space between two patrons.
  double get between => max(gap, card * BoardLayout._tilesApart);

  /// How high the buttons in the corner are. As far as that the far end of the table is
  /// under those.
  final double cornerHigh;
  late final double underCorner = camera
      .unproject(shares.view.topCenter.translate(0, cornerHigh))
      .dy;

  /// As far to the right as this there is room beside [count] buttons in the corner, if each
  /// is no wider than that. That is the same however high they are, as they make room for
  /// the little that a patron is seen further out lower down.
  double leftOfCorner(int count, double wide) => camera
      .unproject(
        Offset(
          shares.view.right - count * (search.corner * wide + gap),
          shares.view.top + search.cornerIn(shares.sharing),
        ),
      )
      .dx;

  /// How far off the first of the patrons begin. Any that are beside the buttons in the
  /// corner are level with those, but not so near to the edge of the table as that would
  /// have them if they are large.
  double get tilesFrom => tiles.beside
      ? max(card * fromEdge, (underCorner - tiles.wide) / 2).floorToDouble()
      : underCorner + card * BoardLayout._underCorner;
  double get fromEdge => BoardLayout._around;

  /// How far off the supply is seen to begin.
  double get supplyFrom;

  /// Whether there is room for the cards and the patrons.
  bool get holdsCards;

  /// Whether there is room for tokens of that width as well.
  bool holds(double token);

  _Fit withTokens(double token);

  /// How wide a token can be at the most, if that is [larger] than so much.
  double? largest(double larger) {
    final suited = card * _Search._suitedToken;
    var token = larger + 0.01;
    if (token > suited || !holdsAll(token)) return null;
    if (holdsAll(suited)) return suited;
    var tooWide = suited;
    while (tooWide - token > 0.05) {
      final tried = (token + tooWide) / 2;
      holdsAll(tried) ? token = tried : tooWide = tried;
    }
    return token;
  }

  /// Whether there is room for all of it, with tokens of that width.
  bool holdsAll(double token) =>
      holdsCards && holds(token) && _holdsStaged(token);

  /// Whether what is staged has room as well. Nothing in the supply is seen more aslant
  /// than from where that begins.
  bool _holdsStaged(double token) {
    final lean = camera.leanAt(Offset(0, supplyFrom));
    Seen seen(int kind) => way.kinds[kind].seenFrom(lean);
    final all = [for (final resource in Resource.values) seen(resource.index)];
    return _Stage(
      shares.sharing,
      shares.stage,
      players: search.players,
      across: shares.hand.size.width,
      press: search.press,
      gap: gap,
      card: Size(card, high.floorToDouble()),
      token: token,
      coloured: (
        beyond: all.map((seen) => seen.beyond).reduce(max),
        before: all.map((seen) => seen.before).reduce(max),
      ),
      wild: seen(wildKind),
      // Nothing is any lower than that, and it is there that the table is widest.
      level: shares.stage.bottom,
      screen: search.inner,
      middle: search.middle,
    ).holdsAll((y) => camera.project(Offset(0, _tableAt(y))).dx);
  }

  /// How far off on the table it is seen at a height on the screen.
  double _tableAt(double y) =>
      camera.unproject(Offset(shares.view.left, y)).dy.clamp(0.0, room.height);
}

/// The supply to the right of the market, and the patrons beyond that.
class _Beside extends _Plan {
  _Beside(
    super.search,
    super.shares,
    super.way,
    super.card,
    super._asked,
    super.leastTile,
    super.cornerHigh, {
    this.spareWidth,
  });

  /// If only the tokens are to be larger than they were, how much of the width there was to
  /// spare. The market keeps that, and the stacks may stand closer to it.
  final double? spareWidth;
  late final double _leastSpare = switch (spareWidth) {
    null => 0,
    final kept =>
      kept - card * (BoardLayout._vesselsApart - BoardLayout._stacksApart),
  };

  late final double wide = _Search.besideMarket(room, card, gap, left);

  @override
  double get fromEdge => BoardLayout._tileFromEdge;

  /// They are in two rows at the most, and there is room for three side by side even if
  /// there are only two in each. So there is room for two that are a good deal larger.
  @override
  _Tiles get small => (
    wide: min(
      card * BoardLayout._tileShare,
      (wide + card * BoardLayout._around / 2 - 2 * between) / 3,
    ).floorToDouble(),
    abreast: search.patrons == 4 ? 2 : 3,
    beside: false,
  );

  /// How far off each row of the patrons begins, and how many are in it.
  late final List<({double from, int count})> tileRows = () {
    final (wide: tile, :abreast, :beside) = tiles;
    final under = beside
        ? max(
            tilesFrom + tile + between,
            underCorner + card * BoardLayout._underCorner,
          )
        : tilesFrom;
    final rest = search.patrons - (beside ? 1 : 0);
    return [
      if (beside) (from: tilesFrom, count: 1),
      for (var i = 0; i * abreast < rest; i++)
        (
          from: under + i * (tile + between),
          count: min(abreast, rest - i * abreast),
        ),
    ];
  }();

  /// How much further from the market the patrons could be.
  late final double spareTiles = () {
    final (wide: tile, :abreast, :beside) = tiles;
    final inRow =
        wide +
        card * BoardLayout._around / 2 -
        abreast * tile -
        (abreast - 1) * between;
    // However many buttons there are, there is room for three.
    final corner = leftOfCorner(3, BoardLayout._cornerLeast);
    return beside ? min(inRow, corner - closest - tile) : inRow;
  }();

  /// The nearest to the market that the supply can begin, and a patron that is beside the
  /// buttons in the corner.
  late final double closest =
      room.width -
      wide -
      card *
          (BoardLayout._around +
              BoardLayout._groupsApart -
              BoardLayout._vesselsApart);

  @override
  late final double supplyFrom =
      tileRows.last.from + tiles.wide + card * BoardLayout._underTiles;

  @override
  bool get holdsCards =>
      tiles.wide >= leastTile &&
      spareTiles >= 0 &&
      card * (3 / cardShape + 2 * BoardLayout._rowsApart + BoardLayout._ends) <=
          room.height;

  /// As far as this the supply can go on.
  late final double near = room.height - card * BoardLayout._clusterEdge;

  late final double over = BoardLayout.overTiles(card, tiles.wide);

  @override
  bool holds(double token) =>
      way.endFrom(
            supplyFrom,
            camera,
            token,
            closer: BoardLayout.closest(way, card, token),
            over: over,
          ) <=
          near &&
      spare(token) >= _leastSpare;

  /// How much further from the market the supply could be. What stands up leans outward.
  /// Piles are not to be seen beyond the edge of the table then. Of vessels only the feet
  /// have to be on that, but all of them on the part of the screen that is for it.
  double spare(double token) {
    final around = card * BoardLayout._around;
    if (way.piled) {
      final lean = way.overhang(room.width - around, camera, token);
      return wide - way.wide * token - max(0.0, lean - around);
    }
    final onTable = room.width - around / 2 - closest - way.wide * token;
    final inView = way.roomBeside(
      shares.view.right,
      camera,
      token: token,
      left: closest,
      places: way
          .spread(
            supplyFrom,
            near,
            camera,
            token: token,
            closest: BoardLayout.closest(way, card, token),
            over: over,
          )
          .places,
    );
    return min(onTable, inView);
  }

  @override
  _Fit withTokens(double token) => _Fit(
    shares,
    way: way,
    card: card,
    token: token,
    left: left,
    cornerHigh: cornerHigh,
    tiles: tiles,
    tileRows: tileRows,
    supplyFrom: supplyFrom,
    spareTiles: spareTiles,
    spare: way.piled ? wide - way.wide * token - card * 0.12 : spare(token),
    spareWidth: spareWidth,
  );
}

/// The supply under the market, and the patrons in a row beyond that.
class _Under extends _Plan {
  _Under(
    super.search,
    super.shares,
    super.way,
    super.card,
    super._asked,
    super.leastTile,
    super.cornerHigh,
  );

  late final double market =
      card * (BoardLayout._deckRoom + marketSize) +
      marketSize * max(gap, card * BoardLayout._cardsApart);

  /// What there is on both sides of it, besides what is to the left of it anyway.
  late final double beside =
      room.width - market - left - card * BoardLayout._around;

  /// Where the slot of the far draw pile ends, and the first of the cards beside it begins.
  late final double _deckTo = left + beside / 2 + card * BoardLayout._deckRoom;
  late final double _cardsFrom =
      _deckTo + max(gap, card * BoardLayout._cardsApart);

  /// Whether the hands are along the bottom. All of it is one under another then, and what
  /// room there is has to do for more.
  bool get _overHands => shares.sharing == Sharing.band;

  /// The patrons are in one row, which can go on as far as the market does, or as far as the
  /// buttons in the corner if it is beside those.
  late final double _marketTo = left + beside / 2 + market;
  late final double _cornerFrom = _overHands && search.cornerCount == 2
      ? leftOfCorner(2, BoardLayout._twoByRow)
      : leftOfCorner(3, BoardLayout._threeByRow);
  double tilesTo(bool besideCorner) =>
      besideCorner ? min(_marketTo, _cornerFrom) : _marketTo;

  /// How wide each of them can be. The row begins over the first of the cards. If it is
  /// beside the buttons it may begin at the left edge of the table, over the far draw pile.
  double _mostTile(bool besideCorner) {
    final from = besideCorner && _overHands
        ? card * BoardLayout._around
        : _cardsFrom;
    final wide = tilesTo(besideCorner) - from - (search.patrons - 1) * between;
    return min(card * BoardLayout._tileShare, wide / search.patrons);
  }

  /// They are beside the buttons, or under those if they were too small beside them. Over
  /// the hands they are no larger at first than they have to be, but for what takes none of
  /// the depth.
  @override
  _Tiles get small {
    final beside = _mostTile(true).floorToDouble() >= leastTile;
    var wide = _mostTile(beside).floorToDouble();
    if (_overHands && leastTile > 0) {
      final level = beside ? underCorner - card * fromEdge : 0.0;
      wide = min(wide, max(leastTile.ceilToDouble(), level.floorToDouble()));
    }
    return (wide: wide, abreast: search.patrons, beside: beside);
  }

  /// Where the market begins, at the furthest.
  late final double _marketFrom =
      max(tilesFrom + tiles.wide, underCorner) +
      card * BoardLayout._tilesBeyond;

  /// How much further off it is, if a patron is right beyond the far draw pile. That is
  /// seen to stand out over what there is before the patrons, and is not to hide any.
  late final double _forDeck = () {
    final pile = camera.topOf(
      Offset(
        _deckTo - card * BoardLayout._beforeDeck,
        _marketFrom + card * BoardLayout._deckNearer,
      ),
      card * BoardLayout.deckOut,
    );
    final line = search.patrons * (tiles.wide + between) - between;
    if (tilesTo(tiles.beside) - line > pile.dx) return 0.0;
    final near = tilesFrom + tiles.wide + card * BoardLayout._overDeck;
    return max(0.0, near - pile.dy);
  }();

  @override
  late final double supplyFrom =
      _marketFrom +
      _forDeck +
      3 * high +
      card * (2 * BoardLayout._rowsApart + BoardLayout._clustersUnder);

  @override
  bool get holdsCards =>
      beside >= 0 &&
      tiles.wide >= leastTile &&
      tiles.wide <= _mostTile(tiles.beside) &&
      supplyFrom <= room.height;

  @override
  bool holds(double token) {
    final wide = way.wide * token;
    final lean = way.overhang((room.width + wide) / 2, camera, token);
    return wide + 2 * lean <= room.width - card * BoardLayout._around &&
        way.endFrom(
                  supplyFrom,
                  camera,
                  token,
                  closer: BoardLayout.closest(way, card, token),
                ) +
                card * BoardLayout._clusterEdge <=
            room.height;
  }

  @override
  _Fit withTokens(double token) => _Fit(
    shares,
    way: way,
    card: card,
    token: token,
    left: left,
    cornerHigh: cornerHigh,
    tiles: tiles,
    tileRows: [(from: tilesFrom, count: search.patrons)],
    tilesTo: tiles.beside ? _cornerFrom : _marketTo,
    forDeck: _forDeck,
    supplyFrom: supplyFrom,
  );
}

/// Where the numbers by the stacks are on the screen, if there is room everywhere.
///
/// Each is before the left side of its stack, wherever that ends, or beside the right one
/// ([Clusters.countedRight]): level with the number at the left of the same rank, and just
/// beyond all that is seen of the stack while none of it is gone. Beside the market those of
/// a column are in a line. That goes the same way as the sides of the cards, in the middle
/// between where the first and the last of them would be by themselves.
class _StackCounts {
  _StackCounts(
    this.clusters,
    this.camera, {
    required double card,
    required this.token,
    required this.left,
    required this.places,
  }) : wide = max(
         token * BoardLayout._countByStack,
         card * BoardLayout._costOnCard,
       );

  final Clusters clusters;
  final Camera camera;

  /// How wide a token is, and a number on the table.
  final double token;
  final double wide;

  /// Where the supply begins, and each rank of it.
  final double left;
  final List<double> places;

  /// All of them, one for each kind.
  late final List<Rect> all = () {
    final alone = [
      for (var kind = 0; kind < tokenKinds; kind++)
        clusters.countedRight(kind) ? _afterStack(kind) : _beforeStack(kind),
    ];
    if (clusters.place == ClusterPlace.under) return alone;
    // What is seen behind them of the table.
    final behind = [for (final count in alone) camera.unproject(count.center)];
    double line(int column) {
      final across = [
        for (var kind = column; kind < tokenKinds; kind += clusters.abreast)
          behind[kind].dx,
      ];
      return (across.reduce(min) + across.reduce(max)) / 2;
    }

    final lines = [
      for (var column = 0; column < clusters.abreast; column++) line(column),
    ];
    return [
      for (final (kind, count) in alone.indexed)
        Rect.fromCircle(
          center: camera.project(
            Offset(lines[kind % clusters.abreast], behind[kind].dy),
          ),
          radius: count.width / 2,
        ),
    ];
  }();

  Iterable<Rect> get atLeft => [
    for (final (kind, count) in all.indexed)
      if (!clusters.countedRight(kind)) count,
  ];

  /// How much of the screen there is between those at the right and an [edge].
  double roomUpTo(double edge) => [
    for (final (kind, count) in all.indexed)
      if (clusters.countedRight(kind)) edge - count.right,
  ].fold(double.infinity, min);

  Offset _rankOf(int kind) => Offset(left, places[kind ~/ clusters.abreast]);

  Rect _beforeStack(int kind) {
    final Cluster(:label, :stature) = clusters.kinds[kind];
    final at = _rankOf(kind) + label * token;
    final high = stature.rim * token * BoardLayout._countUp;
    return Rect.fromCircle(
      center: camera.project(at, high),
      radius: max(BoardLayout._leastCount, wide * camera.scaleAt(at, high)) / 2,
    );
  }

  Rect _afterStack(int kind) {
    final level = _beforeStack(kind - 1);
    final (middle, radius) = (level.center.dy, level.width / 2);
    final Cluster(:foot, :reach, :spots, :stature) = clusters.kinds[kind];
    final rank = _rankOf(kind);
    final lean = camera.leanAt(rank + foot.center * token);
    var beside = camera.project(rank + foot.centerRight * token).dx;
    for (final spot in spots) {
      // The right side of one is seen from its rim down to where it stands.
      final edge =
          rank +
          (Cluster.standing(spot, lean) + Offset(reach.right, 0)) * token;
      final rim = camera.project(edge, (spot.lift + stature.rim) * token);
      final low = camera.project(edge, spot.lift * token);
      final next = Offset.lerp(
        rim,
        low,
        clampDouble((middle - rim.dy) / (low.dy - rim.dy), 0, 1),
      )!;
      for (final seen in [rim, next]) {
        final off = seen.dy - middle;
        if (off.abs() >= radius) continue;
        beside = max(beside, seen.dx + sqrt(radius * radius - off * off));
      }
    }
    return Rect.fromCircle(
      center: Offset(beside - level.width * BoardLayout._countOver, middle),
      radius: radius,
    );
  }
}

/// Where the ranks of tokens begin, and how much there is between two of them.
typedef _Ranks = ({List<double> places, double apart});

/// Where things are inside a player's panel, from its top left corner.
///
/// In a line at the top are the avatar, the name of the player and under that their
/// points, which are the largest number there. Under the line is a column for each
/// resource, with the cards owned that give it over the tokens held of it. One more
/// column has the reserved cards, in a small fan, over the wild tokens.
///
/// All panels are alike, but for how large they are, and for how much there is on both
/// sides of all that where they are wider than they need to be. Everything goes by the
/// width of a column, the [unit].
class PanelLayout {
  PanelLayout(this.unit, {double? width})
    : size = Size(
        max(width ?? 0, (unit * across).ceilToDouble()),
        (unit * deep).ceilToDouble(),
      ) {
    final u = unit;
    final left = ((size.width - u * across) / 2).floorToDouble() + u * _pad;
    final right = left + u * _columns;
    avatar = Rect.fromLTWH(left, u * _pad, u * _avatar, u * _avatar);
    final beside = avatar.right + u * 0.3;
    name = Rect.fromLTRB(beside, avatar.top, right, avatar.top + u * _name);
    points = Rect.fromLTRB(
      right - u * _points * 1.9,
      avatar.bottom - u * _points,
      right,
      avatar.bottom,
    );

    final chipTop = avatar.bottom + u * _underLine;
    final dotTop = chipTop + u * (_chip + _betweenRows);
    bonuses = [
      for (var i = 0; i < Resource.values.length; i++)
        Rect.fromLTWH(
          left + u * (i + (1 - _chipWidth) / 2),
          chipTop,
          u * _chipWidth,
          u * _chip,
        ),
    ];
    final last = left + u * (Resource.values.length + 0.5);
    tokens = [
      for (var i = 0; i < Resource.values.length; i++)
        Rect.fromLTWH(
          left + u * (i + (1 - _dot) / 2),
          dotTop,
          u * _dot,
          u * _dot,
        ),
      Rect.fromCenter(
        center: Offset(last, dotTop + u * _dot / 2),
        width: u * _wild,
        height: u * _wild,
      ),
    ];
    _fan = Offset(last, chipTop + u * _chip / 2);

    // The words over the foot of the avatar go on beside it, as far as the points.
    finished = Rect.fromLTRB(
      avatar.left,
      avatar.bottom - u * 0.66,
      points.left - u * 0.3,
      avatar.bottom,
    );
    place = Rect.fromLTRB(
      avatar.left + avatar.width * 0.12,
      avatar.bottom - u * 0.74,
      avatar.right - avatar.width * 0.12,
      avatar.bottom,
    );
    first = Rect.fromLTWH(avatar.left, avatar.top, u * 0.92, u * 0.56);
  }

  /// How wide and how high a panel is at the least, in units.
  static const double across = 2 * _pad + _columns;
  static const double deep =
      2 * _pad + _avatar + _underLine + _chip + _betweenRows + _dot;

  // Sizes in units.
  static const double _pad = 0.2;
  static const double _columns = 6;

  /// The line at the top is as high as the avatar.
  static const double _avatar = 2.12;
  static const double _name = 0.77;
  static const double _points = 1.26;
  static const double _underLine = 0.14;

  static const double _chip = 1.12;
  static const double _chipWidth = 0.9;
  static const double _betweenRows = 0.12;
  static const double _dot = 0.92;

  /// The wild tokens are a little larger than the others.
  static const double _wild = 1;

  /// A reserved card in the fan is as high as this. Each is at the most so much further
  /// along than the one before it, as a share of its width, and turned this much further,
  /// in radians; and those at the ends are a little lower than the middle. All of them
  /// have to do with a width of so much.
  static const double _fanned = 1.02;
  static const double _fanStep = 0.7;
  static const double _fanTurn = 0.16;
  static const double _fanDrop = 0.03;
  static const double _fanWidth = 1.12;

  /// How far a reserved card that can be afforded sticks up out of the fan,
  /// as a share of its height.
  static const double reservedRise = 0.13;

  final Size size;

  /// The width of a column.
  final double unit;

  /// The avatar of whose hand it is, and beside it their name.
  late final Rect avatar;
  late final Rect name;

  /// Over the foot of the avatar: where it says that the player has had their last
  /// turn.
  late final Rect finished;

  /// There too, and larger, for it has less to say: which place the player is
  /// in when the game is over.
  late final Rect place;

  /// At the top left of the avatar: where it says that the player went first.
  late final Rect first;

  /// The tile with the points, under the name.
  late final Rect points;

  /// The cards owned that give each resource.
  late final List<Rect> bonuses;

  /// The tokens held of each kind, the wild ones last.
  late final List<Rect> tokens;

  /// The middle of the reserved cards.
  late final Offset _fan;

  /// Where number [index] of [count] reserved cards is, and how far it is
  /// turned. They are in a small fan if there is more than one.
  ({Rect spot, double tilt}) reserved(int index, int count) {
    final height = unit * _fanned;
    final width = height * cardShape;
    final from = index - (count - 1) / 2;
    final step = count < 2
        ? 0.0
        : min(width * _fanStep, (unit * _fanWidth - width) / (count - 1) + 1);
    return (
      spot: Rect.fromCenter(
        center: _fan + Offset(from * step, from * from * height * _fanDrop),
        width: width,
        height: height,
      ),
      tilt: from * _fanTurn,
    );
  }
}
