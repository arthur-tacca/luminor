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
            child: const Dimness(),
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
    final (:asked, :button) = look.patronChoice;
    return Sheet(
      builder: (context, unit) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: unit * 9,
            child: FitText(
              '${widget.player.name}: $asked',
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
                    label:
                        'Choose ${look.patronWord}: '
                        '${describePatron(patron, look)}',
                    onTap: () => setState(() => _chosen = patron.id),
                    child: PatronTile(patron, chosen: patron.id == _chosen),
                  ),
              ],
            ),
          ),
          SizedBox(height: unit * 4),
          _Buttons(unit, [
            BoardButton(
              label: button,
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
    required this.players,
    required this.onExit,
    required this.onBack,
  });

  /// The names of those who won: more than one if they share the first place,
  /// which is a draw between them.
  final List<String> winners;

  /// How many played.
  final int players;
  final VoidCallback onExit;
  final VoidCallback onBack;

  /// Who won, in a few words. A draw between all who played names nobody:
  /// between two there is nothing else to say of it, and four names in a line
  /// could hardly be read.
  String get _news {
    if (winners.length == 1) return '${winners.single} wins';
    if (winners.length == players) {
      return players == 2 ? 'Draw' : 'Everyone draws';
    }
    final others = winners.sublist(0, winners.length - 1).join(', ');
    return '$others and ${winners.last} draw';
  }

  @override
  Widget build(BuildContext context) {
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
          Expanded(flex: 3, child: FitText(_news, size: unit * 20, bold: true)),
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

  static const _back = 'Back to game';
  static const _undo = 'Undo last move';
  static const _new = 'New game';
  static const _abandon = 'Abandon game';
  static const _keep = 'Keep playing';

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // On an upright screen it is wider, and only as high as goes with that.
      // With its share of the height the buttons would be nearly as high as
      // they are wide.
      final upright = constraints.maxHeight > constraints.maxWidth;
      return Sheet(
        onDismiss: widget.onClose,
        width: upright ? 0.86 : 0.62,
        height: 0.68,
        shape: upright ? 1.3 : null,
        builder: (context, unit) {
          Widget button(
            String label,
            VoidCallback? onTap, {
            bool strong = false,
          }) => Padding(
            padding: EdgeInsets.symmetric(vertical: unit * 2.5),
            child: SizedBox(
              height: unit * 21,
              child: BoardButton(
                label: label,
                strong: strong,
                onTap: onTap,
                alike: const [_back, _undo, _new, _abandon, _keep],
              ),
            ),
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
                    button(_abandon, widget.onLeave, strong: true),
                    button(_keep, () => setState(() => _leaving = false)),
                  ]
                : [
                    button(_back, widget.onClose, strong: true),
                    button(_undo, widget.onUndo),
                    widget.over
                        ? button('Exit', widget.onLeave)
                        : button(_new, () => setState(() => _leaving = true)),
                  ],
          );
        },
      );
    },
  );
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
    // Until now only the one that is in use has had to have its pictures. One
    // that was left short of some is asked for those again.
    for (final look in looks) {
      look.isReady ? look.again() : look.ready;
    }
    Look.arrivals.addListener(_drawAgain);
  }

  @override
  void dispose() {
    Look.arrivals.removeListener(_drawAgain);
    super.dispose();
  }

  void _drawAgain() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final now = lookOf(context);
    final choose = LookScope.maybeOf(context)?.onChoose;
    final pulsing = Pulsing.maybeOf(context);
    final pulse = pulsing?.lights.pulse ?? Pulse.steady;
    void list(bool listing) => setState(() => _listing = listing);
    // A look may have none.
    final lit = now.hasLights;
    // The room of the sliders is kept then, so that nothing moves when one look
    // is tried after another.
    Widget reach(double part) => pulsing != null && lit
        ? _ReachSlider(pulsing: pulsing, unit: part)
        : const SizedBox.expand();
    final flickers = pulse == Pulse.flickering;
    Widget flicker(double part) => pulsing != null && lit
        ? _FlickerSlider(pulsing: pulsing, unit: part)
        : const SizedBox.expand();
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
          final across = constraints.maxWidth / part;
          // On an upright screen everything has a line of its own. Otherwise
          // both buttons are beside the title, if need be smaller. The first
          // slider is between them where it can be long enough there.
          final upright = constraints.maxHeight > constraints.maxWidth * 1.5;
          final wide = across > 155;
          final share = upright ? 1.0 : min(1.0, (across - 27) / 76);
          Widget line(double height, Widget child, {double left = 0}) =>
              SizedBox(
                height: part * height,
                child: Padding(
                  padding: EdgeInsets.only(left: part * left),
                  child: child,
                ),
              );
          final gap = SizedBox(height: part * 3);
          final window = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              line(
                12,
                Row(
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
                    SizedBox(width: part * 44 * share, child: ways),
                    if (!upright) ...[
                      SizedBox(width: part * 2),
                      SizedBox(width: part * 32 * share, child: cardsToo),
                    ],
                  ],
                ),
              ),
              if (upright) ...[
                gap,
                line(12, cardsToo, left: across - 44),
                gap,
                line(12, reach(part)),
                if (flickers) ...[gap, line(12, flicker(part))],
              ] else ...[
                if (!wide) ...[
                  SizedBox(height: part * 2),
                  line(11, reach(part)),
                ],
                if (flickers) line(11, flicker(part), left: wide ? 25 : 0),
              ],
              gap,
              Expanded(
                child: _Choices(
                  gap: part * 3,
                  shape: upright ? 1 : 1.8,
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
                    flicker: pulsing?.lights.flicker ?? flickerAtFirst,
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
    _Knob knob(int percent, {required bool upper}) => (
      label: 'Lights at their ${upper ? 'brightest' : 'dimmest'}',
      at: percent,
      onMove: (to) => _move(to, upper: upper),
      lit: (bulb) => Pulsing(
        Pulse.steady,
        reach: (least: percent, most: percent),
        child: bulb,
      ),
    );
    return Row(
      spacing: unit * 1.5,
      children: [
        _SliderFigure('$least%', unit: unit),
        Expanded(
          child: _Slider(
            unit: unit,
            least: 0,
            most: 100,
            step: _step,
            say: (percent) => '$percent%',
            marked: (least, most),
            knobs: [knob(least, upper: false), knob(most, upper: true)],
            onTouch: (at, {required first}) {
              if (first) _upper = null;
              _follow(at);
            },
          ),
        ),
        _SliderFigure('$most%', unit: unit),
      ],
    );
  }
}

