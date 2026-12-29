import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../game/game.dart';
import '../board_layout.dart';
import '../draw_pile.dart';
import '../shade.dart';
import 'brushes.dart';

/// A long board of dark wood, laid across the planks beside the market. The draw piles
/// stand in three slots in it. Each has an edge of brass, and one can look a little way
/// into it.
class Rack {
  Rack(this.layout);

  final BoardLayout layout;

  // The light comes from the right, and from beyond the table.
  static const List<Color> _wood = [
    Color(0xFF704626),
    Color(0xFF85573A),
    Color(0xFF7C4F2E),
  ];
  static const Color _market = Color(0xFF9A6A42);
  static const Color _near = Color(0xFF55331A);
  static const Color _line = Color(0xFF2E1809);
  static const Color _shine = Color(0xFFE9BE88);

  static const Color _brass = Color(0xFFD0A047);
  static const Color _brassLit = Color(0xF2FFE6A3);
  static const Color _brassDark = Color(0xD97E5218);
  static const Color _round = Color(0xFF3F2609);

  /// The walls of a slot at the top, and how dark it is further down.
  static const Color _farWall = Color(0xFF3E2616);
  static const Color _leftWall = Color(0xFF4F321D);
  static const Color _deep = Color(0xFF140A05);

  late final double _unit = layout.card.width;

  /// How high it is over the table.
  late final double high = _unit * 0.04;

  /// The slots, tier 1 first. There is a little more room in them towards the viewer, for
  /// one to see that the pile goes on in there.
  late final List<Rect> _slots = [
    for (var tier = 1; tier <= tierCount; tier++)
      layout
          .deckSlot(tier)
          .expandToInclude(layout.deckSlot(tier).translate(0, _unit * 0.01)),
  ];

  /// All of it, as on a plan.
  late final Rect board = () {
    final Rect(:left, :top, :right, :bottom) = _slots.reduce(
      (all, slot) => all.expandToInclude(slot),
    );
    return Rect.fromLTRB(
      left - _unit * 0.085,
      top - _unit * 0.09,
      right + _unit * 0.065,
      bottom + _unit * 0.045,
    );
  }();

  /// The part of the screen in which one sees into the slot of a tier.
  Path opening(int tier) => (Path()..addRRect(_hole(tier))).transform(
    layout.camera.matrix
        .multiplied(Matrix4.translationValues(0, 0, high))
        .storage,
  );

  RRect _hole(int tier) => rounded(_slots[tier - 1], _unit * 0.035);

  void paint(Canvas canvas) {
    final camera = layout.camera;
    canvas.save();
    canvas.transform(camera.matrix.storage);
    final unit = layout.token;
    final Rect(:left, :top, :right, :bottom) = board;
    Shades([
      (
        shade: Shade.box(
          Rect.fromLTRB(left / unit, top / unit, right / unit, bottom / unit),
          high / unit,
        ),
        at: Offset.zero,
        above: 0,
      ),
    ], unit: unit).paint(canvas);
    canvas.restore();

    final line = stroke(max(0.7, _unit * 0.014), _line)
      ..strokeJoin = StrokeJoin.round;
    for (final side in Side.values) {
      canvas.drawPath(outlineOf(camera, side, board, high), line);
    }
    for (final (side, colour) in const [
      (Side.market, _market),
      (Side.near, _near),
    ]) {
      canvas.drawPath(
        outlineOf(camera, side, board, high),
        Paint()..color = colour,
      );
    }
    onSide(canvas, camera, Side.up, board, high, (size) {
      _grain(canvas, size);
      canvas.translate(-left, -top);
      for (var tier = 1; tier <= tierCount; tier++) {
        _edge(canvas, _hole(tier));
      }
    });
    for (var tier = 1; tier <= tierCount; tier++) {
      _inside(canvas, tier);
    }
  }

  /// The top of the board. The light catches its edges.
  void _grain(Canvas canvas, Size size) {
    final Size(:width, :height) = size;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(width, 0),
          _wood,
          const [0, 0.55, 1],
        ),
    );
    final random = Random(5);
    double any(double least, double most) =>
        least + (most - least) * random.nextDouble();
    for (var i = 0; i < 26; i++) {
      final from = Offset(width * any(0, 1), height * any(-0.2, 1));
      canvas.drawLine(
        from,
        from + Offset(_unit * any(-0.005, 0.005), height * any(0.15, 0.5)),
        stroke(
          _unit * any(0.004, 0.01),
          Color.fromRGBO(40, 20, 8, any(0.16, 0.36)),
        ),
      );
    }
    void shine(Offset from, Offset to, double strength) => canvas.drawLine(
      from,
      to,
      stroke(_unit * 0.024, _shine.withValues(alpha: strength)),
    );
    shine(Offset(width, 0), Offset(width, height), 0.85);
    shine(Offset.zero, Offset(width, 0), 0.85);
    shine(Offset(0, height), Offset(width, height), 0.45);
  }

  /// The edge of brass round a slot. It is round, so the light is on the side of it that
  /// looks up to the right.
  void _edge(Canvas canvas, RRect hole) {
    final edge = hole.inflate(_unit * 0.016);
    canvas.drawRRect(edge, stroke(_unit * 0.044, _round));
    canvas.drawRRect(edge, stroke(_unit * 0.03, _brass));
    final Rect(:center, :width) = edge.outerRect;
    canvas.drawRRect(
      edge.inflate(_unit * 0.0075),
      stroke(_unit * 0.013, _brass)
        ..shader = ui.Gradient.linear(
          center + Offset(width / 2, -width / 2),
          center + Offset(-width / 2, width / 2),
          const [_brassLit, _brassDark],
          const [0.35, 0.65],
        ),
    );
  }

  /// What one sees in there: the end of the slot, and the side of it that is away from the
  /// market. The other two cannot be seen from before the table.
  void _inside(Canvas canvas, int tier) {
    final seen = opening(tier);
    final Rect(:left, :top, :right, :bottom) = _slots[tier - 1];
    canvas.save();
    canvas.clipPath(seen);
    canvas.drawPath(seen, Paint()..color = _deep);
    for (final (side, wall, colour) in [
      (Side.market, Rect.fromLTRB(left, top, left, bottom), _leftWall),
      (Side.near, Rect.fromLTRB(left, top, right, top), _farWall),
    ]) {
      final low = layout.deckHigh - _unit;
      onSide(canvas, layout.camera, side, wall, high, from: low, (size) {
        final down = _unit * 0.28;
        canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset.zero,
              side == Side.near ? Offset(0, down) : Offset(down, 0),
              [colour, _deep],
            ),
        );
      });
    }
    canvas.restore();
  }
}
