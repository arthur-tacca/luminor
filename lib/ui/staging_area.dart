import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'game_controller.dart';
import 'palette.dart';
import 'pieces.dart';

/// The staging area: where a move is put together before it is made. It is
/// off the table, and the layout says where: beside the hand of the player
/// to move, or on a tray of its own (see [StagingStyle]).
///
/// Tokens tapped in the supply, or a card tapped in the market, on a deck or
/// among the player's own reserved cards, come to lie there. Only what is
/// being acquired is staged: what a card costs is not. With the pieces are
/// the buttons that make the move. Tokens are taken; a card is bought or
/// reserved, and each of the two is there to be pressed when the rules allow
/// it. The cross puts everything back, and so does tapping what is staged.
///
/// This draws what is behind the pieces, what is written there, the buttons
/// and the places to tap. The pieces themselves are drawn with all the other
/// loose pieces. It fills the whole screen and puts its parts where the
/// layout says they go.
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

  /// The player marked as the one to move, if anyone is: the staging area
  /// is theirs until the mark passes on.
  final int? mover;

  /// Whether every piece is lying still. While some are on their way, the
  /// staging area says nothing and does not ask for more.
  final bool atRest;

  @override
  Widget build(BuildContext context) {
    final state = game.state;
    final gap = layout.gap;
    final tray = layout.tray;
    // What is staged is the current player's. An empty staging area invites
    // the player who is marked, once the table has come to rest.
    final spots = layout.stages[state.current];
    final invited = game.isStageEmpty && atRest && state.phase == Phase.action
        ? mover
        : null;
    final take = game.takeMove;
    final buy = game.buyMove;
    final reserve = game.reserveMove;
    void Function()? making(Move? move) =>
        move == null ? null : () => game.play(move);

    return Stack(
      children: [
        if (tray != null)
          Positioned.fromRect(
            rect: tray,
            child: CustomPaint(painter: _TrayPainter(gap)),
          ),
        if (invited != null)
          ..._invitation(state.players[invited].name, invited),
        if (!game.isStageEmpty) ...[
          if (layout.stagesOverTable)
            // Over the table, what is staged has a plate behind it: it
            // hides what lies underneath, and takes the taps meant for it.
            Positioned.fromRect(
              rect: spots.bounds,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: () {},
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: backgroundColour.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(gap * 2),
                    border: Border.all(color: panelLineColour, width: 1.5),
                    boxShadow: const [
                      BoxShadow(color: Color(0xA0000000), blurRadius: 8),
                    ],
                  ),
                ),
              ),
            ),
          ..._staged(spots),
          Positioned.fromRect(
            rect: spots.cancel,
            child: BoardButton(
              label: 'Cancel move',
              icon: Icons.close,
              onTap: game.clearStage,
            ),
          ),
          if (game.stagedCard == null)
            Positioned.fromRect(
              rect: spots.take,
              child: BoardButton(
                label: 'Take',
                strong: true,
                onTap: making(take),
              ),
            )
          else if (game.stagedProblem case final problem?)
            // Nothing can be done with the card: in place of the buttons
            // is the reason, and only the cross is left.
            Positioned.fromRect(
              rect: spots.take,
              child: Center(
                child: Text(
                  problem,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.fade,
                  style: TextStyle(
                    fontSize: min(
                      spots.take.height * 0.26,
                      spots.take.width * 0.15,
                    ).clamp(9, 20),
                    height: 1.2,
                    color: dimTextColour,
                  ),
                ),
              ),
            )
          else ...[
            // Whichever can be done is there to press. Buying is the one
            // marked out when both can.
            Positioned.fromRect(
              rect: spots.reserve,
              child: BoardButton(
                label: 'Reserve',
                strong: buy == null,
                onTap: making(reserve),
              ),
            ),
            Positioned.fromRect(
              rect: spots.buy,
              child: BoardButton(
                label: 'Buy',
                strong: true,
                onTap: making(buy),
              ),
            ),
          ],
        ],
      ],
    );
  }

  /// What an empty staging area shows to the [player] invited to fill it.
  List<Widget> _invitation(String name, int player) {
    const hint = 'Tap tokens or a card';
    final tray = layout.tray;
    if (tray != null) {
      // A tray says whose it is and what to do.
      final inside = tray.deflate(layout.gap);
      return [
        Positioned.fromRect(
          rect: Rect.fromLTWH(
            inside.left + layout.gap,
            inside.top,
            inside.width * 0.28,
            inside.height,
          ),
          child: FitText(
            name,
            size: inside.height * 0.3,
            bold: true,
            alignment: Alignment.centerLeft,
          ),
        ),
        Positioned.fromRect(
          rect: Rect.fromCenter(
            center: inside.center,
            width: inside.width * 0.4,
            height: inside.height,
          ),
          child: FitText(
            hint,
            size: inside.height * 0.26,
            colour: dimTextColour,
          ),
        ),
      ];
    }
    // Over the table there is nowhere to write anything.
    if (layout.stagesOverTable) return const [];
    // Beside a hand, the place where a card will lie is marked out, with
    // what to do written in it. Whose it is shows from where it is.
    final spot = layout.stages[player].card;
    return [
      Positioned.fromRect(
        rect: spot,
        child: CustomPaint(
          painter: _SpotPainter(spot.width * 0.08),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(spot.width * 0.1),
              child: Text(
                hint,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: max(9, spot.width * 0.15),
                  height: 1.2,
                  color: dimTextColour,
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  /// The places to tap on what is staged. Tapping any of it puts it back.
  List<Widget> _staged(StageSpots spots) {
    const nothing = SizedBox.expand();
    final id = game.stagedCardId;
    if (id == null) {
      var position = 0;
      return [
        for (final r in Resource.values)
          for (var i = 0; i < game.picked[r]; i++)
            Positioned.fromRect(
              rect: spots.tokens[min(position++, spots.tokens.length - 1)],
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
        rect: spots.card,
        child: Tappable(
          label: unseen
              ? 'Staged: unseen tier ${card.tier} card'
              : 'Staged: ${describeCard(card)}',
          onTap: game.clearStage,
          child: nothing,
        ),
      ),
    ];
  }
}

/// Strokes [path] as a row of short dashes, like stitching.
void _stitch(Canvas canvas, Path path, Color colour) {
  const dash = 4.0;
  const space = 3.0;
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = colour;
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += dash + space) {
      canvas.drawPath(metric.extractPath(at, at + dash), paint);
    }
  }
}

/// A tray: a little lighter than the table it lies in front of, with a
/// stitched border.
class _TrayPainter extends CustomPainter {
  _TrayPainter(this.gap);

  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final tray = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(gap * 2),
    );
    canvas.drawRRect(
      tray.shift(lightSlant * 4),
      Paint()
        ..color = const Color(0x80000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawRRect(tray, Paint()..color = trayColour);
    _stitch(canvas, Path()..addRRect(tray.deflate(gap * 0.55)), trayLineColour);
  }

  @override
  bool shouldRepaint(_TrayPainter old) => old.gap != gap;
}

/// The outline of the place where a card will lie.
class _SpotPainter extends CustomPainter {
  _SpotPainter(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final spot = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      Radius.circular(radius),
    );
    _stitch(canvas, Path()..addRRect(spot), trayLineColour);
  }

  @override
  bool shouldRepaint(_SpotPainter old) => old.radius != radius;
}
