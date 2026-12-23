import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'deck_drag.dart';
import 'game_controller.dart';
import 'looks/look.dart';
import 'pieces.dart';

/// What there is to look at over the table, if anything: what everyone's
/// points are made of, or what the player to move has in front of them. That
/// is their reserved cards, or the choice of the tokens to hand back. When
/// the game is over it can be anyone's reserved cards, or a deck.
///
/// The table is dimmed for that, with everything on it and what is staged,
/// and none of it is read out or can be tapped. The hands lie on top of this
/// and are not dimmed. It fills the whole screen.
class OverTable extends StatelessWidget {
  const OverTable({super.key, required this.game, required this.layout});

  final GameController game;
  final BoardLayout layout;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(context);
    final handingBack = game.handingBack;
    final showing = game.isLooking;
    return BlockSemantics(
      blocking: showing || handingBack != null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: AnimatedOpacity(
              // What to keep depends on what there is to buy, so for that
              // the cards on the table can still be read.
              opacity: showing
                  ? 1
                  : handingBack != null
                  ? 0.7
                  : 0,
              duration: const Duration(milliseconds: 200),
              child: ColoredBox(color: look.dimming),
            ),
          ),
          if (handingBack != null) ...[
            // Taps beside the panel do nothing.
            GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTap: () {},
            ),
            _handBack(handingBack),
          ] else if (game.showingScores)
            ..._scores(look)
          else if (game.showingDeck case final tier?)
            _deck(look, tier)
          else if (showing)
            ..._reserved(look),
        ],
      ),
    );
  }

  /// The places to tap while somebody's reserved cards are out. Tapping one
  /// of the player's own stages it, and the others go back to the hand;
  /// tapping anything else puts them all back, the hands included, which see
  /// to that themselves. When the game is over nothing can be staged, and a
  /// tap on a card puts them back like any other. The cards are drawn with
  /// all the other loose pieces, on top of this.
  List<Widget> _reserved(Look look) {
    final cards = game.shownCards;
    final positions = game.shownReserved;
    return [
      Tappable(
        label: 'Put the reserved cards back',
        onTap: game.putAway,
        child: const SizedBox.expand(),
      ),
      for (var i = 0; i < cards.length; i++)
        Positioned.fromRect(
          rect: layout.shown(i, cards.length),
          child: () {
            final label = 'Reserved: ${describeCard(_card(cards[i]), look)}';
            return game.canStage
                ? Tappable(
                    label: label,
                    onTap: () => game.stage(StagedFromReserve(positions[i])),
                    child: const SizedBox.expand(),
                  )
                : _said(i, label);
          }(),
        ),
    ];
  }

  /// What there is to do while a deck is looked through: its cards can be
  /// dragged off it and back on, if they do not all lie side by side, and a
  /// tap anywhere puts them all back. Every card of it is read out, in the
  /// order in which they would have come.
  Widget _deck(Look look, int tier) {
    final deck = game.state.decks[tier - 1];
    final off = game.offDeck.value.ceil();
    final places = Stack(
      fit: StackFit.expand,
      children: [
        Tappable(
          label: 'Put the cards back on the deck',
          onTap: game.putAway,
          child: const SizedBox.expand(),
        ),
        for (var i = 0; i < deck.length; i++)
          Positioned.fromRect(
            rect: layout.seenOffDeck(
              OffDeck(tier, deck.length - i, i, max(0, off - i).toDouble()),
            ),
            child: _said(
              i,
              'In the deck: '
              '${describeCard(_card(deck[deck.length - 1 - i]), look)}',
            ),
          ),
      ],
    );
    return deck.length <= layout.deckRow
        ? places
        : DeckDrag(
            off: game.offDeck,
            least: layout.deckRow,
            most: deck.length,
            step: layout.deckStepOf(tier),
            child: places,
          );
  }

  GameCard _card(int id) => game.rules.data.card(id);

  /// Something that is read out, in its turn, and lets taps through.
  Widget _said(int order, String label) => IgnorePointer(
    child: Semantics(
      container: true,
      sortKey: OrdinalSortKey(order.toDouble()),
      label: label,
      child: const SizedBox.expand(),
    ),
  );

  /// What everyone has that scores, each next to their own hand. There is
  /// only one thing to do here: a tap anywhere puts it all away. Its pieces
  /// are drawn with all the other loose ones, on top of this.
  List<Widget> _scores(Look look) {
    final arrangement = Arrangement.of(game);
    final data = game.rules.data;
    final players = game.state.players;
    Iterable<Widget> places(
      Map<int, Place> pieces,
      String Function(int id) describe,
    ) sync* {
      for (final MapEntry(key: id, value: place) in pieces.entries) {
        if (place is! OnScores) continue;
        yield Positioned.fromRect(
          rect: layout.scored(place).spot,
          child: IgnorePointer(
            child: Semantics(
              container: true,
              label: '${players[place.player].name} scores: ${describe(id)}',
              child: const SizedBox.expand(),
            ),
          ),
        );
      }
    }

    return [
      Tappable(
        label: 'Put the scores away',
        onTap: game.putAway,
        child: const SizedBox.expand(),
      ),
      for (var i = 0; i < players.length; i++)
        if (arrangement.scoring[i].every((group) => group.isEmpty))
          Positioned.fromRect(
            rect: layout.noScore(i),
            child: IgnorePointer(
              child: Semantics(
                container: true,
                label: '${players[i].name} has no points',
                excludeSemantics: true,
                child: FitText(
                  'No points',
                  size: layout.hand.unit * 0.8,
                  colour: look.lesserWords,
                  alignment: layout.handsBelow
                      ? Alignment.bottomCenter
                      : Alignment.centerLeft,
                ),
              ),
            ),
          ),
      ...places(
        arrangement.looseCards,
        (id) => describeCard(data.card(id), look),
      ),
      ...places(
        arrangement.loosePatrons,
        (id) => 'patron, ${describePatron(data.patron(id), look)}',
      ),
    ];
  }

  Widget _handBack(GameState state) {
    final player = state.currentPlayer;
    return Positioned.fromRect(
      rect: layout.handBack,
      child: HandBack(
        // A fresh one for each time tokens have to be handed back.
        key: ValueKey('hand-back-${state.current}-${player.tokens}'),
        held: player.tokens,
        count: game.rules.excessTokens(state),
        onConfirm: (tokens) => game.play(ReturnTokens(tokens)),
        onCancel: game.canCancelHandBack ? game.cancelHandBack : null,
      ),
    );
  }
}

