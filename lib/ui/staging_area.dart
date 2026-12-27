import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'game_controller.dart';
import 'looks/look.dart';
import 'pieces.dart';

/// The staging area: where a move is put together before it is made.
///
/// Tokens tapped in the supply, or a card tapped in the market, on a deck or
/// among the player's own reserved cards, come to lie there: beside the hand of
/// the player to move, or under the hands if there are only two of them.
/// Nothing marks the place. Only what is being acquired is staged: what a card
/// costs is not. Tapping what is staged puts it back.
///
/// The buttons are there as well, each always in the same place whoever is to
/// move. The first makes the move: it takes the tokens, or buys the card, or
/// reserves one that cannot be bought. For a card that can be bought and
/// reserved, a second button has the other of the two. That one makes no move:
/// the two change places, and with reserving comes the wild token it brings,
/// to lie with the card. The cross puts everything back. A player who can do
/// nothing at all has a button to skip the turn.
///
/// Right above the first button is how many tokens the player to move has, of
/// the ten they may, counting any that are staged: what they would have once
/// the move is made. Nobody else needs to know it of them.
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
    required this.mover,
  });

  final GameController game;
  final BoardLayout layout;

  /// Whether the last move has been carried out on the table. Until then
  /// nobody is offered to skip their turn.
  final bool atRest;

  /// The player marked as the one to move, or null when the game is over.
  final int? mover;

  /// How large something has to be for a finger to hit it easily.
  static const double _finger = 44;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(context);
    final buttons = layout.buttons;
    final count = [
      if (mover case final mover?)
        Positioned.fromRect(
          rect: buttons.count,
          child: Drawn(
            (look, canvas, size) => look.tally(canvas, size),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Center(child: _count(mover, look)),
            ),
          ),
        ),
    ];
    if (game.isStageEmpty) {
      return Stack(
        children: [
          ...count,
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
    final cross = buttons.cancel;
    return Stack(
      children: [
        ...count,
        // The cross can be smaller than a finger. One that comes down right beside it is
        // meant for it as well, unless something else is there.
        Positioned.fromRect(
          rect: Rect.fromCenter(
            center: cross.center,
            width: max(cross.width, _finger),
            height: max(cross.height, _finger),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: game.clearStage,
          ),
        ),
        ..._staged(look),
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
          rect: cross,
          child: BoardButton(
            label: 'Cancel move',
            icon: Icons.close,
            onTap: game.clearStage,
          ),
        ),
      ],
    );
  }

  /// How many tokens player [mover] has. What a card costs is not taken off
  /// while it is staged, as nothing shows it then. Between two turns the mark
  /// is still on the player before, who has nothing staged.
  Widget _count(int mover, Look look) {
    final held = game.state.players[mover].tokens.total;
    final staged = mover == game.state.current
        ? game.picked.total + (game.stagesWild ? 1 : 0)
        : 0;
    final total = held + staged;
    final size = min(layout.buttons.count.height * 0.68, 30.0);
    return Semantics(
      label:
          'Tokens: $total of $tokenLimit'
          '${staged > 0 ? ', with what is staged' : ''}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TokenPile(size: size * 0.85),
            SizedBox(width: size * 0.25),
            Text(
              '$total/$tokenLimit',
              maxLines: 1,
              style: TextStyle(
                fontSize: size,
                height: 1.1,
                // More than they may keep: some will have to go back.
                color: total > tokenLimit
                    ? look.tooHigh
                    : staged > 0
                    ? look.words
                    : look.lesserWords,
                fontWeight: total > tokenLimit
                    ? FontWeight.w800
                    : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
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
  List<Widget> _staged(Look look) {
    const nothing = SizedBox.expand();
    final spots = layout.stages[game.state.current];
    final id = game.stagedCardId;
    if (id == null) {
      final tokens = game.stagedTokens;
      return [
        for (var place = 0; place < tokens.length; place++)
          if (tokens[place] case final resource?)
            Positioned.fromRect(
              rect: layout.stagedIn(spots.tokens[place], resource.index),
              child: Tappable(
                label: 'Staged: ${look.wordFor(resource)} token',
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
              : 'Staged: ${describeCard(card, look)}',
          onTap: game.clearStage,
          child: nothing,
        ),
      ),
      if (game.stagesWild)
        Positioned.fromRect(
          rect: layout.stagedIn(spots.wild, wildKind),
          child: Tappable(
            label: 'Staged: wild token',
            onTap: game.clearStage,
            child: nothing,
          ),
        ),
    ];
  }
}
