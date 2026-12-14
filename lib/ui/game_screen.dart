import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import '../platform/immersive.dart';
import 'board_layout.dart';
import 'game_controller.dart';
import 'game_dialogs.dart';
import 'palette.dart';
import 'pieces.dart';
import 'player_panel.dart';
import 'staging_area.dart';

/// The game itself: every player's holdings, the market, the patrons, the
/// supply and the staging area for the current move, all on one screen that
/// never scrolls.
///
/// A move is made in two steps. Tapping tokens in the supply, a card in the
/// market, a deck or one of the player's own reserved cards moves it to the
/// staging area; confirming there makes the move.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.controller,
    required this.immersive,
    required this.onPlayAgain,
    required this.onLeave,
  });

  final GameController controller;
  final Immersive immersive;

  /// Starts another game with the same players.
  final VoidCallback onPlayAgain;

  /// Goes back to the set-up screen, abandoning the game.
  final VoidCallback onLeave;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  bool _menuOpen = false;

  GameController get _game => widget.controller;
  Rules get _rules => _game.rules;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColour,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_game, widget.immersive]),
          builder: (context, _) => LayoutBuilder(
            builder: (context, constraints) {
              final state = _game.state;
              final layout = BoardLayout(
                constraints.biggest,
                playerCount: state.players.length,
                patronCount: _rules.data.setupFor(state.players.length).patrons,
              );
              return Stack(
                children: [..._board(state, layout), ?_sheet(state)],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _board(GameState state, BoardLayout layout) {
    final data = _rules.data;
    final acting = state.phase == Phase.action;
    final picked = _game.picked;
    final staged = _game.stagedCard;
    final move = _game.stagedMove;
    final reserving = move is ReserveFromMarket || move is ReserveFromDeck;

    return [
      for (var i = 0; i < state.players.length; i++)
        Positioned.fromRect(
          rect: layout.panels[i],
          child: PlayerPanel(
            rules: _rules,
            state: state,
            index: i,
            revealed: i == state.current && _game.revealing,
            stagedSlot: i == state.current && staged is StagedFromReserve
                ? staged.index
                : null,
            onReservedTap: acting
                ? (slot) => _game.stage(StagedFromReserve(slot))
                : null,
            onReveal: _game.reveal,
          ),
        ),

      for (var tier = 1; tier <= tierCount; tier++) ...[
        Positioned.fromRect(
          rect: layout.decks[tier - 1],
          child: _deck(state, tier),
        ),
        for (var slot = 0; slot < marketSize; slot++)
          Positioned.fromRect(
            rect: layout.cards[tier - 1][slot],
            child: _marketSlot(state, tier, slot),
          ),
      ],

      for (var i = 0; i < state.patrons.length; i++)
        Positioned.fromRect(
          rect: layout.patrons[i],
          child: Tappable(
            label: 'Patron: ${describePatron(data.patron(state.patrons[i]))}',
            child: PatronTile(data.patron(state.patrons[i])),
          ),
        ),

      Positioned.fromRect(
        rect: layout.staging,
        child: StagingArea(game: _game, cardSize: layout.card),
      ),

      Positioned.fromRect(
        rect: layout.menu,
        child: Tappable(
          label: state.finalRound ? 'Menu. Final round' : 'Menu',
          onTap: () => setState(() {
            _menuOpen = true;
            _game.clearStage();
          }),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: state.finalRound ? accentColour : cardLineColour,
                width: 1.5,
              ),
            ),
            child: state.finalRound
                ? const FitText(
                    'Final round',
                    size: 13,
                    colour: accentColour,
                    bold: true,
                  )
                : LayoutBuilder(
                    builder: (context, constraints) => Icon(
                      Icons.menu,
                      size: constraints.maxHeight * 0.7,
                      color: dimTextColour,
                    ),
                  ),
          ),
        ),
      ),

      // The supply. A pile shows what is left once the staged tokens are
      // taken off it.
      for (final r in Resource.values)
        Positioned.fromRect(
          rect: layout.piles[r.index],
          child: Tappable(
            label:
                'Supply: ${state.supply.colours[r]} ${r.name}'
                '${picked[r] > 0 ? ', ${picked[r]} picked' : ''}',
            onTap: acting ? () => _game.tapPile(r) : null,
            child: _pile(
              resource: r,
              left: state.supply.colours[r] - picked[r],
              size: layout.piles[r.index].width,
            ),
          ),
        ),
      Positioned.fromRect(
        rect: layout.piles.last,
        child: Tappable(
          label: 'Supply: ${state.supply.wild} wild',
          child: _pile(
            resource: null,
            left: state.supply.wild - (reserving ? _game.stagedTokens.wild : 0),
            size: layout.piles.last.width,
          ),
        ),
      ),
    ];
  }

  /// A deck: its tier and how many cards are left in it. While its top card
  /// is in the staging area, the count is one short.
  Widget _deck(GameState state, int tier) {
    final staged = _game.stagedCard;
    final cards = state.decks[tier - 1].length;
    final away = staged is StagedFromDeck && staged.tier == tier;
    return Tappable(
      label: 'Tier $tier deck, $cards cards left',
      onTap: state.phase == Phase.action && cards > 0
          ? () => _game.stage(StagedFromDeck(tier))
          : null,
      child: CardBack(tier: tier, count: cards - (away ? 1 : 0)),
    );
  }

  /// One place in the market: a card, or an empty outline when the card is
  /// in the staging area or the deck has run out.
  Widget _marketSlot(GameState state, int tier, int slot) {
    final id = state.market[tier - 1][slot];
    final staged = _game.stagedCard;
    final away =
        staged is StagedFromMarket &&
        staged.tier == tier &&
        staged.slot == slot;
    if (id == null || away) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: panelLineColour),
        ),
      );
    }
    final card = _rules.data.card(id);
    return Tappable(
      label: 'Market: ${describeCard(card)}',
      onTap: state.phase == Phase.action
          ? () => _game.stage(StagedFromMarket(tier, slot))
          : null,
      child: CardFace(card),
    );
  }

  /// A supply pile: how many tokens are in it, with the resource's initial.
  Widget _pile({
    required Resource? resource,
    required int left,
    required double size,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        TokenDot.of(resource, size: size, text: '$left', faded: left == 0),
        Positioned(
          left: 0,
          top: 0,
          child: Container(
            width: size * 0.34,
            height: size * 0.34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: backgroundColour,
              shape: BoxShape.circle,
            ),
            child: FitText(
              resource == null ? wildInitial : initialOf(resource),
              size: size * 0.2,
              bold: true,
            ),
          ),
        ),
      ],
    );
  }

  /// The sheet on top of the board, if any. What the rules are waiting for
  /// comes first; otherwise it is the menu, when open.
  Widget? _sheet(GameState state) {
    final player = state.currentPlayer;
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
    if (!_menuOpen) return null;
    void close() => setState(() => _menuOpen = false);
    return MenuSheet(
      canGoFullScreen:
          widget.immersive.isSupported && !widget.immersive.isActive,
      onFullScreen: () {
        widget.immersive.enter();
        close();
      },
      onLeave: widget.onLeave,
      onClose: close,
    );
  }
}
