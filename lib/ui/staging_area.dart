import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'game_controller.dart';
import 'palette.dart';
import 'pieces.dart';

/// Where the current player's move is put together before it is made.
///
/// Tokens tapped in the supply and a card tapped in the market, on a deck or
/// among the player's own reserved cards come here first. The button
/// underneath says what confirming will do (take, buy or reserve) and makes
/// the move; the cross puts everything back.
class StagingArea extends StatelessWidget {
  const StagingArea({super.key, required this.game, required this.cardSize});

  final GameController game;

  /// The size of a card in the market: a staged card is drawn the same size.
  final Size cardSize;

  @override
  Widget build(BuildContext context) {
    final move = game.stagedMove;
    final verb = switch (move) {
      TakeTokens() => 'Take',
      BuyFromMarket() || BuyReserved() => 'Buy',
      ReserveFromMarket() || ReserveFromDeck() => 'Reserve',
      _ => null,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final inset = (w - cardSize.width) / 2;
        final caption = cardSize.height * 0.17;
        final strip = cardSize.width * 0.36;
        final note = cardSize.height * 0.15;
        final button = min(cardSize.width * 0.62, h * 0.15);
        return Container(
          decoration: BoxDecoration(
            color: panelColour,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: panelLineColour, width: 1.5),
          ),
          padding: EdgeInsets.symmetric(horizontal: inset, vertical: inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: caption,
                child: FitText(
                  game.state.isOver ? '' : game.player.name,
                  size: caption * 0.78,
                  bold: true,
                ),
              ),
              SizedBox(height: inset * 0.5),
              SizedBox(
                height: cardSize.height + strip,
                child: _contents(move, strip),
              ),
              SizedBox(
                height: note,
                child: FitText(
                  game.stagedProblem ?? '',
                  size: note * 0.72,
                  colour: dimTextColour,
                ),
              ),
              const Spacer(),
              SizedBox(
                height: button,
                child: BoardButton(
                  label: verb ?? 'Confirm',
                  strong: true,
                  onTap: move == null ? null : game.confirmStage,
                ),
              ),
              SizedBox(height: inset),
              SizedBox(
                height: button,
                child: BoardButton(
                  label: 'Cancel move',
                  icon: Icons.close,
                  onTap: game.isStageEmpty ? null : game.clearStage,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// What is staged: a card with the tokens that go with it, the tokens
  /// picked from the supply, or nothing yet.
  Widget _contents(Move? move, double strip) {
    final id = game.stagedCardId;
    final tokens = game.stagedTokens;

    if (id == null) {
      final picked = [
        for (final r in Resource.values)
          for (var i = 0; i < game.picked[r]; i++) r,
      ];
      if (picked.isEmpty) {
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: panelLineColour),
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(cardSize.width * 0.08),
              child: Text(
                game.state.phase == Phase.action ? 'Tap tokens or a card' : '',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: max(9, cardSize.width * 0.15),
                  height: 1.2,
                  color: dimTextColour,
                ),
              ),
            ),
          ),
        );
      }
      // The picked tokens, large, one above the other. Tapping one puts it
      // back.
      final dot = min(cardSize.width * 0.62, (cardSize.height + strip) / 3.3);
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final r in picked)
            Padding(
              padding: EdgeInsets.symmetric(vertical: dot * 0.04),
              child: Tappable(
                label: 'Staged: ${r.name} token',
                onTap: () => game.putBack(r),
                child: TokenDot.of(r, size: dot, text: initialOf(r)),
              ),
            ),
        ],
      );
    }

    final card = game.rules.data.card(id);
    final buying = move is BuyFromMarket || move is BuyReserved;
    // The top of a deck is unseen, and so is a reserved card that cannot be
    // bought after all: staging it must not show it to everyone for nothing.
    final unseen =
        game.stagedCard is StagedFromDeck ||
        (game.stagedCard is StagedFromReserve && !buying);
    return Column(
      children: [
        SizedBox(
          width: cardSize.width,
          height: cardSize.height,
          child: Tappable(
            label: unseen
                ? 'Staged: unseen tier ${card.tier} card'
                : 'Staged: ${describeCard(card)}',
            onTap: game.clearStage,
            child: unseen ? CardBack(tier: card.tier) : CardFace(card),
          ),
        ),
        // Under the card: what buying it costs, or the wild token that comes
        // with reserving it.
        Expanded(
          child: Semantics(
            container: true,
            label: buying
                ? (tokens.total == 0
                      ? 'Free'
                      : 'Pays ${describeTokens(tokens)}')
                : (tokens.wild > 0 ? 'Comes with a wild token' : ''),
            excludeSemantics: true,
            child: Padding(
              padding: EdgeInsets.only(top: strip * 0.12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: buying && tokens.total == 0
                    ? Text(
                        'free',
                        style: TextStyle(
                          fontSize: strip * 0.6,
                          color: dimTextColour,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final r in Resource.values)
                            if (tokens.colours[r] > 0)
                              Padding(
                                padding: EdgeInsets.all(strip * 0.04),
                                child: TokenDot.of(
                                  r,
                                  size: strip * 0.8,
                                  text: '-${tokens.colours[r]}',
                                ),
                              ),
                          if (tokens.wild > 0)
                            Padding(
                              padding: EdgeInsets.all(strip * 0.04),
                              child: TokenDot.of(
                                null,
                                size: strip * 0.8,
                                text: buying ? '-${tokens.wild}' : '+1',
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