/// How quickly the lights flicker. The bulb on it does so with all the others.
class _FlickerSlider extends StatefulWidget {
  const _FlickerSlider({required this.pulsing, required this.unit});

  final PulseScope pulsing;
  final double unit;

  @override
  State<_FlickerSlider> createState() => _FlickerSliderState();
}

class _FlickerSliderState extends State<_FlickerSlider> {
  void _move(int to) {
    final lights = widget.pulsing.lights;
    final flicker = to.clamp(slowestFlicker, quickestFlicker);
    if (flicker == lights.flicker) return;
    setState(() => lights.flicker = flicker);
    widget.pulsing.onFlicker?.call(flicker);
  }

  static String _say(int flicker) => '${(flicker / 10).toStringAsFixed(1)} Hz';

  @override
  Widget build(BuildContext context) {
    final unit = widget.unit;
    final flicker = widget.pulsing.lights.flicker;
    return Row(
      spacing: unit * 1.5,
      children: [
        _SliderFigure(_say(flicker), unit: unit),
        Expanded(
          child: _Slider(
            unit: unit,
            least: slowestFlicker,
            most: quickestFlicker,
            step: 1,
            say: _say,
            marked: (slowestFlicker, flicker),
            knobs: [
              (
                label: 'Flicker',
                at: flicker,
                onMove: _move,
                lit: (bulb) => bulb,
              ),
            ],
            onTouch: (at, {required first}) => _move(at),
          ),
        ),
      ],
    );
  }
}

