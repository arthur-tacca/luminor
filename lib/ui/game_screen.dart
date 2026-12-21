import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import '../platform/immersive.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'game_controller.dart';
import 'motion.dart';
import 'palette.dart';
import 'piece_layer.dart';
import 'pieces.dart';
import 'player_panel.dart';
import 'sheets.dart';
import 'solids.dart';
import 'staging_area.dart';
import 'table_surface.dart';

/// The game itself, on one screen that never scrolls: the table, seen from
/// above and a little to the front, every player's hand, and the staging
/// area.
///
/// On the table lie the decks, the market, the patrons and the supply of
/// tokens, drawn as the things they are. The hands are panels of symbols and
/// numbers. A move is made in two steps: tapping tokens in the supply, a
/// card in the market, a deck or one of the player's own reserved cards
/// moves it off the table to the staging area; a button there makes the
/// move.
///
/// Whenever the game or the staging area changes, [Motion] sends the pieces
/// that have changed place on their way. What can be tapped, and what is
/// announced to screen readers, follows the game at once and does not wait
/// for the pieces.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.controller,
    required this.immersive,
    required this.onPlayAgain,
    required this.onLeave,
    this.staging = StagingStyle.beside,
    this.onStaging,
  });

  /// The game to show. A new game needs a new screen: give it a key that
  /// tells the games apart.
  final GameController controller;
  final Immersive immersive;

  /// Starts another game with the same players.
  final VoidCallback onPlayAgain;

  /// Goes back to the set-up screen, abandoning the game.
  final VoidCallback onLeave;

  /// Where a move is put together, and what to call when the players choose
  /// another way from the menu. More than one is being tried out.
  final StagingStyle staging;
  final void Function(StagingStyle style)? onStaging;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  bool _menuOpen = false;

  final Motion _motion = Motion();
  late final Ticker _ticker;

  /// What the motion's clock said when the ticker last stopped. The ticker
  /// counts from nothing each time it starts.
  Duration _clock = Duration.zero;

  BoardLayout? _layout;
  Size? _laidOutFor;
  StagingStyle? _laidOutAs;

  GameController get _game => widget.controller;
  Rules get _rules => _game.rules;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _game.addListener(_arrange);
    // A game that is only just set up has its market dealt.
    _arrange();
  }

  @override
  void dispose() {
    _game.removeListener(_arrange);
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  /// Sends the pieces to their new places, and keeps the clock running for
  /// as long as any of them is on its way.
  void _arrange() {
    _motion.show(Arrangement.of(_game));
    if (_motion.isMoving && !_ticker.isActive) _ticker.start();
  }

  void _tick(Duration elapsed) {
    _motion.advance(_clock + elapsed);
    if (!_motion.isMoving) {
      _ticker.stop();
      _clock = _motion.now;
    }
  }

  BoardLayout _layoutFor(Size size, GameState state) {
    final layout = _layout;
    if (layout != null && _laidOutFor == size && _laidOutAs == widget.staging) {
      return layout;
    }
    _laidOutFor = size;
    _laidOutAs = widget.staging;
    return _layout = BoardLayout(
      size,
      playerCount: state.players.length,
      patronCount: _rules.data.setupFor(state.players.length).patrons,
      staging: widget.staging,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: tableShadeColour,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_game, widget.immersive, _motion]),
          builder: (context, _) => LayoutBuilder(
            builder: (context, constraints) {
              final state = _game.state;
              final layout = _layoutFor(constraints.biggest, state);
              final arrangement = Arrangement.of(_game);
              PieceLayer pieces(PieceGroup group) => PieceLayer(
                motion: _motion,
                layout: layout,
                data: _rules.data,
                group: group,
              );
              // From the table upwards: the cloth, the places on it that
              // can be tapped, and the pieces that lie still there; then
              // the staging area with what lies in it, which may be held
              // over the edge of the table; then the pieces on their way,
              // and over everything a sheet if there is one. The hands and
              // the menu button are flat on the screen, beside the table.
              return Stack(
                children: [
                  Positioned.fill(child: TableSurface(layout: layout)),
                  Positioned(
                    left: 0,
                    top: 0,
                    width: layout.table.width,
                    height: layout.table.height,
                    // Everything in here lies flat on the table, and is
                    // seen, and tapped, through the camera.
                    child: Transform(
                      transform: layout.camera.matrix,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: _places(state, layout, arrangement),
                      ),
                    ),
                  ),
                  ..._hands(state, layout, arrangement),
                  ..._cornerButtons(state, layout, constraints.biggest),
                  Positioned.fill(child: _decks(layout, arrangement)),
                  Positioned.fill(child: pieces(PieceGroup.onTable)),
                  ..._counts(layout),
                  Positioned.fill(
                    child: StagingArea(
                      game: _game,
                      layout: layout,
                      mover: _mover(state),
                      atRest: !_motion.isMoving,
                    ),
                  ),
                  Positioned.fill(child: pieces(PieceGroup.offTable)),
                  Positioned.fill(child: pieces(PieceGroup.moving)),
                  ?_sheet(state),
                ],
              );
            },
          ),
        ),
      ),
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
  List<Widget> _places(
    GameState state,
    BoardLayout layout,
    Arrangement arrangement,
  ) {
    const nothing = SizedBox.expand();
    final data = _rules.data;
    final acting = state.phase == Phase.action;
    final picked = _game.picked;
    final line = arrangement.patronLine;
    // A pile is tapped where it is seen, and a high one is seen some way
    // beyond where it stands.
    Rect pile(int kind) => Rect.fromLTRB(
      layout.piles[kind].left,
      layout.piles[kind].top - layout.token * 0.25,
      layout.piles[kind].right,
      layout.piles[kind].bottom,
    );

    return [
      for (var tier = 1; tier <= tierCount; tier++) ...[
        Positioned.fromRect(
          rect: layout.decks[tier - 1],
          child: Tappable(
            label:
                'Tier $tier deck, '
                '${state.decks[tier - 1].length} cards left',
            onTap: acting && state.decks[tier - 1].isNotEmpty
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
                label: 'Market: ${describeCard(data.card(id))}',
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
            label: 'Patron: ${describePatron(data.patron(id))}',
            child: nothing,
          ),
        ),

      for (final r in Resource.values)
        Positioned.fromRect(
          rect: pile(r.index),
          child: Tappable(
            label:
                'Supply: ${state.supply.colours[r]} ${r.name}'
                '${picked[r] > 0 ? ', ${picked[r]} picked' : ''}',
            onTap: acting ? () => _game.tapPile(r) : null,
            child: nothing,
          ),
        ),
      Positioned.fromRect(
        rect: pile(wildKind),
        child: Tappable(
          label: 'Supply: ${state.supply.wild} wild',
          child: nothing,
        ),
      ),
    ];
  }

  /// The buttons in the far right corner of the view: the menu, and to the
  /// right of it the one for full screen, for as long as that is on offer.
  /// Without that one the menu has the corner to itself; with it, each has
  /// half.
  ///
  /// Each can be hit anywhere from where it is drawn out to the edge of the
  /// screen.
  List<Widget> _cornerButtons(
    GameState state,
    BoardLayout layout,
    Size screen,
  ) {
    final corner = layout.menu;
    final shared = widget.immersive.offersFullScreen;
    final half = max(0.0, (corner.width - layout.gap) / 2);
    final menu = shared
        ? Rect.fromLTWH(corner.left, corner.top, half, corner.height)
        : corner;
    final fullScreen = Rect.fromLTWH(
      corner.right - half,
      corner.top,
      half,
      corner.height,
    );
    // Where the one stops being hit and the other starts.
    final between = corner.center.dx;
    return [
      _cornerButton(
        label: state.finalRound ? 'Menu. Final round' : 'Menu',
        drawn: menu,
        hit: Rect.fromLTRB(
          menu.left,
          0,
          shared ? between : screen.width,
          menu.bottom,
        ),
        line: state.finalRound ? accentColour : cardLineColour,
        onTap: () => setState(() {
          _menuOpen = true;
          _game.clearStage();
        }),
        child: state.finalRound
            ? _finalRound(stacked: shared)
            : _cornerIcon(Icons.settings),
      ),
      if (shared)
        _cornerButton(
          label: 'Full screen',
          drawn: fullScreen,
          hit: Rect.fromLTRB(between, 0, screen.width, fullScreen.bottom),
          line: cardLineColour,
          onTap: widget.immersive.enter,
          child: _cornerIcon(Icons.fullscreen),
        ),
    ];
  }

  /// One of those buttons: [drawn] in one place, and [hit] anywhere in a
  /// larger one around it.
  Widget _cornerButton({
    required String label,
    required Rect drawn,
    required Rect hit,
    required Color line,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Positioned.fromRect(
      rect: hit,
      child: Tappable(
        label: label,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            max(0, drawn.left - hit.left),
            max(0, drawn.top - hit.top),
            max(0, hit.right - drawn.right),
            0,
          ),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: tableShadeColour,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: line, width: 1.5),
            ),
            child: child,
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
      color: dimTextColour,
    ),
  );

  /// What the menu button says in the final round, in place of its cog. With
  /// the button for full screen beside it there is only room for the two
  /// words [stacked], one over the other.
  Widget _finalRound({required bool stacked}) => stacked
      ? const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Final\nround',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.1,
              color: accentColour,
              fontWeight: FontWeight.w700,
            ),
          ),
        )
      : const FitText(
          'Final round',
          size: 13,
          colour: accentColour,
          bold: true,
        );

  List<Widget> _hands(
    GameState state,
    BoardLayout layout,
    Arrangement arrangement,
  ) {
    final staged = _game.stagedCard;
    return [
      for (var i = 0; i < state.players.length; i++)
        Positioned.fromRect(
          rect: layout.panels[i],
          child: PlayerPanel(
            rules: _rules,
            state: state,
            index: i,
            layout: layout.hand,
            view: _handView(state, arrangement, i),
            revealed: i == state.current && _game.revealing,
            stagedSlot: i == state.current && staged is StagedFromReserve
                ? staged.index
                : null,
            onReservedTap: state.phase == Phase.action
                ? (slot) => _game.stage(StagedFromReserve(slot))
                : null,
            onReveal: _game.reveal,
          ),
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
    var patrons = hand.patrons.length;
    for (final sprite in _motion.arrivingFor(player)) {
      if (sprite.type == PieceType.card && sprite.to is HeldCards) {
        points -= data.card(sprite.id).points;
      } else if (sprite.type == PieceType.patron) {
        points -= data.patron(sprite.id).points;
        patrons--;
      }
    }
    return HandView(
      marked: player == _mover(state),
      tokens: Tokens(
        Counts([for (final r in Resource.values) tokens(r.index)]),
        tokens(wildKind),
      ),
      bonuses: Counts([
        for (final r in Resource.values)
          max(0, bonuses[r] - _motion.arriving(HeldCards(player, r))),
      ]),
      points: points,
      patrons: patrons,
      reserved: [
        for (var slot = 0; slot < reserveLimit; slot++)
          slot < hand.reserved.length &&
                  hand.reserved[slot] != arrangement.stagedCard &&
                  _motion.arriving(HeldReserved(player, slot)) == 0
              ? hand.reserved[slot]
              : null,
      ],
    );
  }

  /// The decks: each a pile as high as the cards in it. A card on its way
  /// back to its deck is not in the pile until it lands. The far ones are
  /// drawn first, so that a high pile hides what is behind it.
  Widget _decks(BoardLayout layout, Arrangement arrangement) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var tier = tierCount; tier >= 1; tier--)
              if (arrangement.deckHeight(tier) - _motion.returningToDeck(tier)
                  case final height when height > 0)
                ...standing(
                  key: ('deck', tier),
                  camera: layout.camera,
                  pose: Pose(layout.decks[tier - 1].center),
                  size: layout.card,
                  thickness: layout.deckThickness(height),
                  round: false,
                  roundness: CardPiece.roundness,
                  child: DeckPile(
                    tier: tier,
                    thickness: layout.deckThickness(height),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  /// The numbers on the supply piles: how many tokens lie in each, unless
  /// it is empty. They are labels, not part of the table: each stands
  /// upright at the far left of the top of its pile.
  List<Widget> _counts(BoardLayout layout) {
    final camera = layout.camera;
    return [
      for (var kind = 0; kind < tokenKinds; kind++)
        if (_motion.lyingInPile(kind) case final count when count > 0)
          () {
            final top = layout.pileToken(kind, count - 1);
            final height = count * layout.tokenThickness;
            final corner = top.center - Offset(0.33, 0.33) * top.width;
            final size = max(
              13.0,
              top.width * camera.scaleAt(corner, height) * 0.42,
            );
            return Positioned.fromRect(
              rect: Rect.fromCenter(
                center: camera.project(corner, height),
                width: size,
                height: size,
              ),
              child: IgnorePointer(
                child: ExcludeSemantics(child: CountBadge(count)),
              ),
            );
          }(),
    ];
  }

  /// The sheet on top of the board, if any. What the rules are waiting for
  /// comes first, once the last move has been carried out on the table;
  /// otherwise it is the menu, when open.
  Widget? _sheet(GameState state) {
    final player = state.currentPlayer;
    if (!_motion.isResolving) {
      switch (state.phase) {
        case Phase.gameOver:
          return GameOverSheet(
            rules: _rules,
            state: state,
            onPlayAgain: widget.onPlayAgain,
            onLeave: widget.onLeave,
          );
        case Phase.returnTokens:
          return ReturnTokensSheet(
            // A fresh sheet for each time tokens have to be handed back.
            key: ValueKey('return-${state.current}-${player.tokens}'),
            player: player,
            count: _rules.excessTokens(state),
            onConfirm: (tokens) => _game.play(ReturnTokens(tokens)),
          );
        case Phase.choosePatron:
          return ChoosePatronSheet(
            player: player,
            patrons: [
              for (final id in _rules.qualifyingPatrons(state))
                _rules.data.patron(id),
            ],
            onConfirm: (id) => _game.play(ChoosePatron(id)),
          );
        case Phase.action:
          if (!_rules.hasAnyAction(state)) {
            return MessageSheet(
              message: '${player.name} has no possible move.',
              action: 'Skip turn',
              onAction: () => _game.play(const Pass()),
            );
          }
      }
    }
    if (!_menuOpen) return null;
    void close() => setState(() => _menuOpen = false);
    return MenuSheet(
      staging: widget.staging,
      onStaging: widget.onStaging,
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
}
