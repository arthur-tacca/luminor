import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../board_layout.dart';
import '../draw_pile.dart';

/// A low tray of oak, which stands on the table and has a draw pile standing in it. It is
/// open at the top, and has a rail along the side towards the market.
class Tray {
  /// [wood] is paint that has the grain of it, which goes from left to right, or null while
  /// there is no picture of that.
  Tray(this.canvas, this.layout, this.tier, {required this.wood});

  /// How it stands on the table: the pile in it is all out, but for what the rail hides.
  static const Holding holding = (top: 1, rim: 0.13, wall: 0.045);

  final Canvas canvas;
  final BoardLayout layout;
  final int tier;
  final Paint? Function(Offset from, double across) wood;

  // The light comes from the right, and from beyond the table.
  static const Color _up = Color(0xFFD9AA6C);
  static const Color _market = Color(0xFFC79558);
  static const Color _near = Color(0xFFA5784A);
  static const Color _inside = Color(0xFF6B4629);
  static const Color _dark = Color(0xFF1E1008);
  static const Color _line = Color(0xFF4A3420);
  static const Color _shine = Color(0xFFF3D7A4);

  /// The fine dark line round it, and round the pile.
  static const Color outline = Color(0xBF4A3420);

  late final double _unit = layout.card.width;
  late final double _high = _unit * holding.rim;
  late final Rect _all = layout.holderOf(tier);
  late final Rect _pile = layout.decks[tier - 1];

  /// Between its back and its rail.
  late final double _left = _all.left + _unit * 0.03;
  late final double _right = _all.right - _unit * holding.wall;

  /// What is seen of it beyond the pile, and under that.
  void paintBehind() {
    final Rect(:left, :top, :right, :bottom) = _all;
    _pieces([
      (Side.up, _all, 0, _inside, 0),
      (
        Side.market,
        Rect.fromLTRB(left, _pile.top, _left, _pile.bottom),
        _high,
        _inside,
        0.4,
      ),
      (
        Side.near,
        Rect.fromLTRB(_left, top, _right, _pile.top),
        _high,
        Color.lerp(_near, _dark, 0.3)!,
        0.4,
      ),
    ]);
    _pieces([
      (Side.up, Rect.fromLTRB(left, top, _left, bottom), _high, _up, 0),
      (Side.up, Rect.fromLTRB(left, top, right, _pile.top), _high, _up, 0),
    ]);
  }

  /// What is before the pile.
  void paintBefore() {
    final Rect(:left, :top, :right, :bottom) = _all;
    final rail = Rect.fromLTRB(_right, top, right, bottom);
    final end = Rect.fromLTRB(left, _pile.bottom, right, bottom);
    _pieces([
      (Side.market, rail, _high, _market, 0.3),
      (Side.up, rail, _high, _up, 0),
      (Side.near, end, _high, _near, 0.25),
      (Side.up, end, _high, _up, 0),
    ]);
    // The light catches the edges.
    void shine(Offset a, Offset b, double low, double strength) =>
        canvas.drawLine(
          layout.camera.project(a, _high),
          layout.camera.project(b, low),
          Paint()
            ..strokeWidth = max(0.4, _unit * 0.012)
            ..strokeCap = StrokeCap.round
            ..color = _shine.withValues(alpha: strength),
        );
    shine(_all.topRight, _all.bottomRight, _high, 0.8);
    shine(_all.bottomLeft, _all.bottomRight, _high, 0.8);
    shine(_all.bottomRight, _all.bottomRight, 0, 0.35);
  }

  /// Sides of it with a dark line round all of them: which one, of what box and how high
  /// that is, in what colour, and how much darker it is at its foot.
  void _pieces(List<(Side, Rect, double, Color, double)> sides) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = max(0.9, _unit * 0.022)
      ..color = _line;
    for (final (side, under, to, _, _) in sides) {
      canvas.drawPath(outlineOf(layout.camera, side, under, to: to), pen);
    }
    for (final (side, under, to, colour, foot) in sides) {
      onSide(
        canvas,
        layout.camera,
        side,
        under,
        to: to,
        draw: (size) {
          final grain = wood(
            Offset(under.left * 1.7 + tier * 31, to * 2.3 + tier * 17),
            _unit * 1.1,
          );
          // The grain goes along each piece, and that is away from the viewer but for
          // the end of it.
          if (side != Side.near) {
            canvas.transform(_turned.storage);
            size = size.flipped;
          }
          canvas.drawRect(
            Offset.zero & size,
            grain == null
                ? (Paint()..color = colour)
                : (grain
                    ..colorFilter = ColorFilter.mode(
                      colour,
                      BlendMode.modulate,
                    )),
          );
          if (foot == 0) return;
          canvas.drawRect(
            Offset.zero & size,
            Paint()
              ..shader = ui.Gradient.linear(
                Offset.zero,
                Offset(0, size.height),
                [_dark.withValues(alpha: 0), _dark.withValues(alpha: foot)],
              ),
          );
        },
      );
    }
  }

  static final Matrix4 _turned = Matrix4(
    0,
    1,
    0,
    0, //
    1,
    0,
    0,
    0, //
    0,
    0,
    1,
    0, //
    0,
    0,
    0,
    1,
  );
}
