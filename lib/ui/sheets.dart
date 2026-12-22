import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'controls.dart';
import 'palette.dart';
import 'pieces.dart';

/// A panel over the middle of the board, with the rest of the screen dimmed.
/// Tapping outside it calls [onDismiss], when there is one.
///
/// Moves are not made in sheets: those go through the staging area. Sheets are
/// for a choice of patrons, for the result and for the menu.
class Sheet extends StatelessWidget {
  const Sheet({
    super.key,
    required this.builder,
    this.onDismiss,
    this.width = 0.76,
    this.height = 0.88,
    this.shape,
  });

  /// Builds the contents. [unit] is one hundredth of the sheet's height, for
  /// sizing text and buttons.
  final Widget Function(BuildContext context, double unit) builder;
  final VoidCallback? onDismiss;

  /// The room it is given, as a share of the screen. It takes up all of that
  /// unless it has a [shape], its width over its height, to keep.
  final double width;
  final double height;
  final double? shape;

  @override
  Widget build(BuildContext context) {
    return BlockSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Tappable(
            label: onDismiss == null ? 'Dimmed board' : 'Close dialog',
            onTap: onDismiss,
            child: const ColoredBox(color: dimmingColour),
          ),
          Center(
            child: FractionallySizedBox(
              widthFactor: width,
              heightFactor: height,
              // Taps inside the panel must not fall through and dismiss it.
              child: _shaped(
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () {},
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final unit = constraints.maxHeight / 100;
                      return Container(
                        padding: EdgeInsets.all(unit * 5),
                        decoration: BoxDecoration(
                          color: panelColour,
                          borderRadius: BorderRadius.circular(unit * 4),
                          border: Border.all(color: cardLineColour, width: 1.5),
                        ),
                        child: builder(context, unit),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shaped(Widget panel) => shape == null
      ? panel
      : Center(
          child: AspectRatio(aspectRatio: shape!, child: panel),
        );
}

/// A line of buttons of equal width along the bottom of a sheet.
class _Buttons extends StatelessWidget {
  const _Buttons(this.unit, this.buttons, {this.height = 16});

  final double unit;

  /// How high they are, in units.
  final double height;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: unit * height,
      child: Row(
        children: [
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) SizedBox(width: unit * 3),
            Expanded(child: buttons[i]),
          ],
        ],
      ),
    );
  }
}

/// Shown when more than one patron qualifies: the player picks one.
class ChoosePatronSheet extends StatefulWidget {
  const ChoosePatronSheet({
    super.key,
    required this.player,
    required this.patrons,
    required this.onConfirm,
  });

  final PlayerState player;
  final List<Patron> patrons;
  final void Function(int patronId) onConfirm;

  @override
  State<ChoosePatronSheet> createState() => _ChoosePatronSheetState();
}

class _ChoosePatronSheetState extends State<ChoosePatronSheet> {
  int? _chosen;

