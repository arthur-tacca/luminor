import 'package:material_ui/material_ui.dart';

import 'palette.dart';
import 'pieces.dart';

/// The longest name a player can enter.
const int maxNameLength = 12;

/// Where a game is set up: how many players, their names, listed one under
/// another in turn order, and who goes first.
///
/// After each name is that player's place in the turn order, and over those
/// a die. While the die is chosen the places are not known, and who goes
/// first is drawn at random when the game starts. Tapping a place makes that
/// player the first, and the others follow round the list.
///
/// This is the one screen with anything to type, so the one an on-screen
/// keyboard comes up over. On a phone on its side that leaves a strip not
/// much higher than one name box. The screen is laid out in the strip, and
/// moves by itself so that the name being typed is in it.
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    required this.playerCounts,
    required this.names,
    required this.buildStamp,
    required this.canResume,
    required this.onStart,
    required this.onResume,
  });

  /// The numbers of players a game can have, smallest first.
  final List<int> playerCounts;

  /// The names used last time, in turn order. Its length is the number of
  /// players last time.
  final List<String> names;

  /// Identifies the build, so that it is plain which version is running.
  final String buildStamp;

  /// Whether an unfinished game is waiting to be picked up.
  final bool canResume;

  /// Starts a game for [names], in turn order. [first] is the place in that
  /// list of the player chosen to go first, or null where that is to be
  /// drawn at random.
  final void Function(List<String> names, int? first) onStart;
  final VoidCallback onResume;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late int _count = widget.playerCounts.contains(widget.names.length)
      ? widget.names.length
      : widget.playerCounts.first;

  late final List<TextEditingController> _names = [
    for (var i = 0; i < widget.playerCounts.last; i++)
      TextEditingController(
        text: i < widget.names.length ? widget.names[i] : '',
      ),
  ];

  /// A key and a focus for each name box. They are kept here so that the box
  /// being typed in stays that box, keyboard and all, when the screen is
  /// laid out differently around it, and so that it can be found.
  late final List<GlobalKey> _boxes = [for (final _ in _names) GlobalKey()];
  late final List<FocusNode> _focus = [
    for (final _ in _names) FocusNode()..addListener(_keepNameInView),
  ];

  final ScrollController _scroll = ScrollController();

  /// The place in the list of the player chosen to go first, or null while
  /// that is left to the die.
  int? _first;

  /// The height the screen was last laid out in. It changes when an
  /// on-screen keyboard comes or goes.
  double? _height;

  @override
  void dispose() {
    for (final name in _names) {
      name.dispose();
    }
    for (final focus in _focus) {
      focus.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  /// Moves the screen, once it has been laid out, so that the name being
  /// typed can be seen: all of its box, or the top of it if there is not
  /// room for all.
  ///
  /// Without this the box may be cut off below the strip an on-screen
  /// keyboard leaves. The browser follows the typing to where the box would
  /// be, and shows a part of the page on which nothing is drawn.
  void _keepNameInView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final typing = _focus.indexWhere((focus) => focus.hasFocus);
      if (typing < 0) return;
      final box = _boxes[typing].currentContext?.findRenderObject();
      if (box == null || !box.attached) return;
      final position = _scroll.position;
      position.ensureVisible(
        box,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      position.ensureVisible(
        box,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  void _start() {
    widget.onStart([
      for (var i = 0; i < _count; i++)
        _names[i].text.trim().isEmpty
            ? 'Player ${i + 1}'
            : _names[i].text.trim(),
    ], _first);
  }

  /// Sets how many are to play. A player who is no longer among them cannot
  /// go first, so that is left to the die again.
  void _setCount(int count) {
    setState(() {
      _count = count;
      if (_first != null && _first! >= count) _first = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColour,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (_height != constraints.maxHeight) {
              _height = constraints.maxHeight;
              _keepNameInView();
            }
            // Sized for a screen 360 high on its side; larger screens get
            // larger controls. An upright one has a single column to fill.
            // Whether it is upright is judged with the keyboard's share of
            // the screen put back: a keyboard does not turn the device.
            final view = View.of(context);
            final keyboard = view.viewInsets.bottom / view.devicePixelRatio;
            final upright =
                constraints.maxHeight + keyboard > constraints.maxWidth;
            final scale = (constraints.maxWidth / (upright ? 440 : 780)).clamp(
              0.6,
              1.8,
            );
            final row = 46.0 * scale;
            final gap = 14.0 * scale;

            final title = FitText(
              'Luminor',
              size: row * 0.7,
              bold: true,
              alignment: Alignment.centerLeft,
            );
            // The die heads the column of places in the turn order, with
            // [beside] in the rest of its row.
            Widget heading(Widget beside) => SizedBox(
              height: row,
              child: Row(
                children: [
                  Expanded(child: beside),
                  SizedBox(width: gap * 0.6),
                  SizedBox(
                    width: _placeWidth(row),
                    child: BoardButton(
                      label:
                          'First player drawn at random'
                          '${_first == null ? ', chosen' : ''}',
                      icon: Icons.casino,
                      strong: _first == null,
                      onTap: () => setState(() => _first = null),
                    ),
                  ),
                ],
              ),
            );
            final count = SizedBox(
              height: row,
              child: Row(
                children: [
                  Expanded(
                    child: FitText(
                      'Players',
                      size: row * 0.4,
                      colour: dimTextColour,
                      alignment: Alignment.centerRight,
                    ),
                  ),
                  for (final count in widget.playerCounts)
                    Padding(
                      padding: EdgeInsets.only(left: gap * 0.6),
                      child: SizedBox(
                        width: row * 1.3,
                        child: BoardButton(
                          label: '$count players',
                          text: '$count',
                          strong: count == _count,
                          onTap: () => _setCount(count),
                        ),
                      ),
                    ),
                ],
              ),
            );
            // The names, one under another in the order of play.
            final names = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _count; i++) _nameBox(i, row, gap),
                Text(
                  // Short enough for one line on a phone on its side, where
                  // four names leave room for no more.
                  _first == null
                      ? 'Turns go in this order. '
                            'Who goes first is drawn at random.'
                      : 'Turns go in this order, '
                            'starting with the player marked 1st.',
                  style: TextStyle(fontSize: row * 0.3, color: dimTextColour),
                ),
              ],
            );
            Widget button(Widget child) => Padding(
              padding: EdgeInsets.only(bottom: gap * 0.7),
              child: SizedBox(height: row * 1.15, child: child),
            );
            final buttons = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.canResume)
                  button(
                    BoardButton(label: 'Resume game', onTap: widget.onResume),
                  ),
                button(
                  BoardButton(
                    label: widget.canResume ? 'New game' : 'Start game',
                    strong: true,
                    onTap: _start,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'build ${widget.buildStamp}',
                    style: TextStyle(
                      fontSize: row * 0.26,
                      color: dimTextColour,
                    ),
                  ),
                ),
              ],
            );

            // Everything hangs from the top. What does not fit is not
            // squeezed: the screen can be moved to it, and moves by itself
            // to the name being typed.
            return SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.all(gap * 1.2),
              child: upright
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: row, child: title),
                        count,
                        SizedBox(height: gap),
                        heading(
                          FitText(
                            'Turn order',
                            size: row * 0.4,
                            colour: dimTextColour,
                            alignment: Alignment.centerRight,
                          ),
                        ),
                        SizedBox(height: gap * 0.6),
                        names,
                        SizedBox(height: gap * 1.5),
                        buttons,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // The names on the left, where they stay clear of
                        // the buttons however many there are.
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              heading(title),
                              SizedBox(height: gap * 0.6),
                              names,
                            ],
                          ),
                        ),
                        SizedBox(width: gap * 2.5),
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              count,
                              SizedBox(height: gap * 1.6),
                              buttons,
                            ],
                          ),
                        ),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }

  /// How wide a place in the turn order is drawn: as wide as the buttons
  /// for the number of players.
  double _placeWidth(double row) => row * 1.3;

  /// The box for one name and, after it, that player's place in the turn
  /// order, with the space under them. The space is part of what is kept in
  /// view, so that the box does not sit right on the keyboard.
  Widget _nameBox(int index, double row, double gap) {
    return Padding(
      key: _boxes[index],
      padding: EdgeInsets.only(bottom: gap * 0.5),
      // The place is as high as the box, however high that turns out: the
      // box alone gives the row its height.
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(right: _placeWidth(row) + gap * 0.6),
            child: TextField(
              controller: _names[index],
              focusNode: _focus[index],
              maxLength: maxNameLength,
              textCapitalization: TextCapitalization.words,
              textInputAction: index == _count - 1
                  ? TextInputAction.done
                  : TextInputAction.next,
              style: TextStyle(fontSize: row * 0.42, color: textColour),
              cursorColor: accentColour,
              // The box being typed in is marked in white, like everything
              // else that is marked: colour is kept for the resources.
              decoration: InputDecoration(
                labelText: 'Player ${index + 1}',
                floatingLabelStyle: const TextStyle(color: textColour),
                counterText: '',
                isDense: true,
                filled: true,
                fillColor: panelColour,
                border: const OutlineInputBorder(),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: accentColour, width: 2),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: _placeWidth(row),
            child: _place(index),
          ),
        ],
      ),
    );
  }

  /// The place in the turn order of the player at [index] in the list:
  /// "1st" for whoever was chosen to go first, and so on round the list. It
  /// is "?" while who goes first is left to the die. Tapping it makes that
  /// player the first.
  Widget _place(int index) {
    final first = _first;
    final place = first == null ? null : (index - first + _count) % _count + 1;
    final state = switch (place) {
      null => '',
      1 => ', chosen',
      _ => ', now ${_ordinal(place)}',
    };
    return BoardButton(
      label: 'Player ${index + 1} goes first$state',
      text: place == null ? '?' : _ordinal(place),
      strong: place == 1,
      onTap: () => setState(() => _first = index),
    );
  }
}

/// A place in an order, as it is written: 1st, 2nd, 3rd, 4th.
String _ordinal(int place) => switch (place) {
  1 => '1st',
  2 => '2nd',
  3 => '3rd',
  _ => '${place}th',
};
