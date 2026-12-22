import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'avatars.dart';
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
    required this.finished,
    this.place,
    required this.tokens,
    required this.bonuses,
    required this.points,
    required this.patrons,
    required this.reserved,
  });

  /// Whether this is the player marked as the one to move.
  final bool marked;

  /// Whether this player has had their last turn. Like the mark, it waits
  /// until that turn has been carried out on the table.
  final bool finished;

  /// Which place they are in once the game is over, and null until then.
  final int? place;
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
/// stands out, and their avatar with it; none of them ever moves. In the
/// final round the avatar of a player who has had their last turn says so,
/// and when the game is over each has the place that player is in.
///
/// Reserved cards lie face down. The player whose turn it is taps theirs to
/// get them out and look at them. Those of them they can afford are drawn a
/// little larger than the rest.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    super.key,
    required this.rules,
    required this.state,
    required this.index,
    required this.avatar,
    required this.layout,
    required this.view,
    this.stagedSlot,
    this.showing = false,
    this.onReservedTap,
    this.onTap,
  });

  final Rules rules;
  final GameState state;
  final int index;

  /// Which of [avatars] this player goes by.
  final int avatar;
  final PanelLayout layout;
  final HandView view;

  /// The position of a reserved card that is in the staging area at the
  /// moment, and so is missing from its slot.
  final int? stagedSlot;

  /// Whether the other reserved cards are out for this player to look at,
  /// and so are missing from theirs.
  final bool showing;

  /// Called when the player whose turn it is taps where their own reserved
  /// cards are: a card, an empty place, or anywhere around them.
  final VoidCallback? onReservedTap;

  /// Called when the panel is tapped anywhere else, whoever's it is, or null
  /// if that does nothing.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final player = state.players[index];
    final isTurn = index == state.current && !state.isOver;
    final bonuses = rules.bonuses(player);
    final wild = layout.tokens[wildKind];

    return GestureDetector(
      // Nothing under a panel can be tapped through it.
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onTap,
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
            Positioned.fromRect(
              rect: layout.avatar,
              child: ExcludeSemantics(
                child: AvatarDisc(
                  avatar: avatar,
                  marked: view.marked,
                  fill: 0.72,
                ),
              ),
            ),
            if (view.place case final place?)
              Positioned.fromRect(
                rect: layout.place,
                child: ExcludeSemantics(child: _Sign(ordinal(place))),
              )
            else if (view.finished)
              Positioned.fromRect(
                rect: layout.finished,
                child: const ExcludeSemantics(child: _Sign('Finished')),
              ),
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
            Positioned.fromRect(
              rect: layout.reservedArea,
              child: GestureDetector(
                // A tap that misses the cards counts as one on them. A screen
                // reader has the cards to go by, and is not told of this.
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: isTurn ? onReservedTap : null,
                child: Stack(
                  children: [
                    for (var slot = 0; slot < reserveLimit; slot++)
                      Positioned.fromRect(
                        rect: layout.reservedRoom[slot].shift(
                          -layout.reservedArea.topLeft,
                        ),
                        child: _reservedSlot(player, slot, isTurn),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Beside the avatar: whose hand it is, how much they hold and their
  /// points. In a tall panel the name has a line to itself, and otherwise
  /// all of it is in one, the name on the left and the rest on the right.
  /// Each part shrinks to fit rather than push another out.
  Widget _header(PlayerState player) {
    final tall = layout.shape == HandShape.tall;
    final fontSize = tall ? layout.unit * 0.62 : layout.header.height * 0.6;
    Widget part(Alignment alignment, List<Widget> children) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Row(children: children),
    );
    final name = part(Alignment.centerLeft, [
      Text(
        player.name,
        style: TextStyle(
          fontSize: fontSize,
          height: 1.1,
          fontWeight: FontWeight.w700,
          color: textColour,
        ),
      ),
      // Who went first. When the game is over that could be taken for the
      // place they are in.
      if (index == state.firstPlayer && view.place == null)
        Text(
          ' 1st',
          style: TextStyle(fontSize: fontSize * 0.7, color: dimTextColour),
        ),
    ]);
    final held = Text(
      '${view.tokens.total}/$tokenLimit',
      style: TextStyle(fontSize: fontSize * 0.78, color: dimTextColour),
    );
    final points = Text(
      '${view.points} pts',
      style: TextStyle(
        fontSize: fontSize * 1.08,
        height: 1.1,
        fontWeight: FontWeight.w800,
        color: textColour,
      ),
    );
    return Semantics(
      container: true,
      label:
          '${player.name}'
          '${view.marked
              ? ', to play'
              : view.place != null
              ? ', ${ordinal(view.place!)}'
              : view.finished
              ? ', finished'
              : ''}: '
          '${rules.points(player)} points, ${player.tokens.total} tokens, '
          '${player.cards.length} cards, ${player.patrons.length} patrons',
      excludeSemantics: true,
      child: tall
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: name),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: part(Alignment.centerLeft, [points])),
                      SizedBox(width: layout.unit * 0.15),
                      Flexible(child: part(Alignment.centerRight, [held])),
                    ],
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: name),
                SizedBox(width: layout.unit * 0.15),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: layout.header.width * 0.46,
                  ),
                  child: part(Alignment.centerRight, [
                    held,
                    SizedBox(width: fontSize * 0.5),
                    points,
                  ]),
                ),
              ],
            ),
    );
  }

  /// One of the places for reserved cards.
  Widget _reservedSlot(PlayerState player, int slot, bool isTurn) {
    Widget place(String what, {Widget? card, VoidCallback? onTap}) => Tappable(
      label: '${player.name}: $what',
      onTap: onTap,
      child: Center(
        child: SizedBox.fromSize(
          size: layout.reserved[slot].size,
          child: card ?? const _EmptyPlace(),
        ),
      ),
    );

    if (slot >= player.reserved.length) return place('empty reserved slot');
    final which = 'reserved card ${slot + 1}';
    final tap = isTurn ? onReservedTap : null;
    if (isTurn && slot == stagedSlot) {
      // Tapping it gets the others out, if there are any.
      return place(
        '$which, staged',
        onTap: player.reserved.length > 1 ? tap : null,
      );
    }
    if (isTurn && showing) return place('$which, out to look at', onTap: tap);

    // The player to move is shown which of their own they can afford, once
    // the move before theirs has been carried out.
    final affordable =
        isTurn && view.marked && rules.whyNot(state, BuyReserved(slot)) == null;
    final id = player.reserved[slot];
    return place(
      '$which, face down${affordable ? ', can be bought' : ''}',
      onTap: tap,
      // A card still on its way here is the player's already, and can be
      // tapped, but its place stays empty until it lands.
      card: view.reserved[slot] == id
          ? AnimatedScale(
              scale: affordable ? PanelLayout.reservedGrowth : 1,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: CardBack(tier: rules.data.card(id).tier),
            )
          : null,
    );
  }
}

/// The outline of a place for a reserved card, where none lies.
class _EmptyPlace extends StatelessWidget {
  const _EmptyPlace();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: panelLineColour, width: 1),
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// Says something over the foot of an avatar: that the player has had their
/// last turn, or which place they are in.
class _Sign extends StatelessWidget {
  const _Sign(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: tableShadeColour,
            borderRadius: BorderRadius.circular(height * 0.3),
            border: Border.all(color: cardLineColour),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: height * 0.2),
            child: FitText(words, size: height * 0.76, bold: true),
          ),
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
