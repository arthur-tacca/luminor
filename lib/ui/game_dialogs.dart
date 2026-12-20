import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'palette.dart';
import 'pieces.dart';

/// A panel over the middle of the board, with the rest of the screen dimmed.
/// Tapping outside it calls [onDismiss], when there is one.
///
/// Moves are not made in sheets: those go through the staging area. Sheets are
/// for what interrupts a turn (too many tokens, a choice of patrons, nothing
/// to do), for the result and for the menu.
class Sheet extends StatelessWidget {
  const Sheet({
    super.key,
    required this.builder,
    this.onDismiss,
    this.width = 0.76,
    this.height = 0.88,
  });

  /// Builds the contents. [unit] is one hundredth of the sheet's height, for
  /// sizing text and buttons.
  final Widget Function(BuildContext context, double unit) builder;
  final VoidCallback? onDismiss;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return BlockSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Tappable(
            label: onDismiss == null ? 'Dimmed board' : 'Close dialog',
            onTap: onDismiss,
            child: const ColoredBox(color: Color(0xC0000000)),
          ),
          Center(
            child: FractionallySizedBox(
              widthFactor: width,
              heightFactor: height,
              // Taps inside the panel must not fall through and dismiss it.
              child: GestureDetector(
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
        ],
      ),
    );
  }
}

/// A line of buttons of equal width along the bottom of a sheet.
class _Buttons extends StatelessWidget {
  const _Buttons(this.unit, this.buttons);

  final double unit;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: unit * 16,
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

/// Shown when the current player holds too many tokens: they choose which to
/// give back.
class ReturnTokensSheet extends StatefulWidget {
  const ReturnTokensSheet({
    super.key,
    required this.player,
    required this.count,
    required this.onConfirm,
  });

  final PlayerState player;

  /// How many tokens must be given back.
  final int count;
  final void Function(Tokens tokens) onConfirm;

  @override
  State<ReturnTokensSheet> createState() => _ReturnTokensSheetState();
}

class _ReturnTokensSheetState extends State<ReturnTokensSheet> {
  Tokens _back = Tokens.none;

  /// Moves one token of a kind between the two rows. A null [resource] is a
  /// wild token.
  void _move(Resource? resource, int amount) {
    final one = resource == null
        ? Tokens(Counts.zero, amount)
        : Tokens(Counts.of(resource, amount));
    final next = _back + one;
    final kept = widget.player.tokens - next;
    final valid =
        next.total <= widget.count &&
        next.wild >= 0 &&
        kept.wild >= 0 &&
        Resource.values.every(
          (r) => next.colours[r] >= 0 && kept.colours[r] >= 0,
        );
    if (valid) setState(() => _back = next);
  }

  @override
  Widget build(BuildContext context) {
    final kept = widget.player.tokens - _back;
    final left = widget.count - _back.total;
    return Sheet(
      builder: (context, unit) {
        Widget row(String title, Tokens tokens, int amount) => Row(
          children: [
            SizedBox(
              width: unit * 34,
              child: FitText(
                title,
                size: unit * 6,
                colour: dimTextColour,
                alignment: Alignment.centerLeft,
              ),
            ),
            for (final kind in <Resource?>[...Resource.values, null])
              Expanded(
                child: Center(
                  child: Builder(
                    builder: (context) {
                      final n = kind == null
                          ? tokens.wild
                          : tokens.colours[kind];
                      return Tappable(
                        label: '$title: $n ${kind?.name ?? 'wild'}',
                        onTap: n > 0 ? () => _move(kind, amount) : null,
                        child: TokenDot.of(
                          kind,
                          size: unit * 17,
                          text: '$n',
                          faded: n == 0,
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: unit * 9,
              child: FitText(
                '${widget.player.name}: over $tokenLimit tokens, '
                'tap ${widget.count == 1 ? 'one' : '${widget.count}'} to give back',
                size: unit * 6.5,
                bold: true,
                alignment: Alignment.centerLeft,
              ),
            ),
            const Spacer(),
            row('Keeping', kept, 1),
            const Spacer(),
            row('Giving back', _back, -1),
            const Spacer(),
            _Buttons(unit, [
              BoardButton(
                label: 'Give back',
                text: left == 0 ? 'Give back' : 'Give back ($left more)',
                strong: true,
                onTap: left == 0 ? () => widget.onConfirm(_back) : null,
              ),
            ]),
          ],
        );
      },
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final patron in widget.patrons)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: unit * 3),
                    child: AspectRatio(
                      aspectRatio: 0.84,
                      child: Tappable(
                        label: 'Choose patron: ${describePatron(patron)}',
                        onTap: () => setState(() => _chosen = patron.id),
                        child: PatronTile(patron, chosen: patron.id == _chosen),
                      ),
                    ),
                  ),
              ],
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
}

/// A message with a single button.
class MessageSheet extends StatelessWidget {
  const MessageSheet({
    super.key,
    required this.message,
    required this.action,
    required this.onAction,
  });

  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Sheet(
      width: 0.6,
      height: 0.5,
      builder: (context, unit) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: FitText(message, size: unit * 12, bold: true)),
          _Buttons(unit * 1.6, [
            BoardButton(label: action, strong: true, onTap: onAction),
          ]),
        ],
      ),
    );
  }
}

