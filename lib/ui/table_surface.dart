import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'board_layout.dart';
import 'palette.dart';
import 'solids.dart';

/// The table itself, with nothing on it: the cloth the game is laid out on,
/// faint marks where the decks, the market cards and the piles of tokens go,
/// and the mat of the staging area. All of it lies flat on the table and is
/// seen through the camera, so the edges of the cloth draw together into the
/// distance.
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

    // The mat lies on the cloth: a little lighter, with a stitched border.
    final mat = RRect.fromRectAndRadius(
      layout.mat,
      Radius.circular(layout.gap * 2),
    );
    canvas.drawRRect(
      mat.shift(lightSlant * 4),
      Paint()
        ..color = const Color(0x80000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawRRect(mat, Paint()..color = matColour);
    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = matLineColour;
    final inset = min(layout.gap * 0.55, layout.mat.shortestSide / 4);
    _dashed(canvas, Path()..addRRect(mat.deflate(inset)), stitch);
    canvas.drawRRect(cardShaped(layout.matCard), mark);
    canvas.restore();
  }

  /// Strokes [path] as a row of short dashes.
  void _dashed(Canvas canvas, Path path, Paint paint) {
    const dash = 4.0;
    const space = 3.0;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += dash + space) {
        canvas.drawPath(metric.extractPath(at, at + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SurfacePainter old) => !identical(old.layout, layout);
}
