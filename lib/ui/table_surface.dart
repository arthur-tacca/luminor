import 'package:flutter/widgets.dart';

import 'board_layout.dart';
import 'looks/look.dart';

/// The table itself, with nothing on it: what the game is laid out on, with
/// marks where the decks, the market cards, the patrons and the piles of
/// tokens go. All of it lies flat on the table and is seen through the
/// camera, so its edges draw together into the distance.
class TableSurface extends StatelessWidget {
  const TableSurface({super.key, required this.layout});

  final BoardLayout layout;

  @override
  Widget build(BuildContext context) =>
      Still((look, canvas, size) => look.table(canvas, layout), of: layout);
}
