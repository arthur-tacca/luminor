import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'game_controller.dart';
import 'palette.dart';
import 'pieces.dart';

/// The staging area: a tray off the table, in front of the player, on which
/// a move is put together before it is made.
///
/// Tokens tapped in the supply, or a card tapped in the market, on a deck or
/// among the player's own reserved cards, come to lie on it. Only what is
/// being acquired is put there: what a card costs is not. Beside the pieces
/// are the buttons that make the move. Tokens are taken; a card is bought or
/// reserved, and each of the two is there to be pressed when the rules allow
/// it. The cross puts everything back, and so does tapping what is staged.
///
/// This draws the tray, what is written on it, its buttons and the places
/// to tap. The pieces themselves are drawn with all the other loose pieces.
/// It fills the whole screen and puts its parts where the layout says the
/// staging area is.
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

  /// The player marked as the one to move, if anyone is: the tray is theirs
  /// until the mark passes on.
  final int? mover;

  /// Whether every piece is lying still. While some are on their way, the
  /// tray says nothing and does not ask for more.
  final bool atRest;

  @override
  Widget build(BuildContext context) {
    final state = game.state;
    final inside = layout.stage.deflate(layout.gap);
    final take = game.takeMove;
    final buy = game.buyMove;
    final reserve = game.reserveMove;
    void Function()? making(Move? move) =>
        move == null ? null : () => game.play(move);

    return Stack(
      children: [
        Positioned.fromRect(
          rect: layout.stage,
          child: CustomPaint(painter: _TrayPainter(layout.gap)),
        ),
        if (game.isStageEmpty) ...[
          // An empty tray says whose it is and what to do, once the table
          // has come to rest.
          if (atRest && mover != null && state.phase == Phase.action) ...[
            Positioned.fromRect(
              rect: Rect.fromLTWH(
                inside.left + layout.gap,
                inside.top,
                inside.width * 0.28,
                inside.height,
              ),
              child: FitText(
                state.players[mover!].name,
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
                'Tap tokens or a card',
                size: inside.height * 0.26,
                colour: dimTextColour,
              ),
            ),
          ],
        ] else ...[
          ..._staged(),
          Positioned.fromRect(
            rect: layout.cancel,
            child: BoardButton(
              label: 'Cancel move',
              icon: Icons.close,
              onTap: game.clearStage,
            ),
          ),
          if (game.stagedCard == null)
            Positioned.fromRect(
              rect: layout.take,
              child: BoardButton(
                label: 'Take',
                strong: true,
                onTap: making(take),
              ),
            )
          else ...[
            Positioned.fromRect(
              rect: layout.stageNote,
              child: FitText(
                game.stagedProblem ?? '',
                size: inside.height * 0.24,
                colour: dimTextColour,
                alignment: Alignment.centerLeft,
              ),
            ),
            // Whichever can be done is there to press. Buying is the one
            // marked out when both can.
            Positioned.fromRect(
              rect: layout.reserve,
              child: BoardButton(
                label: 'Reserve',
                strong: buy == null,
                onTap: making(reserve),
              ),
            ),
            Positioned.fromRect(
              rect: layout.buy,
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

  /// The places to tap on what is staged. Tapping any of it puts it back.
  List<Widget> _staged() {
    const nothing = SizedBox.expand();
    final id = game.stagedCardId;
    if (id == null) {
      final all = Tokens(game.picked);
      return [
        for (final r in Resource.values)
          for (var i = 0; i < game.picked[r]; i++)
            Positioned.fromRect(
              rect: layout.stagedToken(AmongStaged(r.index, i, all: all)),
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
        rect: layout.stageCard,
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

/// The tray itself: a little lighter than the table it lies in front of,
/// with a stitched border.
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

    // The stitching: a row of short dashes just inside the edge.
    const dash = 4.0;
    const space = 3.0;
    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = trayLineColour;
    final seam = Path()..addRRect(tray.deflate(gap * 0.55));
    for (final metric in seam.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += dash + space) {
        canvas.drawPath(metric.extractPath(at, at + dash), stitch);
      }
    }
  }

  @override
  bool shouldRepaint(_TrayPainter old) => old.gap != gap;
}
