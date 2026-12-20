import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'palette.dart';
import 'pieces.dart';

/// What a panel shows of a hand at this moment.
///
/// That can be a moment behind the game. A piece on its way into the hand is
/// not counted until it lands, and the mark of the player to move stays
/// where it is until the last move has been carried out on the table.
class HandView {
  const HandView({
    required this.marked,
    required this.tokens,
    required this.bonuses,
    required this.points,
    required this.patrons,
    required this.reserved,
  });

  /// Whether this is the player marked as the one to move.
  final bool marked;
  final Tokens tokens;
  final Counts bonuses;
  final int points;
  final int patrons;

  /// The id of the card lying in each place for a reserved card, or null
  /// where none lies.
  final List<int?> reserved;
}

/// One player's hand, in symbols: points, the cards owned and the tokens
/// held of each resource, patrons, and the reserved cards.
///
/// Every player's panel is always shown. The panel of the player to move
/// stands out; none of them ever moves.
///
/// Reserved cards lie face down. The player whose turn it is can press and
/// hold their own panel to turn theirs face up for as long as they hold.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    super.key,
    required this.rules,
    required this.state,
    required this.index,
    required this.layout,
    required this.view,
    this.revealed = false,
    this.stagedSlot,
    this.onReservedTap,
    this.onReveal,
  });

  final Rules rules;
  final GameState state;
  final int index;
  final PanelLayout layout;
  final HandView view;

  /// Whether this player's reserved cards are face up right now.
  final bool revealed;

  /// The position of a reserved card that is in the staging area at the
  /// moment, and so is missing from its slot.
  final int? stagedSlot;

  /// Called when the player whose turn it is taps one of their own reserved
  /// cards.
  final void Function(int slot)? onReservedTap;

  /// Called with true when the player whose turn it is starts holding their
  /// panel, and with false when they let go.
  final void Function(bool holding)? onReveal;

  @override
  Widget build(BuildContext context) {
    final player = state.players[index];
    final isTurn = index == state.current && !state.isOver;
    final bonuses = rules.bonuses(player);
    final reveal = isTurn && player.reserved.isNotEmpty ? onReveal : null;
    final wild = layout.tokens[wildKind];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onLongPressStart: reveal == null ? null : (_) => reveal(true),
      onLongPressEnd: reveal == null ? null : (_) => reveal(false),
      onLongPressCancel: reveal == null ? null : () => reveal(false),
      // The decoration must not move what is inside it: pieces fly to where
      // the layout says the symbols are.
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: view.marked ? turnPanelColour : panelColour,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: view.marked ? accentColour : panelLineColour,
            width: view.marked ? 2.5 : 1.5,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fromRect(rect: layout.header, child: _header(player)),
            // A column per resource: cards owned above, tokens held below.
            for (final r in Resource.values) ...[
              Positioned.fromRect(
                rect: layout.bonuses[r.index],
                child: Semantics(
                  label:
                      '${player.name}: ${bonuses[r]} ${r.name} bonuses, '
                      '${player.tokens.colours[r]} ${r.name} tokens',
                  excludeSemantics: true,
                  child: BonusChip(
                    resource: r,
                    count: view.bonuses[r],
                    width: layout.bonuses[r.index].width,
                    height: layout.bonuses[r.index].height,
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: layout.tokens[r.index],
                child: ExcludeSemantics(
                  child: TokenDot.of(
                    r,
                    size: layout.tokens[r.index].width,
                    text: '${view.tokens.colours[r]}',
                    faded: view.tokens.colours[r] == 0,
                  ),
                ),
              ),
            ],
            // The sixth column: patrons above, wild tokens below.
            Positioned.fromRect(
              rect: layout.patrons,
              child: ExcludeSemantics(child: _PatronCount(view.patrons)),
            ),
            Positioned.fromRect(
              rect: wild,
              child: Semantics(
                label: '${player.name}: ${player.tokens.wild} wild tokens',
                excludeSemantics: true,
                child: TokenDot.of(
                  null,
                  size: wild.width,
                  text: '${view.tokens.wild}',
                  faded: view.tokens.wild == 0,
                ),
              ),
            ),
            for (var slot = 0; slot < reserveLimit; slot++)
              Positioned.fromRect(
                rect: layout.reserved[slot],
                child: _reservedSlot(player, slot, isTurn),
              ),
          ],
        ),
      ),
    );
  }

  /// Who it is on the left; how much they hold and their points on the
  /// right. Both halves shrink to fit rather than push the other out.
  Widget _header(PlayerState player) {
    final fontSize = layout.unit * 0.53;
    return Semantics(
      container: true,
      label:
          '${player.name}${view.marked ? ', to play' : ''}: '
          '${rules.points(player)} points, ${player.tokens.total} tokens, '
          '${player.cards.length} cards, ${player.patrons.length} patrons',
      excludeSemantics: true,
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  if (view.marked)
                    Icon(
                      Icons.play_arrow,
                      size: fontSize * 1.2,
                      color: accentColour,
                    ),
                  Text(
                    player.name,
                    style: TextStyle(
                      fontSize: fontSize,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: textColour,
                    ),
                  ),
                  if (index == state.firstPlayer)
                    Text(
                      ' 1st',
                      style: TextStyle(
                        fontSize: fontSize * 0.7,
                        color: dimTextColour,
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(width: layout.unit * 0.15),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: layout.header.width * 0.46),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                children: [
                  Text(
                    '${view.tokens.total}/$tokenLimit',
                    style: TextStyle(
                      fontSize: fontSize * 0.78,
                      color: dimTextColour,
                    ),
                  ),
                  SizedBox(width: fontSize * 0.5),
                  Text(
                    '${view.points} pts',
                    style: TextStyle(
                      fontSize: fontSize * 1.08,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      color: textColour,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reservedSlot(PlayerState player, int slot, bool isTurn) {
    final outline = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: panelLineColour, width: 1),
      ),
    );
    if (slot >= player.reserved.length) {
      return Tappable(
        label: '${player.name}: empty reserved slot',
        child: outline,
      );
    }
    if (isTurn && slot == stagedSlot) {
      return Tappable(
        label: '${player.name}: reserved card ${slot + 1}, staged',
        child: outline,
      );
    }
    final card = rules.data.card(player.reserved[slot]);
    final faceUp = isTurn && revealed;
    final tap = onReservedTap;
    // A card still on its way here is the player's already, and can be
    // tapped, but its place stays empty until it lands.
    final landed = view.reserved[slot] == card.id;
    return Tappable(
      label:
          '${player.name}: reserved card ${slot + 1}, '
          '${faceUp ? describeCard(card) : 'face down'}',
      onTap: isTurn && tap != null ? () => tap(slot) : null,
      child: landed ? _Turnable(card: card, faceUp: faceUp) : outline,
    );
  }
}

/// A reserved card in its place, which turns over when [faceUp] changes.
/// Its face is only drawn while it shows.
class _Turnable extends StatelessWidget {
  const _Turnable({required this.card, required this.faceUp});

  final GameCard card;
  final bool faceUp;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: faceUp ? 0 : 1),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeInOut,
      builder: (context, turned, _) {
        final up = turned < 0.5;
        final side = up ? CardFace(card) : CardBack(tier: card.tier);
        if (turned <= 0.001 || turned >= 0.999) return side;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.002)
            ..rotateY(pi * (up ? turned : turned - 1)),
          child: side,
        );
      },
    );
  }
}

/// The patrons a player has won: a small tile with their number on it.
class _PatronCount extends StatelessWidget {
  const _PatronCount(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        return Opacity(
          opacity: count == 0 ? 0.28 : 1,
          child: Center(
            child: Container(
              width: w,
              height: h * 0.7,
              alignment: Alignment.center,
              padding: EdgeInsets.all(min(w, h) * 0.08),
              decoration: BoxDecoration(
                color: cardColour,
                borderRadius: BorderRadius.circular(min(w, h) * 0.16),
                border: Border.all(color: textColour, width: 1.5),
              ),
              child: count == 0
                  ? null
                  : FitText('$count', size: h * 0.46, bold: true),
            ),
          ),
        );
      },
    );
  }
}
