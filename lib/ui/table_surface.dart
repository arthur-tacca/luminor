import 'package:flutter/widgets.dart';

import 'board_layout.dart';
import 'looks/look.dart';

/// The table itself, with nothing on it: what the game is laid out on, with
/// marks where the draw piles, the market cards, the patrons and the tokens go. All
/// of it lies flat on the table and is seen through the camera, so its edges draw
/// together into the distance.
class TableSurface extends StatelessWidget {
  const TableSurface({super.key, required this.layout, required this.screen});

  final BoardLayout layout;

  /// The whole screen, from where the layout begins: a table can go on beyond that,
  /// round the notch of a phone.
  final Rect screen;

  @override
  Widget build(BuildContext context) => Still(
    (look, canvas, _) => look.table(canvas, layout, screen),
    of: (layout, screen),
    region: screen,
  );
}