/// What a slider is set to, beside it.
class _SliderFigure extends StatelessWidget {
  const _SliderFigure(this.text, {required this.unit});

  final String text;
  final double unit;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: unit * 13,
    child: FitText(text, size: unit * 4.6, bold: true),
  );
}

/// A knob of a slider: what a screen reader calls it, where it is, what moves
/// it to another place, and how the light bulb that it is gets its light.
typedef _Knob = ({
  String label,
  int at,
  ValueChanged<int> onMove,
  Widget Function(Widget bulb) lit,
});

/// A line with light bulbs on it, which can be dragged along it.
class _Slider extends StatelessWidget {
  const _Slider({
    required this.unit,
    required this.least,
    required this.most,
    required this.step,
    required this.say,
    required this.marked,
    required this.knobs,
    required this.onTouch,
  });

  /// What everything on it is measured by.
  final double unit;

  /// From where to where it goes, in which steps, and what those are called.
  final int least;
  final int most;
  final int step;
  final String Function(int at) say;

  /// The part of it that is marked.
  final (int, int) marked;
  final List<_Knob> knobs;

  /// Is told where a finger is on it, and whether it has only just come down.
  final void Function(int at, {required bool first}) onTouch;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final Size(:width, :height) = constraints.biggest;
      final across = unit * 9;
      final length = width - across;
      double placeOf(int at) =>
          across / 2 + length * (at - least) / (most - least);
      void touch(Offset place, {bool first = false}) {
        final share = (place.dx - across / 2) / length;
        final steps = (share * (most - least) / step).round();
        onTouch(least + steps * step, first: first);
      }

      final line = unit * 2.6;
      Widget track(double from, double to, {required bool marked}) =>
          Positioned(
            left: from,
            width: to - from,
            top: (height - line) / 2,
            height: line,
            child: Drawn(
              (look, canvas, size) => look.panel(canvas, size, marked: marked),
              of: marked,
            ),
          );
      Widget placed(_Knob knob) => Positioned(
        left: placeOf(knob.at) - across / 2,
        width: across,
        top: (height - across) / 2,
        height: across,
        child: Semantics(
          container: true,
          slider: true,
          label: knob.label,
          value: say(knob.at),
          increasedValue: say(min(knob.at + step, most)),
          decreasedValue: say(max(knob.at - step, least)),
          onIncrease: () => knob.onMove(knob.at + step),
          onDecrease: () => knob.onMove(knob.at - step),
          child: knob.lit(
            Stack(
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
      // At its end it is marked as far as the line goes, beyond where a knob can
      // be.
      final from = marked.$1 == least ? 0.0 : placeOf(marked.$1);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        dragStartBehavior: DragStartBehavior.down,
        onTapUp: (tap) => touch(tap.localPosition, first: true),
        onHorizontalDragStart: (drag) => touch(drag.localPosition, first: true),
        onHorizontalDragUpdate: (drag) => touch(drag.localPosition),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            track(0, width, marked: false),
            track(from, placeOf(marked.$2), marked: true),
            for (final knob in knobs) placed(knob),
          ],
        ),
      );
    },
  );
}

/// The ways there are for the lights in the tokens to go up and down, one
/// under another. Beside its name each has a small token of every kind, whose
/// lights do just that.
class _Pulses extends StatelessWidget {
  const _Pulses({
    required this.now,
    required this.reach,
    required this.flicker,
    required this.unit,
    required this.onChoose,
  });

  /// The one there is now.
  final Pulse now;

  /// How far down and up the lights go, and how quickly they flicker, here as
  /// in the game.
  final Reach reach;
  final int flicker;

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
                        flicker: flicker,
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
