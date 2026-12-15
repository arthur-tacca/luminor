import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'game_controller.dart';
import 'palette.dart';
import 'pieces.dart';

/// What the staging area has besides the pieces lying on it: whose move it
/// is, the two buttons, and the places to tap.
///
/// Tokens tapped in the supply and a card tapped in the market, on a deck or
/// among the player's own reserved cards come to lie on the mat. The button
/// underneath says what confirming will do (take, buy or reserve) and makes
/// the move; the cross puts everything back. So does tapping what is staged.
///
/// The pieces themselves are drawn with all the other loose pieces. This
/// fills the whole screen and puts its parts where the layout says the mat
/// is.
class StagingArea extends StatelessWidget {
  const StagingArea({
    super.key,
    required this.game,
    required this.layout,
    required this.mover,
    required this.atRest,
  });

  final GameController game;
  final BoardLayout layout;

  /// The player marked as the one to move, if anyone is: the mat is theirs
  /// until the mark passes on.
  final int? mover;

  /// Whether every piece is lying still. While some are on their way, the
  /// mat does not ask for more.
  final bool atRest;

  @override
  Widget build(BuildContext context) {
    final state = game.state;
    final move = game.stagedMove;
    final verb = switch (move) {
      TakeTokens() => 'Take',
      BuyFromMarket() || BuyReserved() => 'Buy',
      ReserveFromMarket() || ReserveFromDeck() => 'Reserve',
      _ => null,
    };
    final cardSize = layout.card;

    return Stack(
      children: [
        Positioned.fromRect(
          rect: layout.matCaption,
          child: FitText(
            mover == null ? '' : state.players[mover!].name,
            size: layout.matCaption.height * 0.8,
            bold: true,
          ),
        ),
        if (game.isStageEmpty && atRest && state.phase == Phase.action)
          Positioned.fromRect(
            rect: layout.matCard,
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(cardSize.width * 0.1),
                child: Text(
                  'Tap tokens or a card',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: max(9, cardSize.width * 0.15),
                    height: 1.2,
                    color: dimTextColour,
                  ),
                ),
              ),
            ),
          ),
        ..._staged(move),
        Positioned.fromRect(
          rect: layout.matNote,
          child: FitText(
            game.stagedProblem ?? '',
            size: layout.matNote.height * 0.76,
            colour: dimTextColour,
          ),
        ),
        Positioned.fromRect(
          rect: layout.confirm,
          child: BoardButton(
            label: verb ?? 'Confirm',
            strong: true,
            onTap: move == null ? null : game.confirmStage,
          ),
        ),
        Positioned.fromRect(
          rect: layout.cancel,
          child: BoardButton(
            label: 'Cancel move',
            icon: Icons.close,
            onTap: game.isStageEmpty ? null : game.clearStage,
          ),
        ),
      ],
    );
  }

  /// The places to tap on what is staged, and what the tokens under a
  /// staged card are for.
  List<Widget> _staged(Move? move) {
    const nothing = SizedBox.expand();
    final id = game.stagedCardId;
    final tokens = game.stagedTokens;

    if (id == null) {
      // The tokens picked from the supply. Tapping one puts it back.
      return [
        for (final r in Resource.values)
          for (var i = 0; i < game.picked[r]; i++)
            Positioned.fromRect(
              rect: layout.stagedToken(
                AmongStaged(r.index, i, all: tokens, withCard: false),
              ),
              child: Tappable(
                label: 'Staged: ${r.name} token',
                onTap: () => game.putBack(r),
                child: nothing,
              ),
            ),
      ];
    }

    final card = game.rules.data.card(id);
    final buying = move is BuyFromMarket || move is BuyReserved;
    // The top of a deck is unseen, and so is a reserved card that cannot be
    // bought after all: staging it must not show it to everyone for nothing.
    final unseen =
        game.stagedCard is StagedFromDeck ||
        (game.stagedCard is StagedFromReserve && !buying);
    final free = buying && tokens.total == 0;
    return [
      Positioned.fromRect(
        rect: layout.matCard,
        child: Tappable(
          label: unseen
              ? 'Staged: unseen tier ${card.tier} card'
              : 'Staged: ${describeCard(card)}',
          onTap: game.clearStage,
          child: nothing,
        ),
      ),
      // Under the card lie the tokens that pay for it, or the wild token
      // that comes with reserving it.
      Positioned.fromRect(
        rect: layout.matTokens,
        child: Semantics(
          container: true,
          label: buying
              ? (free ? 'Free' : 'Pays ${describeTokens(tokens)}')
              : (tokens.wild > 0 ? 'Comes with a wild token' : ''),
          excludeSemantics: true,
          child: free
              ? Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: layout.card.height * 0.2,
                    child: FitText(
                      'free',
                      size: layout.card.height * 0.15,
                      colour: dimTextColour,
                    ),
                  ),
                )
              : nothing,
        ),
      ),
    ];
  }
}