/// A small panel in which a player who would hold too many tokens chooses
/// which to give back.
///
/// It has a token of each kind, with how many of them the player keeps.
/// Tapping one gives one of them back: it is then counted by a smaller token
/// underneath, which is tapped to keep it after all.
class HandBack extends StatefulWidget {
  const HandBack({
    super.key,
    required this.held,
    required this.count,
    required this.onConfirm,
    required this.onCancel,
  });

  // Sizes in units, of which the panel is [_across] wide: a unit is the room
  // each kind of token has. The panel has the shape [handBackShape], which
  // leaves a little space between one row and the next.
  static const double _across = 6 + 2 * _pad;
  static const double _pad = 0.3;
  static const double _title = 0.5;
  static const double _token = 0.88;
  static const double _small = 0.62;
  static const double _button = 0.95;

  /// The tokens to choose from, those just taken among them.
  final Tokens held;

  /// How many must be given back.
  final int count;
  final void Function(Tokens tokens) onConfirm;

  /// Gives up the move that led to this, or null if that cannot be done.
  final VoidCallback? onCancel;

  @override
  State<HandBack> createState() => _HandBackState();
}

class _HandBackState extends State<HandBack> {
  Tokens _back = Tokens.none;

  /// Gives [amount] more of a kind back, or fewer if it is negative. A null
  /// [resource] is a wild token.
  void _give(Resource? resource, int amount) => setState(() {
    _back += resource == null
        ? Tokens(Counts.zero, amount)
        : Tokens(Counts.of(resource, amount));
  });

  @override
  Widget build(BuildContext context) {
    final kept = widget.held - _back;
    final left = widget.count - _back.total;
    int of(Tokens tokens, Resource? kind) =>
        kind == null ? tokens.wild : tokens.colours[kind];
    final look = lookOf(context);
    String word(Resource? kind) => kind == null ? 'wild' : look.wordFor(kind);
    return LayoutBuilder(
      builder: (context, constraints) {
        final unit = constraints.maxWidth / HandBack._across;
        Widget row(double size, Widget Function(Resource? kind) token) =>
            SizedBox(
              height: unit * size,
              child: Row(
                children: [
                  for (final kind in <Resource?>[...Resource.values, null])
                    Expanded(child: token(kind)),
                ],
              ),
            );
        return Drawn(
          (look, canvas, size) => look.sheet(canvas, size, corner: unit * 0.25),
          of: unit,
          child: Padding(
            padding: EdgeInsets.all(unit * HandBack._pad),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: unit * HandBack._title,
                  child: FitText(
                    'Over $tokenLimit tokens: tap ${widget.count} to give back',
                    size: unit * 0.4,
                    bold: true,
                  ),
                ),
                row(HandBack._token, (kind) {
                  final n = of(kept, kind);
                  return Tappable(
                    label: 'Keeping: $n ${word(kind)}',
                    onTap: n > 0 && left > 0 ? () => _give(kind, 1) : null,
                    child: Center(
                      child: TokenDot(
                        kind,
                        size: unit * HandBack._token,
                        text: '$n',
                        faded: n == 0,
                      ),
                    ),
                  );
                }),
                row(HandBack._small, (kind) {
                  final n = of(_back, kind);
                  if (n == 0) return const SizedBox.expand();
                  return Tappable(
                    label: 'Giving back: $n ${word(kind)}',
                    onTap: () => _give(kind, -1),
                    child: Center(
                      child: TokenDot(
                        kind,
                        size: unit * HandBack._small,
                        text: '-$n',
                      ),
                    ),
                  );
                }),
                SizedBox(
                  height: unit * HandBack._button,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: BoardButton(
                          label: 'Give back',
                          strong: true,
                          onTap: left == 0
                              ? () => widget.onConfirm(_back)
                              : null,
                        ),
                      ),
                      if (widget.onCancel case final cancel?) ...[
                        SizedBox(width: unit * 0.2),
                        Expanded(
                          flex: 2,
                          child: BoardButton(label: 'Cancel', onTap: cancel),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
