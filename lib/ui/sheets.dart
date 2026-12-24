import 'dart:math';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../game/game.dart';
import 'arrangement.dart';
import 'avatars.dart';
import 'board_layout.dart';
import 'controls.dart';
import 'looks/look.dart';
import 'looks/looks.dart';
import 'pieces.dart';
import 'pulse.dart';
import 'solids.dart';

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
            child: ColoredBox(color: lookOf(context).dimming),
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
                      return Drawn(
                        (look, canvas, size) =>
                            look.sheet(canvas, size, corner: unit * 4),
                        of: unit,
                        child: Padding(
                          // With room for a line round it.
                          padding: EdgeInsets.all(unit * 5 + 1.5),
                          child: builder(context, unit),
                        ),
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

/// Things to pick one of, in as many rows as lets them be the largest. All
/// have the same [shape], their width over their height, and are [gap] apart
/// where there is room for it.
class _Choices extends StatelessWidget {
  const _Choices({
    required this.gap,
    this.shape = 1,
    this.balanceRows = false,
    required this.choices,
  });

  final double gap;
  final double shape;
  final bool balanceRows;
  final List<Widget> choices;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final room = constraints.biggest;
      final gap = min(this.gap, room.width * 0.06);
      final count = choices.length;
      var perRow = count;
      var width = 0.0;
      for (var across = count; across > 0; across--) {
        final rows = (count / across).ceil();
        final fits = min(
          (room.width - (across - 1) * gap) / across,
          (room.height - (rows - 1) * gap) / rows * shape,
        );
        if (fits > width) (perRow, width) = (across, fits);
      }
      // When height limits the size, several column counts can tie. Keep
      // the same number of rows but avoid leaving a single sample on its own.
      if (balanceRows) {
        final rows = (count / perRow).ceil();
        perRow = (count / rows).ceil();
      }
      // A hair less, so that they fit however it is rounded.
      width = max(0, width - 0.01);
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: gap,
        children: [
          for (var i = 0; i < count; i += perRow)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: gap,
              children: [
                for (final choice in choices.skip(i).take(perRow))
                  SizedBox(width: width, height: width / shape, child: choice),
              ],
            ),
        ],
      );
    },
  );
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
    final look = lookOf(context);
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
            child: _Choices(
              gap: unit * 6,
              choices: [
                for (final patron in widget.patrons)
                  Tappable(
                    label: 'Choose patron: ${describePatron(patron, look)}',
                    onTap: () => setState(() => _chosen = patron.id),
                    child: PatronTile(patron, chosen: patron.id == _chosen),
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
              colour: lookOf(context).lesserWords,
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

/// The looks there are, each shown by a few pieces drawn in it. The one that
/// is tapped is what everything looks like from then on. For those that have
/// lights there is a list to choose from of how these go up and down.
class LooksSheet extends StatefulWidget {
  const LooksSheet({super.key, required this.data, required this.onClose});

  final GameData data;
  final VoidCallback onClose;

  @override
  State<LooksSheet> createState() => _LooksSheetState();
}

class _LooksSheetState extends State<LooksSheet> {
  /// Whether the list for the lights is open.
  bool _listing = false;

  @override
  void initState() {
    super.initState();
    // Until now only the one that is in use has had to have its pictures.
    for (final look in looks) {
      look.ready.then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = lookOf(context);
    final choose = LookScope.maybeOf(context)?.onChoose;
    final pulsing = Pulsing.maybeOf(context);
    final pulse = pulsing?.lights.pulse ?? Pulse.steady;
    void list(bool listing) => setState(() => _listing = listing);
    // Its room is kept where there are no lights, so that nothing moves when
    // one look is tried after another.
    Widget reach(double part) => pulsing != null && now.hasLights
        ? _ReachSlider(pulsing: pulsing, unit: part)
        : const SizedBox.expand();
    // A look may have none.
    final lit = now.hasLights;
    final cards = pulsing?.cards ?? false;
    Widget button(
      String label,
      VoidCallback onTap, {
      String? text,
      required IconData icon,
    }) => BoardButton(
      label: label,
      onTap: lit ? onTap : null,
      content: (ink, height) => Row(
        children: [
          Expanded(
            child: FitText(
              text ?? label,
              size: height * 0.42,
              colour: ink,
              bold: true,
              alignment: Alignment.centerLeft,
            ),
          ),
          Icon(icon, size: height * 0.6, color: ink),
        ],
      ),
    );
    final ways = button(
      'Lights: ${pulse.title}',
      () => list(true),
      icon: Icons.arrow_drop_down,
    );
    final cardsToo = button(
      'Lights on the cards too${lit && cards ? ', chosen' : ''}',
      () => pulsing?.onCards?.call(!cards),
      text: 'Cards too',
      icon: cards ? Icons.check_box : Icons.check_box_outline_blank,
    );
    return Sheet(
      width: 0.86,
      onDismiss: _listing ? () => list(false) : widget.onClose,
      builder: (context, unit) => LayoutBuilder(
        builder: (context, constraints) {
          // The words and the button are no larger than a sheet as narrow as
          // this one needs them. What is left goes to the looks.
          final part = min(unit, constraints.maxWidth / 75);
          final wide = constraints.maxWidth > constraints.maxHeight * 1.5;
          final window = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: part * 12,
                child: Row(
                  children: [
                    SizedBox(
                      width: part * 22,
                      child: FitText(
                        'Theme',
                        size: part * 6.5,
                        bold: true,
                        alignment: Alignment.centerLeft,
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: part * 3),
                        child: wide ? reach(part) : null,
                      ),
                    ),
                    SizedBox(width: part * 44, child: ways),
                    if (wide) ...[
                      SizedBox(width: part * 2),
                      SizedBox(width: part * 32, child: cardsToo),
                    ],
                  ],
                ),
              ),
              SizedBox(height: part * 3),
              if (!wide) ...[
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: part * 44,
                    height: part * 12,
                    child: cardsToo,
                  ),
                ),
                SizedBox(height: part * 3),
                SizedBox(height: part * 12, child: reach(part)),
                SizedBox(height: part * 3),
              ],
              Expanded(
                child: _Choices(
                  gap: part * 3,
                  shape: wide ? 1.8 : 1,
                  balanceRows: true,
                  choices: [
                    for (final look in looks)
                      Tappable(
                        label:
                            'Theme: ${look.name}'
                            '${look == now ? ', chosen' : ''}',
                        onTap: choose == null ? null : () => choose(look),
                        child: _LookSample(
                          look,
                          // Some looks differ in this resource alone.
                          card: widget.data.cards.lastWhere(
                            (card) => card.bonus == Resource.black,
                          ),
                          chosen: look == now,
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: part * 4),
              _Buttons(part, [
                BoardButton(
                  label: 'Back to game',
                  strong: true,
                  onTap: widget.onClose,
                ),
              ]),
            ],
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              window,
              if (_listing) ...[
                Positioned.fill(
                  child: BlockSemantics(
                    child: Tappable(
                      label: 'Close list',
                      onTap: () => list(false),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  width: min(constraints.maxWidth, part * 84),
                  child: _Pulses(
                    now: pulse,
                    reach: pulsing?.lights.reach ?? reachAtFirst,
                    unit: part,
                    onChoose: (pulse) {
                      list(false);
                      pulsing?.onChoose?.call(pulse);
                    },
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// How far down and how far up the lights in the tokens go. It is a slider with
/// two knobs, which are light bulbs, each as bright as it says.
class _ReachSlider extends StatefulWidget {
  const _ReachSlider({required this.pulsing, required this.unit});

  final PulseScope pulsing;
  final double unit;

  @override
  State<_ReachSlider> createState() => _ReachSliderState();
}

class _ReachSliderState extends State<_ReachSlider> {
  /// It goes in steps of so many percent.
  static const int _step = 5;

  /// Whether the knob that is being moved is the upper one, once that is known.
  bool? _upper;

  Reach get _reach => widget.pulsing.lights.reach;

  /// Moves one of the knobs, as far as the other.
  void _move(int to, {required bool upper}) {
    final (:least, :most) = _reach;
    final reach = upper
        ? (least: least, most: to.clamp(least, 100))
        : (least: to.clamp(0, most), most: most);
    if (reach == _reach) return;
    setState(() => widget.pulsing.lights.reach = reach);
    widget.pulsing.onReach?.call(reach);
  }

  /// Whether the upper knob is the nearer. While both are in the same place
  /// that depends on which way the finger goes.
  bool? _isUpper(int at) {
    final (:least, :most) = _reach;
    if (least == most) return at == most ? null : at > most;
    return (most - at).abs() <= (at - least).abs();
  }

  void _follow(int at) {
    _upper ??= _isUpper(at);
    if (_upper case final upper?) _move(at, upper: upper);
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.unit;
    final (:least, :most) = _reach;
    Widget figure(int percent) => SizedBox(
      width: unit * 13,
      child: FitText('$percent%', size: unit * 4.6, bold: true),
    );
    return Row(
      spacing: unit * 1.5,
      children: [
        figure(least),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final Size(:width, :height) = constraints.biggest;
              final across = unit * 9;
              final length = width - across;
              double at(int percent) => across / 2 + length * percent / 100;
              int percentAt(Offset place) =>
                  ((place.dx - across / 2) / length * 100 / _step).round() *
                  _step;
              final line = unit * 2.6;
              Widget track(double from, double to, {required bool marked}) =>
                  Positioned(
                    left: from,
                    width: to - from,
                    top: (height - line) / 2,
                    height: line,
                    child: Drawn(
                      (look, canvas, size) =>
                          look.panel(canvas, size, marked: marked),
                      of: marked,
                    ),
                  );
              Widget knob(int percent, {required bool upper}) => Positioned(
                left: at(percent) - across / 2,
                width: across,
                top: (height - across) / 2,
                height: across,
                child: Semantics(
                  container: true,
                  slider: true,
                  label: 'Lights at their ${upper ? 'brightest' : 'dimmest'}',
                  value: '$percent%',
                  increasedValue: '${min(percent + _step, 100)}%',
                  decreasedValue: '${max(percent - _step, 0)}%',
                  onIncrease: () => _move(percent + _step, upper: upper),
                  onDecrease: () => _move(percent - _step, upper: upper),
                  child: Pulsing(
                    Pulse.steady,
                    reach: (least: percent, most: percent),
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        const TokenLight(kind: wildKind),
                        TokenPiece(kind: wildKind, thickness: across * 0.12),
                      ],
                    ),
                  ),
                ),
              );
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                dragStartBehavior: DragStartBehavior.down,
                onTapUp: (tap) {
                  _upper = null;
                  _follow(percentAt(tap.localPosition));
                },
                onHorizontalDragStart: (drag) {
                  _upper = null;
                  _follow(percentAt(drag.localPosition));
                },
                onHorizontalDragUpdate: (drag) =>
                    _follow(percentAt(drag.localPosition)),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    track(0, width, marked: false),
                    track(at(least), at(most), marked: true),
                    knob(least, upper: false),
                    knob(most, upper: true),
                  ],
                ),
              );
            },
          ),
        ),
        figure(most),
      ],
    );
  }
}

/// The ways there are for the lights in the tokens to go up and down, one
/// under another. Beside its name each has a small token of every kind, whose
/// lights do just that.
class _Pulses extends StatelessWidget {
  const _Pulses({
    required this.now,
    required this.reach,
    required this.unit,
    required this.onChoose,
  });

  /// The one there is now.
  final Pulse now;

  /// How far down and up the lights go, here as in the game.
  final Reach reach;

  /// What everything in it is measured by. All of it is less than 90 of that
  /// high.
  final double unit;

  final ValueChanged<Pulse> onChoose;

  @override
  Widget build(BuildContext context) => Drawn(
    (look, canvas, size) => look.sheet(canvas, size, corner: unit * 3),
    of: unit,
    child: Padding(
      padding: EdgeInsets.all(unit * 2),
      child: Column(
        spacing: unit * 0.7,
        children: [
          for (final pulse in Pulse.values)
            Tappable(
              label: 'Lights: ${pulse.title}${pulse == now ? ', chosen' : ''}',
              onTap: () => onChoose(pulse),
              child: Drawn(
                (look, canvas, size) =>
                    look.panel(canvas, size, marked: pulse == now),
                of: pulse == now,
                child: Container(
                  height: unit * 9.8,
                  padding: EdgeInsets.symmetric(horizontal: unit * 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: FitText(
                          pulse.title,
                          size: unit * 4.4,
                          bold: true,
                          alignment: Alignment.centerLeft,
                        ),
                      ),
                      SizedBox(width: unit * 3),
                      Pulsing(
                        pulse,
                        reach: reach,
                        child: _allTokens(unit * 4.6),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  /// One of each kind in a row, each [across] wide.
  Widget _allTokens(double across) {
    const kinds = wildKind + 1;
    final from = across * 1.16;
    Widget placed(int kind, Widget child) => Positioned(
      left: from * kind,
      width: across,
      height: across,
      child: child,
    );
    return SizedBox(
      width: from * (kinds - 1) + across,
      height: across,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var kind = 0; kind < kinds; kind++)
            placed(kind, TokenLight(kind: kind)),
          for (var kind = 0; kind < kinds; kind++)
            placed(kind, TokenPiece(kind: kind, thickness: across * 0.12)),
        ],
      ),
    );
  }
}

/// A [card], some tokens and an avatar as they are in a look, with its name
/// under them. The frame round it is that of the look in use, and is marked
/// if this is the one.
class _LookSample extends StatelessWidget {
  const _LookSample(this.look, {required this.card, required this.chosen});

  final Look look;
  final GameCard card;
  final bool chosen;

  static const List<int> _tokens = [3, wildKind];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;
      final wide = w > h * 1.5;
      final edge = h * 0.035;
      final cardWidth = h * (wide ? 0.45 : 0.4);
      final avatar = h * (wide ? 0.5 : 0.31);
      final token = h * (wide ? 0.36 : 0.24);
      Widget placed(int i, Widget child) => Positioned(
        left: h * (wide ? 1.14 + 0.18 * i : 0.49 + 0.18 * i),
        top: h * (wide ? 0.09 + 0.17 * i : 0.4 + 0.03 * i),
        width: token,
        height: token,
        child: child,
      );
      return Drawn(
        (look, canvas, size) => look.panel(canvas, size, marked: chosen),
        of: chosen,
        child: Padding(
          padding: EdgeInsets.all(edge),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(edge),
            child: LookScope(
              look: look,
              child: DefaultTextStyle.merge(
                style: TextStyle(fontFamily: look.font),
                child: Backdrop(
                  child: Stack(
                    children: [
                      for (final (i, kind) in _tokens.indexed)
                        placed(i, TokenLight(kind: kind)),
                      Positioned(
                        left: h * 0.07,
                        top: h * (wide ? 0.045 : 0.075),
                        width: cardWidth,
                        height: cardWidth / cardShape,
                        child: CardPiece(
                          card: card,
                          tier: card.tier,
                          thickness: h * 0.012,
                        ),
                      ),
                      Positioned(
                        left: h * (wide ? 0.59 : 0.54),
                        top: h * (wide ? 0.1 : 0.05),
                        width: avatar,
                        height: avatar,
                        child: const AvatarDisc(avatar: 0),
                      ),
                      for (final (i, kind) in _tokens.indexed)
                        placed(
                          i,
                          TokenPiece(kind: kind, thickness: token * 0.12),
                        ),
                      Positioned(
                        left: edge,
                        right: edge,
                        bottom: edge,
                        height: h * 0.2,
                        child: Builder(
                          // What is behind everything can be a busy picture,
                          // so there is a line round the letters.
                          builder: (context) => FitText(
                            look.name,
                            size: h * (wide ? 0.18 : 0.14),
                            outline: look.ground,
                            bold: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