/// The final standings.
class GameOverSheet extends StatelessWidget {
  const GameOverSheet({
    super.key,
    required this.rules,
    required this.state,
    required this.onPlayAgain,
    required this.onLeave,
  });

  final Rules rules;
  final GameState state;
  final VoidCallback onPlayAgain;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final winners = rules.winners(state);
    final order = [for (var i = 0; i < state.players.length; i++) i]
      ..sort((a, b) {
        final byPoints = rules
            .points(state.players[b])
            .compareTo(rules.points(state.players[a]));
        return byPoints != 0
            ? byPoints
            : state.players[a].cards.length.compareTo(
                state.players[b].cards.length,
              );
      });
    final names = [for (final i in winners) state.players[i].name];
    final headline = names.length == 1
        ? '${names.single} wins'
        : '${names.sublist(0, names.length - 1).join(', ')} and '
              '${names.last} share the win';

    return Sheet(
      builder: (context, unit) {
        Widget cell(
          String text, {
          int flex = 2,
          bool bold = false,
          bool dim = false,
        }) => Expanded(
          flex: flex,
          child: FitText(
            text,
            size: unit * 6,
            bold: bold,
            colour: dim ? dimTextColour : textColour,
            alignment: flex > 2 ? Alignment.centerLeft : Alignment.center,
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: unit * 12,
              child: FitText(
                headline,
                size: unit * 9,
                bold: true,
                colour: accentColour,
              ),
            ),
            SizedBox(height: unit * 2),
            SizedBox(
              height: unit * 7,
              child: Row(
                children: [
                  cell('', flex: 5),
                  cell('points', dim: true),
                  cell('cards', dim: true),
                  cell('patrons', dim: true),
                ],
              ),
            ),
            for (final i in order)
              Expanded(
                child: Semantics(
                  container: true,
                  label:
                      '${state.players[i].name}: '
                      '${rules.points(state.players[i])} points, '
                      '${state.players[i].cards.length} cards'
                      '${winners.contains(i) ? ', winner' : ''}',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      cell(
                        state.players[i].name,
                        flex: 5,
                        bold: winners.contains(i),
                      ),
                      cell(
                        '${rules.points(state.players[i])}',
                        bold: winners.contains(i),
                      ),
                      cell('${state.players[i].cards.length}'),
                      cell('${state.players[i].patrons.length}'),
                    ],
                  ),
                ),
              ),
            SizedBox(height: unit * 3),
            _Buttons(unit, [
              BoardButton(
                label: 'Play again',
                strong: true,
                onTap: onPlayAgain,
              ),
              BoardButton(label: 'Change players', onTap: onLeave),
            ]),
          ],
        );
      },
    );
  }
}

/// The menu: full screen, leaving the game, and for now the choice between
/// the ways of staging a move that are being tried out.
class MenuSheet extends StatefulWidget {
  const MenuSheet({
    super.key,
    required this.staging,
    required this.onStaging,
    required this.canGoFullScreen,
    required this.onFullScreen,
    required this.onLeave,
    required this.onClose,
  });

  /// Where a move is put together now, and what to call to change that.
  /// Without the second there is no choice to offer.
  final StagingStyle staging;
  final void Function(StagingStyle style)? onStaging;
  final bool canGoFullScreen;
  final VoidCallback onFullScreen;
  final VoidCallback onLeave;
  final VoidCallback onClose;

  @override
  State<MenuSheet> createState() => _MenuSheetState();
}

class _MenuSheetState extends State<MenuSheet> {
  bool _leaving = false;

  @override
  Widget build(BuildContext context) {
    final choose = widget.onStaging;
    return Sheet(
      onDismiss: widget.onClose,
      width: 0.62,
      height: 0.9,
      builder: (context, unit) {
        Widget button(Widget child) => Padding(
          padding: EdgeInsets.only(bottom: unit * 3.5),
          child: SizedBox(height: unit * 15, child: child),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: _leaving
              ? [
                  SizedBox(
                    height: unit * 14,
                    child: FitText(
                      'Abandon this game?',
                      size: unit * 8,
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
                  if (widget.canGoFullScreen)
                    button(
                      BoardButton(
                        label: 'Full screen',
                        onTap: widget.onFullScreen,
                      ),
                    ),
                  button(
                    BoardButton(
                      label: 'New game',
                      onTap: () => setState(() => _leaving = true),
                    ),
                  ),
                  if (choose != null) ...[
                    SizedBox(
                      height: unit * 7,
                      child: FitText(
                        'Where a move is staged (trying out)',
                        size: unit * 4.6,
                        colour: dimTextColour,
                      ),
                    ),
                    SizedBox(
                      height: unit * 13,
                      child: Row(
                        children: [
                          for (final style in StagingStyle.values) ...[
                            if (style.index > 0) SizedBox(width: unit * 2.5),
                            Expanded(
                              child: BoardButton(
                                label:
                                    'Staging: ${style.title}'
                                    '${style == widget.staging ? ', chosen' : ''}',
                                text: style.title,
                                strong: style == widget.staging,
                                onTap: () => choose(style),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
        );
      },
    );
  }
}
