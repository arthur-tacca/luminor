import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'game_controller.dart';
import 'pieces.dart';

/// The staging area: where a move is put together before it is made.
///
/// Tokens tapped in the supply, or a card tapped in the market, on a deck or
/// among the player's own reserved cards, come to lie beside the hand of the
/// player to move. Nothing marks the place. Only what is being acquired is
/// staged: what a card costs is not. Tapping what is staged puts it back.
///
/// The buttons are under the table, each always in the same place whoever is
/// to move. The first makes the move: it takes the tokens, or buys the card,
/// or reserves one that cannot be bought. For a card that can be bought and
/// reserved, a second button to the right of it has the other of the two.
/// That one makes no move: the two change places, and with reserving comes
/// the wild token it brings, to lie with the card. The cross at the right
/// end puts everything back. A player who can do nothing at all has a button
/// to skip the turn.
///
/// This draws the buttons, and the places to tap on what is staged. The
/// pieces themselves are drawn with all the other loose pieces. It fills the
/// whole screen and puts its parts where the layout says they go.
class StagingArea extends StatelessWidget {
  const StagingArea({
    super.key,
    required this.game,
    required this.layout,
    required this.atRest,
  });

  final GameController game;
  final BoardLayout layout;

  /// Whether the last move has been carried out on the table. Until then
  /// nobody is offered to skip their turn.
  final bool atRest;

  @override
  Widget build(BuildContext context) {
    final buttons = layout.buttons;
    if (game.isStageEmpty) {
      return Stack(
        children: [
          if (atRest && game.mustPass)
            Positioned.fromRect(
              rect: buttons.first,
              child: _make(const Pass(), 'Skip turn'),
            ),
        ],
      );
    }
    final buy = game.buyMove;
    final reserve = game.reserveMove;
    final reserving = game.reserving;
    return Stack(
      children: [
        ..._staged(),
        Positioned.fromRect(
          rect: buttons.first,
          child: switch (game.stagedCard) {
            null => _make(game.takeMove, 'Take'),
            // A card that is reserved already can only be bought. Any other
            // that cannot be bought can only be reserved. Where that is not
            // possible either, the button is there and cannot be pressed.
            StagedFromReserve() => _make(buy, 'Buy'),
            _ when buy != null && !reserving => _make(buy, 'Buy'),
            _ => _make(reserve, 'Reserve'),
          },
        ),
        if (buy != null && reserve != null)
          Positioned.fromRect(
            rect: buttons.second,
            child: BoardButton(
              label: reserving ? 'Buy instead' : 'Reserve instead',
              text: reserving ? 'Buy' : 'Reserve',
              onTap: () => game.reserveInstead(!reserving),
            ),
          ),
        Positioned.fromRect(
          rect: buttons.cancel,
          child: BoardButton(
            label: 'Cancel move',
            icon: Icons.close,
            onTap: game.clearStage,
          ),
        ),
      ],
    );
  }

  /// The button that makes [move], filled in as the one to press. Without a
  /// move it cannot be pressed.
  Widget _make(Move? move, String label) => BoardButton(
    label: label,
    strong: true,
    onTap: move == null ? null : () => game.play(move),
  );

  /// The places to tap on what is staged. Tapping any of it puts it back.
  List<Widget> _staged() {
    const nothing = SizedBox.expand();
    final spots = layout.stages[game.state.current];
    final id = game.stagedCardId;
    if (id == null) {
      final tokens = game.stagedTokens;
      return [
        for (var place = 0; place < tokens.length; place++)
          if (tokens[place] case final resource?)
            Positioned.fromRect(
              rect: spots.tokens[place],
              child: Tappable(
                label: 'Staged: ${resource.name} token',
                onTap: () => game.putBack(place),
                child: nothing,
              ),
            ),
      ];
    }

    final card = game.rules.data.card(id);
    // The top of a deck is unseen.
    final unseen = game.stagedCard is StagedFromDeck;
    return [
      Positioned.fromRect(
        rect: spots.card,
        child: Tappable(
          label: unseen
              ? 'Staged: unseen tier ${card.tier} card'
              : 'Staged: ${describeCard(card)}',
          onTap: game.clearStage,
          child: nothing,
        ),
      ),
      if (game.stagesWild)
        Positioned.fromRect(
          rect: spots.wild,
          child: Tappable(
            label: 'Staged: wild token',
            onTap: game.clearStage,
            child: nothing,
          ),
        ),
    ];
  }
}
