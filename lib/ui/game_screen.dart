import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import '../platform/immersive.dart';
import 'air_shades.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'clusters.dart';
import 'controls.dart';
import 'draw_pile.dart';
import 'final_round.dart';
import 'game_controller.dart';
import 'looks/look.dart';
import 'motion.dart';
import 'over_table.dart';
import 'pictured.dart';
import 'piece_layer.dart';
import 'pieces.dart';
import 'player_panel.dart';
import 'posture.dart';
import 'sheets.dart';
import 'solids.dart';
import 'staging_area.dart';
import 'table_surface.dart';

/// The game itself, on one screen that never scrolls: the table, seen from
/// above and a little to the front, every player's hand, and the staging
/// area with its buttons.
///
/// On the table are the draw piles, the market, the patrons and the supply of
/// tokens, drawn as the things they are. The hands are panels of symbols and
/// numbers. A move is made in two steps: tapping tokens in the supply, a
/// card in the market or a deck moves it off the table to the staging area,
/// by the hands, and then a button makes the move. Their
/// own reserved cards the player gets out of their hand first, by tapping
/// them there: they are then held up over the table, to look at and to
/// choose from. When the game is over, everyone's reserved cards can be
/// looked at like that, and so can the cards still in a deck.
///
/// Whenever the game or the staging area changes, [Motion] sends the pieces
/// that have changed place on their way. What can be tapped, and what is
/// announced to screen readers, follows the game at once and does not wait
/// for the pieces.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.controller,
    required this.avatars,
    required this.immersive,
    required this.onLeave,
  });

  /// The game to show. A new game needs a new screen: give it a key that
  /// tells the games apart.
  final GameController controller;

  /// Which of the avatars each player goes by, in the order of the players.
  final List<int> avatars;
  final Immersive immersive;

  /// Goes back to the set-up screen, leaving the game for good.
  final VoidCallback onLeave;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  bool _menuOpen = false;

  /// Whether the looks there are to choose from are on show.
  bool _looksOpen = false;

  /// Whether the players have come back to the table after they were told
  /// that the game is over. If it is gone on with, by taking the last move
  /// back, they are told again when it ends.
  bool _lookingBack = false;

  // Nothing sets off before there is a layout.
  late final Motion _motion = Motion(
    (type, from, to) => _layout?.wayBetween(type, from, to) ?? 0,
  );
  late final Ticker _ticker;

  /// What the motion's clock said when the ticker last stopped. The ticker
  /// counts from nothing each time it starts.
  Duration _clock = Duration.zero;

  BoardLayout? _layout;
  Object? _laidOutFor;

  GameController get _game => widget.controller;
  Rules get _rules => _game.rules;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _game.addListener(_arrange);
    _game.offDeck.addListener(_slide);
    // A game that is only just set up has its market dealt.
    _arrange();
  }

  @override
  void dispose() {
    _game.removeListener(_arrange);
    _game.offDeck.removeListener(_slide);
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  /// Sends the pieces to their new places, and keeps the clock running for
  /// as long as any of them is on its way.
  void _arrange() {
    if (!_game.state.isOver) _lookingBack = false;
    _motion.show(Arrangement.of(_game));
    if (_motion.isMoving && !_ticker.isActive) _ticker.start();
  }

  /// Keeps the cards off a deck under the finger that moves them.
  void _slide() => _motion.slide(Arrangement.of(_game));

  void _tick(Duration elapsed) {
    _motion.advance(_clock + elapsed);
    if (!_motion.isMoving) {
      _ticker.stop();
      _clock = _motion.now;
    }
  }

  /// The layout for the part of the screen that can be used, with the [middle] of all of it
  /// counted from the left of that part.
  BoardLayout _layoutFor(Size size, double middle, GameState state) {
    // Besides the scores and the menu there may be one for full screen.
    final cornerCount = widget.immersive.offersFullScreen ? 3 : 2;
    // Vessels take more room than chips, the more the higher they are.
    final look = lookOf(context);
    final coloured = look.statureOf(Resource.white);
    final wild = look.statureOf(null);
    final wildFooting = look.wildFooting;
    final layout = _layout;
    final laidOutFor = (
      (size, middle, cornerCount),
      (coloured, wild, wildFooting),
    );
    if (layout != null && _laidOutFor == laidOutFor) return layout;
    _laidOutFor = laidOutFor;
    final setup = _rules.data.setupFor(state.players.length);
    return _layout = BoardLayout(
      size,
      playerCount: state.players.length,
      patronCount: setup.patrons,
      cornerCount: cornerCount,
      middle: middle,
      clusters: coloured == null || wild == null
          ? Clusters.piles(setup)
          : Clusters.ways(
              setup,
              coloured: coloured,
              wild: wild,
              wildFooting: wildFooting,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // What is kept clear at the edges, as for the notch of a phone.
    final edges = MediaQuery.paddingOf(context);
    return Backdrop(
      inGame: true,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_game, widget.immersive]),
          builder: (context, _) => LayoutBuilder(
            builder: (context, constraints) {
              final state = _game.state;
              final layout = _layoutFor(
                constraints.biggest,
                (constraints.maxWidth + edges.right - edges.left) / 2,
                state,
              );
              // From the bottom upwards: the table, the places on it that can
              // be tapped, and what goes by where the pieces are at the moment.
              // Only that is built again when one of them sets off or arrives.
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: TableSurface(
                      layout: layout,
                      screen: edges.inflateRect(
                        Offset.zero & constraints.biggest,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    // Everything in here lies flat on the table, and is
                    // seen, and tapped, through the camera.
                    child: Transform(
                      transform: layout.camera.matrix,
                      child: _Places(children: _places(state, layout)),
                    ),
                  ),
                  ..._cornerButtons(layout),
                  // There is much in it that remembers something from one
                  // moment to the next. How many buttons come before it can
                  // change, and without a key of its own all of that would
                  // begin afresh when it does.
                  Positioned.fill(
                    key: const ValueKey('over the places'),
                    child: ListenableBuilder(
                      listenable: _motion,
                      builder: (context, _) => _overPlaces(state, layout),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// All that lies over the places that can be tapped.
  ///
  /// From the bottom upwards, that is the pieces that are at rest on the table, those
  /// that lie flat before those that stand up. What the pieces on their way throw a
  /// shadow on is all of that, so the shadows come right after what they fall on. Then
  /// there is the staging area with what lies in it, and for a moment the news that
  /// the final round has begun. All of that is dimmed while there is something
  /// to look at over the table, which comes next, but the hands are not. Then
  /// the pieces on their way, and over everything a sheet if there is one. The
  /// hands and the buttons are flat on the screen, and not over the table.
  Widget _overPlaces(GameState state, BoardLayout layout) {
    final arrangement = Arrangement.of(_game);
    // How many cards there are in each draw pile: one on its way back is not there
    // until it lands. A pile that is looked through is open for as long as any of its
    // cards are off it, and is not dimmed with the table then.
    final decks = [
      for (var tier = 1; tier <= tierCount; tier++)
        (
          cards: arrangement.deckHeight(tier) - _motion.returningToDeck(tier),
          isOpen:
              tier == _game.showingDeck || _motion.returningToDeck(tier) > 0,
        ),
    ];
    // The far ones first, so that each hides what is behind it.
    List<Widget> piles({required bool open}) => [
      for (var tier = tierCount; tier >= 1; tier--)
        if (decks[tier - 1] case (:final cards, :final isOpen)
            when isOpen == open)
          Positioned.fill(
            key: ValueKey(('deck', tier)),
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: DrawPile(layout: layout, tier: tier, cards: cards),
              ),
            ),
          ),
    ];
    List<Widget> cardCounts({required bool open}) => [
      for (final (i, (:cards, :isOpen)) in decks.indexed)
        if (cards > 0 && isOpen == open)
          _label(
            key: ValueKey(('cards', i + 1)),
            layout.deckCountAt(i + 1),
            of: (i + 1, cards),
            () => CountBadge.ofDeck(cards, tier: i + 1),
          ),
    ];
    PieceLayer pieces(PieceGroup group) => PieceLayer(
      motion: _motion,
      layout: layout,
      data: _rules.data,
      group: group,
    );
    AirShades shades({required bool onTops}) => AirShades(
      motion: _motion,
      layout: layout,
      decks: [for (final (:cards, :isOpen) in decks) isOpen ? null : cards],
      onTops: onTops,
    );
    return Stack(
      children: [
        Positioned.fill(child: pieces(PieceGroup.onTable)),
        Positioned.fill(child: shades(onTops: false)),
        Positioned.fill(child: Stack(children: piles(open: false))),
        Positioned.fill(child: pieces(PieceGroup.supply)),
        Positioned.fill(child: shades(onTops: true)),
        Positioned.fill(
          child: Stack(
            children: [..._tokenCounts(layout), ...cardCounts(open: false)],
          ),
        ),
        Positioned.fill(
          // The scores are laid out over it, and would hide no more than parts of it.
          child: AnimatedOpacity(
            opacity: _game.showingScores ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: StagingArea(
              game: _game,
              layout: layout,
              atRest: !_motion.isResolving,
              mover: _mover(state),
            ),
          ),
        ),
        Positioned.fill(child: pieces(PieceGroup.staged)),
        Positioned.fromRect(
          rect: layout.view,
          child: FinalRoundNotice(state: state, atRest: !_motion.isResolving),
        ),
        Positioned.fill(
          child: OverTable(game: _game, layout: layout),
        ),
        ..._hands(state, layout, arrangement),
        Positioned.fill(
          child: Stack(
            children: [...piles(open: true), ...cardCounts(open: true)],
          ),
        ),
        Positioned.fill(child: pieces(PieceGroup.onShow)),
        Positioned.fill(child: pieces(PieceGroup.moving)),
        ?_sheet(state),
      ],
    );
  }

  /// The player marked as the one to move, if anyone is. The mark stays on
  /// whoever made the last move until it has been carried out on the table,
  /// and when the game is over there is nobody left to mark.
  int? _mover(GameState state) =>
      state.isOver && !_motion.isResolving ? null : _motion.turn;

  /// The places on the table that can be tapped or are announced, where
  /// they are on the table. The pieces themselves are drawn over them and
  /// let taps through.
  List<Widget> _places(GameState state, BoardLayout layout) {
    const nothing = SizedBox.expand();
    final look = lookOf(context);
    final data = _rules.data;
    final arrangement = Arrangement.of(_game);
    final acting = _game.canStage;
    final picked = _game.picked;
    final line = arrangement.patronLine;
    // What stands up is seen beside its place, and may be seen over something else. So what
    // is tapped is not always as simple as a box. Those that have been picked are still
    // counted here: a second tap in the same place takes nothing of what is behind them.
    final reaches = layout.reaches([
      for (var kind = 0; kind < tokenKinds; kind++)
        tokensOfKind(state.supply, kind),
    ], (kind) => look.tokenShade(resourceOf(kind)).corners);
    final deckReaches = layout.deckReaches([
      for (final deck in state.decks) deck.length,
    ]);
    Widget within(Path reach, {required Tappable child}) {
      final box = reach.getBounds();
      return Positioned.fromRect(
        rect: box,
        child: ClipPath(
          clipper: _Reach(reach.shift(-box.topLeft)),
          clipBehavior: Clip.none,
          child: child,
        ),
      );
    }

    return [
      for (var tier = 1; tier <= tierCount; tier++) ...[
        within(
          deckReaches[tier - 1],
          child: Tappable(
            label:
                'Tier $tier deck, '
                '${state.decks[tier - 1].length} cards left',
            onTap: _game.canShowDeck(tier)
                ? () => _game.showDeck(tier, cards: layout.deckRow)
                : acting && state.decks[tier - 1].isNotEmpty
                ? () => _game.stage(StagedFromDeck(tier))
                : null,
            child: nothing,
          ),
        ),
        for (var slot = 0; slot < marketSize; slot++)
          if (state.market[tier - 1][slot] case final id?
              when id != arrangement.stagedCard)
            Positioned.fromRect(
              rect: layout.cards[tier - 1][slot],
              child: Tappable(
                label: 'Market: ${describeCard(data.card(id), look)}',
                onTap: acting
                    ? () => _game.stage(StagedFromMarket(tier, slot))
                    : null,
                child: nothing,
              ),
            ),
      ],

      for (final id in state.patrons)
        Positioned.fromRect(
          rect: layout.patrons[line.indexOf(id)],
          child: Tappable(
            label:
                '${capitalised(look.patronWord)}: '
                '${describePatron(data.patron(id), look)}',
            child: nothing,
          ),
        ),

      for (final r in Resource.values)
        within(
          reaches[r.index],
          child: Tappable(
            label:
                'Supply: ${state.supply.colours[r]} ${look.wordFor(r)}'
                '${picked[r] > 0 ? ', ${picked[r]} picked' : ''}',
            // Nothing happens when no more can be picked from it. What has
            // been picked is put back in the staging area, not here.
            onTap: _game.canPick(r) ? () => _game.pick(r) : null,
            child: nothing,
          ),
        ),
      within(
        reaches[wildKind],
        child: Tappable(
          label:
              'Supply: ${state.supply.wild} wild'
              '${_game.stagesWild ? ', 1 picked' : ''}',
          child: nothing,
        ),
      ),
    ];
  }

  /// The buttons in the far right corner of the view: the scores, the menu,
  /// and to the right of them the one for full screen, for as long as that is
  /// on offer.
  ///
  /// Each can be hit beyond where it is drawn as well
  /// ([BoardLayout.reachOfCorner]).
  ///
  /// Holding the one for the menu down leads to the looks there are. That is
  /// a back door: nothing in the game says so.
  List<Widget> _cornerButtons(BoardLayout layout) {
    final buttons = [
      (
        label: 'Scores',
        icon: Icons.emoji_events,
        onTap: _game.showScores,
        onLongPress: null,
      ),
      (
        label: 'Menu',
        icon: Icons.settings,
        onTap: () => setState(() {
          _menuOpen = true;
          _game.clearStage();
        }),
        onLongPress: () => setState(() => _looksOpen = true),
      ),
      if (widget.immersive.offersFullScreen)
        (
          label: 'Full screen',
          icon: Icons.fullscreen,
          onTap: widget.immersive.enter,
          onLongPress: null,
        ),
    ];
    return [
      for (final (i, button) in buttons.indexed)
        _cornerButton(
          label: button.label,
          drawn: layout.corner[i],
          hit: layout.reachOfCorner(i),
          onTap: button.onTap,
          onLongPress: button.onLongPress,
          child: _cornerIcon(button.icon),
        ),
    ];
  }

  /// One of those buttons: [drawn] in one place, and [hit] anywhere in a
  /// larger one around it.
  Widget _cornerButton({
    required String label,
    required Rect drawn,
    required Rect hit,
    required VoidCallback onTap,
    required VoidCallback? onLongPress,
    required Widget child,
  }) {
    return Positioned.fromRect(
      rect: hit,
      child: Tappable(
        label: label,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            max(0, drawn.left - hit.left),
            max(0, drawn.top - hit.top),
            max(0, hit.right - drawn.right),
            max(0, hit.bottom - drawn.bottom),
          ),
          child: Drawn(
            (look, canvas, size) => look.cornerButton(canvas, size),
            child: Center(
              child: Padding(
                // With room for a line round it.
                padding: const EdgeInsets.all(3.5),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The symbol on such a button, as large as the button has room for.
  Widget _cornerIcon(IconData icon) => LayoutBuilder(
    builder: (context, constraints) => Icon(
      icon,
      size: min(constraints.maxHeight * 0.72, constraints.maxWidth * 0.9),
      color: lookOf(context).cornerInk,
    ),
  );

  List<Widget> _hands(
    GameState state,
    BoardLayout layout,
    Arrangement arrangement,
  ) {
    final stagedSlot = switch (_game.stagedCard) {
      StagedFromReserve(:final index) => index,
      _ => null,
    };
    // The player to move taps their hand to get their reserved cards out, and
    // when the game is over any hand can be tapped for that. Whatever is out
    // is put back by a tap on any hand, so that a second tap where the first
    // one was is sure to do it.
    VoidCallback? tap(int player) => _game.isLooking
        ? _game.putAway
        : _game.canShowReserved(player)
        ? () => _game.showReserved(player)
        : null;
    Widget hand(int i, HandView view) => Lasting(
      // Including what a tap on it does.
      of: (
        (i, layout, state, view),
        (stagedSlot, _game.reservedOf, _game.isLooking),
        _game.canShowReserved(i),
      ),
      builder: () => Pictured(
        // What marks a hand can go a little beyond it.
        region: (Offset.zero & layout.panels[i].size).inflate(12),
        child: PlayerPanel(
          rules: _rules,
          state: state,
          index: i,
          avatar: widget.avatars[i],
          layout: layout.hand,
          view: view,
          stagedSlot: i == state.current ? stagedSlot : null,
          showing: i == _game.reservedOf,
          onTap: tap(i),
        ),
      ),
    );
    return [
      for (var i = 0; i < state.players.length; i++)
        Positioned.fromRect(
          rect: layout.panels[i],
          child: hand(i, _handView(state, arrangement, i)),
        ),
    ];
  }

  /// What the panel of [player] shows: the hand as it is in the game, less
  /// whatever is still on its way there, and with the tokens that have been
  /// paid but have not set off yet.
  HandView _handView(GameState state, Arrangement arrangement, int player) {
    final data = _rules.data;
    final hand = state.players[player];
    int tokens(int kind) {
      final spot = HeldTokens(player, kind);
      return max(
        0,
        tokensOfKind(hand.tokens, kind) -
            _motion.arriving(spot) +
            _motion.settingOff(spot),
      );
    }

    final bonuses = _rules.bonuses(hand);
    var points = _rules.points(hand);
    for (final sprite in _motion.arrivingFor(player)) {
      if (sprite.type == PieceType.card && sprite.to is HeldCards) {
        points -= data.card(sprite.id).points;
      } else if (sprite.type == PieceType.patron) {
        points -= data.patron(sprite.id).points;
      }
    }
    return HandView(
      marked: player == _mover(state),
      // The move that begins the final round is the last of everyone before
      // the player who makes it too. Nothing is said of that until it has
      // been carried out.
      finished:
          player != _mover(state) &&
          state.hasFinished(player) &&
          !(_motion.isResolving && _game.lastTurnBeganFinalRound),
      place: state.isOver && !_motion.isResolving
          ? _rules.places(state)[player]
          : null,
      tokens: Tokens(
        Counts([for (final r in Resource.values) tokens(r.index)]),
        tokens(wildKind),
      ),
      bonuses: Counts([
        for (final r in Resource.values)
          max(0, bonuses[r] - _motion.arriving(HeldCards(player, r))),
      ]),
      points: points,
      reserved: [
        for (final id in arrangement.fanOf(player))
          (
            id: id,
            landed: !_motion
                .arrivingFor(player)
                .any(
                  (sprite) => sprite.type == PieceType.card && sprite.id == id,
                ),
          ),
      ],
    );
  }

  /// The numbers of the tokens in the supply: how many there are of each kind. They are
  /// labels, not part of the table: each stands upright on its pile, or by its stack,
  /// where it has the colour of that. On a pile there is none when that is empty. By a
  /// stack it then says so, as nothing else shows what belongs there.
  List<Widget> _tokenCounts(BoardLayout layout) {
    final byStacks = !layout.clusters.piled;
    return [
      for (var kind = 0; kind < tokenKinds; kind++)
        if (_motion.lyingInPile(kind) case final count
            when byStacks || count > 0)
          _label(
            layout.countAt(kind, count),
            of: (kind, count, byStacks),
            () =>
                CountBadge(count, resource: resourceOf(kind), filled: byStacks),
          ),
    ];
  }

  /// A label with a number at some [place] on the screen. It is made again only when its
  /// size changes or anything that it is made [of].
  Widget _label(
    Rect place,
    CountBadge Function() badge, {
    Key? key,
    required Object of,
  }) => Positioned.fromRect(
    key: key,
    rect: place,
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: Lasting(
          of: (of, place.size),
          builder: () => Pictured(child: badge()),
        ),
      ),
    ),
  );

  /// The sheet on top of the board, if any. What the rules are waiting for
  /// comes first, once the last move has been carried out on the table;
  /// otherwise it is what the cog has brought up: the looks, or the menu.
  ///
  /// The cog can be used while that move is still being carried out. What the
  /// rules are waiting for then takes the place of what it brought up, and
  /// for good. Were that only hidden, it would be there again once the
  /// players have answered, as if somebody had asked for it.
  Widget? _sheet(GameState state) {
    final called = _motion.isResolving ? null : _calledFor(state);
    if (called != null) {
      // Neither is on show, so nothing has to be built again for this.
      _menuOpen = false;
      _looksOpen = false;
      return called;
    }
    if (_looksOpen) {
      return LooksSheet(
        data: _rules.data,
        onClose: () => setState(() => _looksOpen = false),
      );
    }
    if (!_menuOpen) return null;
    void close() => setState(() => _menuOpen = false);
    return MenuSheet(
      over: state.isOver,
      // The menu goes, so that the pieces can be seen going back.
      onUndo: _game.canUndo
          ? () {
              close();
              _game.undo();
            }
          : null,
      onLeave: widget.onLeave,
      onClose: close,
    );
  }

  /// The sheet for what the rules are waiting for, if that is something to
  /// be answered on one: which patron to take, or that the game is over,
  /// until the players have come back to the table from that.
  Widget? _calledFor(GameState state) {
    switch (state.phase) {
      case Phase.gameOver:
        if (_lookingBack) return null;
        return GameOverSheet(
          winners: [
            for (final i in _rules.winners(state)) state.players[i].name,
          ],
          players: state.players.length,
          onExit: widget.onLeave,
          onBack: () => setState(() => _lookingBack = true),
        );
      case Phase.choosePatron:
        return ChoosePatronSheet(
          player: state.currentPlayer,
          patrons: [
            for (final id in _rules.qualifyingPatrons(state))
              _rules.data.patron(id),
          ],
          onConfirm: (id) => _game.play(ChoosePatron(id)),
        );
      case Phase.action || Phase.returnTokens:
        return null;
    }
  }
}

/// A stack in which everything can be hit where it is, also beyond the edges of the stack.
/// What stands up is seen beyond those of the table, and so are the numbers beside that.
class _Places extends Stack {
  const _Places({required super.children}) : super(clipBehavior: Clip.none);

  @override
  RenderStack createRenderObject(BuildContext context) => _RenderPlaces(
    textDirection: Directionality.maybeOf(context),
    clipBehavior: clipBehavior,
  );
}

class _RenderPlaces extends RenderStack {
  _RenderPlaces({super.textDirection, super.clipBehavior});

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);
}

/// What of a widget can be hit: all that is in the [path], and nothing else.
class _Reach extends CustomClipper<Path> {
  const _Reach(this.path);

  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(_Reach old) => old.path != path;
}
