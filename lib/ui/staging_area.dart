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
/// The buttons that make the move are under the table, each always in the
/// same place whoever is to move. First comes the one thing there is to do:
/// taking tokens, buying a card, or reserving one that cannot be bought. A
/// card that can be bought may be reserved instead with the second button,
/// to the right of the first. The cross at the right end puts everything
/// back. A player who can do nothing at all has a button to skip the turn.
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
            _ when buy != null => _make(buy, 'Buy'),
            _ => _make(reserve, 'Reserve'),
          },
        ),
        if (buy != null && reserve != null)
          Positioned.fromRect(
            rect: buttons.second,
            child: _reserveInstead(reserve),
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

  /// The button to reserve a card that could be bought. The wild token that
  /// would come with it is drawn on the button, faint and saying 0 when
  /// there are none left, as it would be in a hand.
  Widget _reserveInstead(Move move) {
    final brings = game.reservingBringsWild;
    return BoardButton(
      label: 'Reserve, for ${brings ? 1 : 0} wild',
      onTap: () => game.play(move),
      content: (ink, height) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Reserve',
              style: TextStyle(
                fontSize: height * 0.42,
                height: 1.1,
                color: ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(width: height * 0.18),
            TokenDot.of(
              null,
              size: height * 0.62,
              text: brings ? '+1' : '+0',
              faded: !brings,
            ),
          ],
        ),
      ),
    );
  }

  /// The places to tap on what is staged. Tapping any of it puts it back.
  List<Widget> _staged() {
    const nothing = SizedBox.expand();
    final spots = layout.stages[game.state.current];
    final id = game.stagedCardId;
    if (id == null) {
      final row = spots.tokens[game.picked.total - 1];
      var position = 0;
      return [
        for (final r in Resource.values)
          for (var i = 0; i < game.picked[r]; i++)
            Positioned.fromRect(
              rect: row[position++],
              child: Tappable(
                label: 'Staged: ${r.name} token',
                onTap: () => game.putBack(r),
                child: nothing,
              ),
            ),
      ];
    }

    final card = game.rules.data.card(id);
    // The top of a deck is unseen, and so is a reserved card that cannot be
    // bought after all.
    final unseen =
        game.stagedCard is StagedFromDeck ||
        (game.stagedCard is StagedFromReserve && game.buyMove == null);
    return [
      Positioned.fromRect(
        rect: game.stagesWild ? spots.cardWithWild : spots.card,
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
