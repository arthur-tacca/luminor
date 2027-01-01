import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'avatars.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'looks/look.dart';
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

  /// The reserved cards in the fan, by their ids, and whether each is there
  /// yet or still on its way.
  final List<({int id, bool landed})> reserved;

  @override
  bool operator ==(Object other) =>
      other is HandView &&
      other.marked == marked &&
      other.finished == finished &&
      other.place == place &&
      other.tokens == tokens &&
      other.bonuses == bonuses &&
      other.points == points &&
      listEquals(other.reserved, reserved);

  @override
  int get hashCode => Object.hash(
    marked,
    finished,
    place,
    tokens,
    bonuses,
    points,
    Object.hashAll(reserved),
  );
}

/// One player's hand: their avatar with their name over it and their reserved
/// cards held in front of it, and in symbols their points and the cards owned
/// and tokens held of each resource.
///
/// Every player's panel is always shown. The panel of the player to move
/// stands out, and their avatar with it; none of them ever moves. In the
/// final round the avatar of a player who has had their last turn says so,
/// and when the game is over each has the place that player is in.
///
/// Reserved cards are face down. The player whose turn it is taps their hand
/// to get them out and look at them, anywhere on it, since the cards are
/// small. Those they can afford stick up out of the fan a little. When the
/// game is over there is nothing left to hide, and everyone's can be got out.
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
    this.onTap,
  });

  final Rules rules;
  final GameState state;
  final int index;

  /// Which of the avatars this player goes by.
  final int avatar;
  final PanelLayout layout;
  final HandView view;

  /// The position of a reserved card that is in the staging area at the
  /// moment, and so is missing from the fan.
  final int? stagedSlot;

  /// Whether the other reserved cards are out to be looked at, and so are
  /// missing from it too.
  final bool showing;

  /// Called when the panel is tapped, or null if that does nothing.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(context);
    final player = state.players[index];
    final isTurn = index == state.current && !state.isOver;
    final bonuses = rules.bonuses(player);
    final wild = layout.tokens[wildKind];
    final ended = view.place;

    return GestureDetector(
      // Nothing under a panel can be tapped through it.
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onTap,
      // The panel is drawn under what is in it, and never moves it: pieces
      // fly to where the layout says the symbols are.
      child: Drawn(
        (look, canvas, size) => look.panel(canvas, size, marked: view.marked),
        of: view.marked,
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
            Positioned.fromRect(rect: layout.name, child: _name(player, look)),
            ..._reserved(player, isTurn),
            // These are over the cards, which are of no more use by then.
            if (ended != null)
              Positioned.fromRect(
                rect: layout.place,
                child: ExcludeSemantics(child: _Sign(ordinal(ended))),
              )
            else if (view.finished)
              Positioned.fromRect(
                rect: layout.finished,
                child: const ExcludeSemantics(child: _Sign('Finished')),
              ),
            // Who went first. When the game is over that could be taken for
            // the place they are in.
            if (index == state.firstPlayer && ended == null)
              Positioned.fromRect(
                rect: layout.first,
                child: const ExcludeSemantics(child: _Sign('1st')),
              ),
            Positioned.fromRect(
              rect: layout.points,
              child: ExcludeSemantics(child: _points(look)),
            ),
            // A column per resource: cards owned above, tokens held below.
            for (final r in Resource.values) ...[
              Positioned.fromRect(
                rect: layout.bonuses[r.index],
                child: Semantics(
                  label:
                      '${player.name}: ${bonuses[r]} ${look.wordFor(r)} '
                      'bonuses, ${player.tokens.colours[r]} '
                      '${look.wordFor(r)} tokens',
                  excludeSemantics: true,
                  child: BonusChip(
                    resource: r,
                    count: view.bonuses[r],
                    width: layout.bonuses[r.index].width,
                    height: layout.bonuses[r.index].height,
                    held: true,
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: layout.tokens[r.index],
                child: ExcludeSemantics(
                  child: TokenDot(
                    r,
                    size: layout.tokens[r.index].width,
                    text: '${view.tokens.colours[r]}',
                    faded: view.tokens.colours[r] == 0,
                    held: true,
                  ),
                ),
              ),
            ],
            Positioned.fromRect(
              rect: wild,
              child: Semantics(
                label: '${player.name}: ${player.tokens.wild} wild tokens',
                excludeSemantics: true,
                child: TokenDot(
                  null,
                  size: wild.width,
                  text: '${view.tokens.wild}',
                  faded: view.tokens.wild == 0,
                  held: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Whose hand it is. For a screen reader all of the hand is put into words
  /// here, but for the tokens and the reserved cards.
  Widget _name(PlayerState player, Look look) => Semantics(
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
        '${player.cards.length} cards, '
        '${player.patrons.length} ${look.patronWord}s',
    excludeSemantics: true,
    child: FitText(player.name, size: layout.name.height * 0.84, bold: true),
  );

  /// The points, on a dark tile of their own. The figures are as high as the
  /// tile lets them be: a line of text is higher than the figures in it, and
  /// is cut down to them.
  Widget _points(Look look) {
    final u = layout.unit;
    return Drawn(
      (look, canvas, size) =>
          look.points(canvas, size, corner: u * 0.3, marked: view.marked),
      of: (u, view.marked),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: u * 0.14, vertical: u * 0.16),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${view.points}',
            style: TextStyle(
              fontSize: u * 1.6,
              height: look.figureHeight,
              leadingDistribution: TextLeadingDistribution.even,
              fontWeight: FontWeight.w800,
              color: look.handPoints.colour,
            ),
          ),
        ),
      ),
    );
  }

  /// The reserved cards, held in front of the avatar.
  ///
  /// The cards that are drawn are those in the hand, which close up when one
  /// of them leaves. A screen reader is told of all that the player has
  /// reserved, wherever each is at the moment, from where it is when none is
  /// missing. It takes the highest first, so there they are all equally high,
  /// though in a fan of three the middle one is above the others.
  List<Widget> _reserved(PlayerState player, bool isTurn) {
    const slide = Duration(milliseconds: 200);
    final held = view.reserved;
    final count = player.reserved.length;
    final spots = [
      for (var i = 0; i < count; i++) layout.reserved(i, count).spot,
    ];
    final top = spots.fold(double.infinity, (y, spot) => min(y, spot.top));
    final bottom = spots.fold(0.0, (y, spot) => max(y, spot.bottom));
    // Tapping the only one there is when it is staged does nothing.
    bool canTap(int slot) =>
        onTap != null &&
        (isTurn || state.isOver) &&
        !(slot == stagedSlot && count == 1);
    return [
      for (final (i, (:id, :landed)) in held.indexed)
        // A card still on its way here is the player's already, and can be
        // tapped, but it is not drawn until it lands.
        if (landed)
          () {
            final (:spot, :tilt) = layout.reserved(i, held.length);
            return AnimatedPositioned.fromRect(
              key: ValueKey(id),
              rect: spot,
              duration: slide,
              curve: Curves.easeInOut,
              child: AnimatedRotation(
                turns: tilt / (2 * pi),
                duration: slide,
                curve: Curves.easeInOut,
                child: AnimatedSlide(
                  offset: Offset(
                    0,
                    _affordable(player.reserved.indexOf(id), isTurn)
                        ? -PanelLayout.reservedRise
                        : 0,
                  ),
                  duration: slide,
                  curve: Curves.easeInOut,
                  child: HeldCardBack(tier: rules.data.card(id).tier),
                ),
              ),
            );
          }(),
      // These are for a screen reader alone. A finger that is on one of them taps
      // the hand that they are in, which does the same.
      for (final (slot, spot) in spots.indexed)
        Positioned.fromRect(
          rect: Rect.fromLTRB(spot.left, top, spot.right, bottom),
          child: Semantics(
            container: true,
            button: canTap(slot),
            label:
                '${player.name}: reserved card ${slot + 1}, '
                '${slot == stagedSlot
                    ? 'staged'
                    : showing
                    ? 'out to look at'
                    : _affordable(slot, isTurn)
                    ? 'face down, can be bought'
                    : 'face down'}',
            onTap: canTap(slot) ? onTap : null,
            child: const SizedBox.expand(),
          ),
        ),
    ];
  }

  /// Whether the player to move is shown that they can afford that reserved
  /// card of theirs. They are once the move before theirs has been carried
  /// out.
  bool _affordable(int slot, bool isTurn) =>
      isTurn && view.marked && rules.whyNot(state, BuyReserved(slot)) == null;
}

/// Says something over a part of an avatar: that the player went first, or has
/// had their last turn, or which place they are in.
class _Sign extends StatelessWidget {
  const _Sign(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        return Drawn(
          (look, canvas, size) => look.sign(canvas, size),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: height * 0.2),
            child: FitText(words, size: height * 0.76, bold: true),
          ),
        );
      },
    );
  }
}
