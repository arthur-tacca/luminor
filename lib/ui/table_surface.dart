import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'palette.dart';
import 'solids.dart';

/// The table itself, with nothing on it: the cloth the game is laid out on,
/// with faint marks where the decks, the market cards, the patrons and the
/// piles of tokens go. All of it lies flat on the table and is seen through
/// the camera, so the edges of the cloth draw together into the distance.
class TableSurface extends StatelessWidget {
  const TableSurface({super.key, required this.layout});

  final BoardLayout layout;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(painter: _SurfacePainter(layout), size: Size.infinite),
    );
  }
}

class _SurfacePainter extends CustomPainter {
  _SurfacePainter(this.layout);

  final BoardLayout layout;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = tableShadeColour);
    canvas.save();
    canvas.transform(layout.camera.matrix.storage);

    // The cloth, a little larger than what lies on it, lit from above the
    // middle.
    final cloth = layout.table.inflate(layout.gap * 1.5);
    final edge = RRect.fromRectAndRadius(
      cloth,
      Radius.circular(layout.gap * 3),
    );
    canvas.drawRRect(
      edge,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.2),
          radius: 0.85,
          colors: [tableColour, tableEdgeColour],
        ).createShader(cloth),
    );

    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = markColour;
    canvas.drawRRect(edge.deflate(0.5), mark);
    RRect cardShaped(Rect place) => RRect.fromRectAndRadius(
      place.deflate(1.5),
      Radius.circular(place.width * CardPiece.roundness),
    );
    for (var tier = 0; tier < tierCount; tier++) {
      canvas.drawRRect(cardShaped(layout.decks[tier]), mark);
      for (final slot in layout.cards[tier]) {
        canvas.drawRRect(cardShaped(slot), mark);
      }
    }
    for (var kind = 0; kind < tokenKinds; kind++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: layout.piles[kind].center,
          width: layout.token,
          height: layout.token,
        ).deflate(1.5),
        mark,
      );
    }

    for (final patron in layout.patrons) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          patron.deflate(1.5),
          Radius.circular(patron.shortestSide * TilePiece.roundness),
        ),
        mark,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SurfacePainter old) => !identical(old.layout, layout);
}
