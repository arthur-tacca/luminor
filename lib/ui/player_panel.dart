import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'palette.dart';
import 'pieces.dart';

/// Everything one player holds: points, bonuses, tokens, reserved cards and
/// patrons.
///
/// Every player's panel is always shown. The panel of the player whose turn
/// it is stands out; none of them ever moves.
///
/// Reserved cards lie face down. The player whose turn it is can press and
/// hold their own panel to turn theirs face up for as long as they hold.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    super.key,
    required this.rules,
    required this.state,
    required this.index,
    this.revealed = false,
    this.stagedSlot,
    this.onReservedTap,
    this.onReveal,
  });

  final Rules rules;
  final GameState state;
  final int index;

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

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onLongPressStart: reveal == null ? null : (_) => reveal(true),
      onLongPressEnd: reveal == null ? null : (_) => reveal(false),
      onLongPressCancel: reveal == null ? null : () => reveal(false),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final pad = max(4.0, h * 0.06);
          final fontSize = [h * 0.17, w * 0.052, 26.0].reduce(min);
          final headerH = fontSize * 1.4;
          final innerW = w - 2 * pad;
          final bodyY = pad + headerH + pad * 0.8;
          final bodyH = max(8.0, h - bodyY - pad);

          // Short panels put the reserved cards beside the resource columns;
          // tall panels put them underneath.
          final stacked = bodyH / innerW > 0.36;
          final slotGap = max(3.0, innerW * 0.02);
          final double column, columnsH, slotW, slotH, slotX, slotY;
          if (stacked) {
            column = min(innerW / 6, bodyH * 0.3).floorToDouble();
            columnsH = min(bodyH * 0.46, column * 2.1).roundToDouble();
            slotH = min(
              bodyH - columnsH - pad,
              (innerW - 2 * slotGap) / 3 / 0.72,
            ).floorToDouble();
            slotW = (slotH * 0.72).floorToDouble();
            slotX = pad;
            slotY = bodyY + columnsH + (bodyH - columnsH - slotH) / 2;
          } else {
            slotH = min(
              bodyH,
              (innerW * 0.4 - 2 * slotGap) / 3 / 0.72,
            ).floorToDouble();
            slotW = (slotH * 0.72).floorToDouble();
            final slotsW = 3 * slotW + 2 * slotGap;
            column = min(
              (innerW - slotsW - 2 * pad) / 6,
              bodyH * 0.62,
            ).floorToDouble();
            columnsH = bodyH;
            slotX = w - pad - slotsW;
            slotY = bodyY + bodyH - slotH;
          }
          final dot = min(column - 4, columnsH * 0.42).roundToDouble();
          final chipH = min(
            columnsH - dot - 3,
            (column - 4) * 1.3,
          ).roundToDouble();

          return Container(
            decoration: BoxDecoration(
              color: isTurn ? turnPanelColour : panelColour,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isTurn ? accentColour : panelLineColour,
                width: isTurn ? 2.5 : 1.5,
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: pad,
                  top: pad,
                  width: innerW,
                  height: headerH,
                  child: _header(player, isTurn, fontSize, innerW),
                ),
                // A column per resource: cards owned above, tokens held below.
                for (final r in Resource.values) ...[
                  Positioned(
                    left: pad + r.index * column + 2,
                    top: bodyY,
                    child: Semantics(
                      label:
                          '${player.name}: ${bonuses[r]} ${r.name} bonuses, '
                          '${player.tokens.colours[r]} ${r.name} tokens',
                      excludeSemantics: true,
                      child: BonusChip(
                        resource: r,
                        count: bonuses[r],
                        width: column - 4,
                        height: chipH,
                      ),
                    ),
                  ),
                  Positioned(
                    left: pad + r.index * column + (column - dot) / 2,
                    top: bodyY + chipH + 3,
                    child: ExcludeSemantics(
                      child: TokenDot.of(
                        r,
                        size: dot,
                        text: '${player.tokens.colours[r]}',
                        faded: player.tokens.colours[r] == 0,
                      ),
                    ),
                  ),
                ],
                Positioned(
                  left: pad + 5 * column + (column - dot) / 2,
                  top: bodyY + chipH + 3,
                  child: Semantics(
                    label: '${player.name}: ${player.tokens.wild} wild tokens',
                    excludeSemantics: true,
                    child: TokenDot.of(
                      null,
                      size: dot,
                      text: '${player.tokens.wild}',
                      faded: player.tokens.wild == 0,
                    ),
                  ),
                ),
                for (var slot = 0; slot < reserveLimit; slot++)
                  Positioned(
                    left: slotX + slot * (slotW + slotGap),
                    top: slotY,
                    width: slotW,
                    height: slotH,
                    child: _reservedSlot(player, slot, isTurn),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Who it is on the left; how much they hold and their points on the
  /// right. Both halves shrink to fit rather than push the other out.
  Widget _header(
    PlayerState player,
    bool isTurn,
    double fontSize,
    double width,
  ) {
    return Semantics(
      container: true,
      label:
          '${player.name}${isTurn ? ', to play' : ''}: '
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
                  if (isTurn)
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
                  for (final id in player.patrons)
                    Container(
                      margin: EdgeInsets.only(left: fontSize * 0.3),
                      padding: EdgeInsets.symmetric(
                        horizontal: fontSize * 0.25,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: textColour, width: 1.5),
                      ),
                      child: Text(
                        '${rules.data.patron(id).points}',
                        style: TextStyle(
                          fontSize: fontSize * 0.66,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: textColour,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(width: width * 0.03),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width * 0.4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                children: [
                  Text(
                    '${player.tokens.total}/$tokenLimit',
                    style: TextStyle(
                      fontSize: fontSize * 0.78,
                      color: dimTextColour,
                    ),
                  ),
                  SizedBox(width: fontSize * 0.6),
                  Text(
                    '${rules.points(player)} pts',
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
    return Tappable(
      label:
          '${player.name}: reserved card ${slot + 1}, '
          '${faceUp ? describeCard(card) : 'face down'}',
      onTap: isTurn && tap != null ? () => tap(slot) : null,
      child: faceUp ? CardFace(card) : CardBack(tier: card.tier),
    );
  }
}