  @override
  Widget build(BuildContext context) {
    return Sheet(
      builder: (context, unit) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: unit * 9,
            child: FitText(
              '${widget.player.name}: choose one patron',
              size: unit * 6.5,
              bold: true,
              alignment: Alignment.centerLeft,
            ),
          ),
          SizedBox(height: unit * 4),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => _tiles(
                constraints.biggest,
                min(unit * 6, constraints.maxWidth * 0.06),
              ),
            ),
          ),
          SizedBox(height: unit * 4),
          _Buttons(unit, [
            BoardButton(
              label: 'Take patron',
              strong: true,
              onTap: _chosen == null ? null : () => widget.onConfirm(_chosen!),
            ),
          ]),
        ],
      ),
    );
  }

  /// The tiles, [gap] apart, in as many rows as lets them be the largest.
  Widget _tiles(Size room, double gap) {
    final count = widget.patrons.length;
    var perRow = count;
    var side = 0.0;
    for (var across = count; across > 0; across--) {
      final rows = (count / across).ceil();
      final fits = min(
        (room.width - (across - 1) * gap) / across,
        (room.height - (rows - 1) * gap) / rows,
      );
      if (fits > side) (perRow, side) = (across, fits);
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: gap,
      children: [
        for (var i = 0; i < count; i += perRow)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: gap,
            children: [
              for (final patron in widget.patrons.skip(i).take(perRow))
                SizedBox.square(
                  // A hair less, so that they fit however it is rounded.
                  dimension: max(0, side - 0.01),
                  child: Tappable(
                    label: 'Choose patron: ${describePatron(patron)}',
                    onTap: () => setState(() => _chosen = patron.id),
                    child: PatronTile(patron, chosen: patron.id == _chosen),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Says that the game is over and who won. From here the players can leave,
/// or go back to the table to look at how it ended.
class GameOverSheet extends StatelessWidget {
  const GameOverSheet({
    super.key,
    required this.winners,
    required this.onExit,
    required this.onBack,
  });

  /// The names of those who won: more than one if they share it.
  final List<String> winners;
  final VoidCallback onExit;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final news = winners.length == 1
        ? '${winners.single} wins'
        : '${winners.sublist(0, winners.length - 1).join(', ')} and '
              '${winners.last} share the win';
    return Sheet(
      width: 0.9,
      height: 0.54,
      shape: 2,
      builder: (context, unit) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 2,
            child: FitText(
              'Game over',
              size: unit * 11,
              colour: dimTextColour,
              bold: true,
            ),
          ),
          Expanded(flex: 3, child: FitText(news, size: unit * 20, bold: true)),
          SizedBox(height: unit * 4),
          _Buttons(unit, height: 24, [
            BoardButton(label: 'Exit', onTap: onExit),
            BoardButton(label: 'Back to game', strong: true, onTap: onBack),
          ]),
        ],
      ),
    );
  }
}

/// The menu: taking the last move back, and leaving the game. A game that is
/// over is left without being asked whether it is to be abandoned.
class MenuSheet extends StatefulWidget {
  const MenuSheet({
    super.key,
    required this.over,
    required this.onUndo,
    required this.onLeave,
    required this.onClose,
  });

  /// Whether the game is over.
  final bool over;

  /// Takes the last move back, or null while there is none to take back.
  final VoidCallback? onUndo;
  final VoidCallback onLeave;
  final VoidCallback onClose;

  @override
  State<MenuSheet> createState() => _MenuSheetState();
}

class _MenuSheetState extends State<MenuSheet> {
  bool _leaving = false;

  @override
  Widget build(BuildContext context) {
    return Sheet(
      onDismiss: widget.onClose,
      width: 0.62,
      height: 0.68,
      builder: (context, unit) {
        Widget button(Widget child) => Padding(
          padding: EdgeInsets.symmetric(vertical: unit * 2.5),
          child: SizedBox(height: unit * 21, child: child),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: _leaving
              ? [
                  SizedBox(
                    height: unit * 18,
                    child: FitText(
                      'Abandon this game?',
                      size: unit * 10,
                      bold: true,
                    ),
                  ),
                  SizedBox(height: unit * 4),
                  button(
                    BoardButton(
                      label: 'Abandon game',
                      strong: true,
                      onTap: widget.onLeave,
                    ),
                  ),
                  button(
                    BoardButton(
                      label: 'Keep playing',
                      onTap: () => setState(() => _leaving = false),
                    ),
                  ),
                ]
              : [
                  button(
                    BoardButton(
                      label: 'Back to game',
                      strong: true,
                      onTap: widget.onClose,
                    ),
                  ),
                  button(
                    BoardButton(label: 'Undo last move', onTap: widget.onUndo),
                  ),
                  button(
                    widget.over
                        ? BoardButton(label: 'Exit', onTap: widget.onLeave)
                        : BoardButton(
                            label: 'New game',
                            onTap: () => setState(() => _leaving = true),
                          ),
                  ),
                ],
        );
      },
    );
  }
}
