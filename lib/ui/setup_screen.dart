import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'avatars.dart';
import 'palette.dart';
import 'pieces.dart';

/// The longest name a player can enter.
const int maxNameLength = 12;

/// How the buttons for the number of players are drawn. Both are in, to be
/// chosen between; the other is to be taken out when one is settled on.
enum CountStyle {
  /// One person and how many of them: "×3".
  times('Person ×n'),

  /// As many people as are to play, one behind another in a row.
  people('That many people');

  const CountStyle(this.title);

  /// What the choice is called where it is made.
  final String title;
}

/// What is being tried out on the set-up screen, to be chosen between.
class SetupLook {
  const SetupLook({this.count = CountStyle.times, this.headings = false});

  /// The look that was kept under [name] between visits. Anything else, or
  /// nothing, gives the look at first.
  factory SetupLook.named(String? name) {
    final parts = (name ?? '').split('+');
    return SetupLook(
      count: CountStyle.values.asNameMap()[parts.first] ?? CountStyle.times,
      headings: parts.contains('headings'),
    );
  }

  final CountStyle count;

  /// Whether the columns of the table have headings. With them there is no
  /// die: tapping the player who goes first leaves that to chance again.
  final bool headings;

  /// What the look is kept under between visits.
  String get name => headings ? '${count.name}+headings' : count.name;
}

/// Where a game is set up, in one table with a row for each player: their
/// avatar, their name and their place in the turn order.
///
/// How many play is chosen beside the table: the button for a number is by
/// the row of the last of that many players. Tapping an avatar brings up
/// [AvatarPicker] in place of this screen.
///
/// While who goes first is left to chance, the places say "?", and it is
/// drawn at random when the game starts. Tapping a place makes that player
/// the first, and the others follow round the list. A die over the places
/// leaves it to chance again or, where the columns have headings, tapping
/// the first player once more does.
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
    required this.avatars,
    required this.buildStamp,
    required this.canResume,
    required this.look,
    required this.onLook,
    required this.onStart,
    required this.onResume,
  });

  /// The numbers of players a game can have, smallest first.
  final List<int> playerCounts;

  /// The names used last time, in turn order. Its length is the number of
  /// players last time.
  final List<String> names;

  /// The avatars those players had, in the same order.
  final List<int> avatars;

  /// Identifies the build, so that it is plain which version is running.
  final String buildStamp;

  /// Whether an unfinished game is waiting to be picked up.
  final bool canResume;

  /// Which of the looks being tried out is shown, and what to do when
  /// another is chosen.
  final SetupLook look;
  final ValueChanged<SetupLook> onLook;

  /// Starts a game for [names], in turn order, each with the one of
  /// [avatars] at the same place. [first] is the place in that list of the
  /// player chosen to go first, or null where that is to be drawn at random.
  final void Function(List<String> names, int? first, List<int> avatars)
  onStart;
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

  /// The avatar of every player there can be, playing or not. No two are the
  /// same, so that one who joins has an avatar nobody else has.
  late final List<int> _avatars = distinctAvatars(
    widget.avatars,
    widget.playerCounts.last,
  );

  /// The player whose avatar is being picked, while the picker is up.
  int? _picking;

  /// The table of players. It is kept the same table when the screen is laid
  /// out differently around it, so that the box being typed in stays that
  /// box, keyboard and all, to the browser as well as to Flutter.
  final GlobalKey _tableKey = GlobalKey();

  /// A key for each row of the table, to find it by, and a focus for each
  /// name box.
  late final List<GlobalKey> _boxes = [for (final _ in _names) GlobalKey()];
  late final List<FocusNode> _focus = [
    for (final _ in _names) FocusNode()..addListener(_keepNameInView),
  ];

  final ScrollController _scroll = ScrollController();

  /// The place in the list of the player chosen to go first, or null while
  /// that is left to chance.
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

  /// What the player at [index] is called: the name typed, or "Player 2".
  String _nameOf(int index) => _names[index].text.trim().isEmpty
      ? 'Player ${index + 1}'
      : _names[index].text.trim();

  void _start() {
    widget.onStart(
      [for (var i = 0; i < _count; i++) _nameOf(i)],
      _first,
      _avatars.sublist(0, _count),
    );
  }

  /// Sets how many are to play. A player who is no longer among them cannot
  /// go first, so that is left to chance again.
  void _setCount(int count) {
    setState(() {
      _count = count;
      if (_first != null && _first! >= count) _first = null;
    });
  }

  /// Brings the picker up for the avatar of [player]. Whatever was being
  /// typed is left, and its keyboard goes.
  void _pickFor(int player) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _picking = player);
  }

  /// Gives [player] the [avatar] picked. Only one whom nobody playing has
  /// can be picked; if a player who is not playing had it, they get the one
  /// given up, so that no two ever have the same.
  void _pick(int player, int avatar) {
    setState(() {
      final other = _avatars.indexOf(avatar);
      if (other >= 0) _avatars[other] = _avatars[player];
      _avatars[player] = avatar;
      _picking = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final picking = _picking;
    return ColoredBox(
      color: backgroundColour,
      child: SafeArea(
        child: picking != null
            ? AvatarPicker(
                player: _nameOf(picking),
                chosen: _avatars[picking],
                taken: {
                  for (var i = 0; i < _count; i++)
                    if (i != picking) _avatars[i]: _nameOf(i),
                },
                onPick: (avatar) => _pick(picking, avatar),
                onBack: () => setState(() => _picking = null),
              )
            : LayoutBuilder(builder: _table),
      ),
    );
  }

  Widget _table(BuildContext context, BoxConstraints constraints) {
    if (_height != constraints.maxHeight) {
      _height = constraints.maxHeight;
      _keepNameInView();
    }
    // Sized for a screen 360 high on its side; larger screens get larger
    // controls. An upright one has a single column to fill. Whether it is
    // upright is judged with the keyboard's share of the screen put back: a
    // keyboard does not turn the device.
    final view = View.of(context);
    final keyboard = view.viewInsets.bottom / view.devicePixelRatio;
    final upright = constraints.maxHeight + keyboard > constraints.maxWidth;
    final scale = (constraints.maxWidth / (upright ? 440 : 780)).clamp(
      0.6,
      1.8,
    );
    final look = widget.look;
    final measures = _Measures(46.0 * scale, 14.0 * scale);
    final row = measures.row;
    final gap = measures.gap;

    final title = FitText(
      'Luminor',
      size: row * 0.7,
      bold: true,
      alignment: Alignment.centerLeft,
    );
    Widget heading(String text, [Alignment alignment = Alignment.center]) =>
        FitText(
          text,
          size: row * 0.28,
          colour: dimTextColour,
          alignment: alignment,
        );
    // One row for every player there can be, so that the buttons for the
    // number of players stay where they are whatever that number is.
    final players = _inOrder(
      key: _tableKey,
      0,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _inOrder(
            0,
            SizedBox(
              height: row,
              child: look.headings
                  ? title
                  // The die heads the column of places in the turn order.
                  : Row(
                      children: [
                        Expanded(child: title),
                        SizedBox(width: gap * 0.6),
                        SizedBox(
                          width: measures.place,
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
            ),
          ),
          SizedBox(height: gap * 0.6),
          if (look.headings) ...[
            _inOrder(
              1,
              SizedBox(
                height: row * 0.4,
                child: Row(
                  children: [
                    SizedBox(width: measures.count, child: heading('Players')),
                    SizedBox(width: measures.offset),
                    SizedBox(width: measures.avatar, child: heading('Avatar')),
                    SizedBox(width: measures.inner),
                    Expanded(child: heading('Name', Alignment.centerLeft)),
                    SizedBox(width: measures.inner),
                    SizedBox(width: measures.place, child: heading('Turn')),
                  ],
                ),
              ),
            ),
            SizedBox(height: gap * 0.2),
          ],
          for (var i = 0; i < _names.length; i++) _playerRow(i, measures),
        ],
      ),
    );

    Widget button(Widget child) => Padding(
      padding: EdgeInsets.only(bottom: gap * 0.7),
      child: SizedBox(height: row * 1.15, child: child),
    );
    final buttons = _inOrder(
      1,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.canResume)
            button(BoardButton(label: 'Resume game', onTap: widget.onResume)),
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
              style: TextStyle(fontSize: row * 0.26, color: dimTextColour),
            ),
          ),
          SizedBox(height: gap),
          _trying(measures),
        ],
      ),
    );

    // Everything hangs from the top. What does not fit is not squeezed: the
    // screen can be moved to it, and moves by itself to the name being
    // typed.
    return SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.all(gap * 1.2),
      child: upright
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                players,
                SizedBox(height: gap),
                buttons,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The players on the left, where they stay clear of the
                // buttons however many there are.
                Expanded(flex: 3, child: players),
                SizedBox(width: gap * 2.5),
                Expanded(flex: 2, child: buttons),
              ],
            ),
    );
  }

  /// The row of the table for the player at [index]: beside it the button
  /// for that many players, then the avatar, the box for the name and the
  /// place in the turn order, with the space under them. The space is part
  /// of what is kept in view, so that the box does not sit right on the
  /// keyboard.
  ///
  /// The row of a player who is not playing has only the button, and is as
  /// high as the others.
  Widget _playerRow(int index, _Measures measures) {
    final playing = index < _count;
    final name = _nameBox(index, measures.row, typed: playing);
    return Padding(
      key: _boxes[index],
      padding: EdgeInsets.only(bottom: measures.gap * 0.5),
      // Everything is as high as the box for the name, however high that
      // turns out: the box alone gives the row its height.
      child: _inOrder(
        2 + index,
        Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(
                left:
                    measures.count +
                    measures.offset +
                    measures.avatar +
                    measures.inner,
                right: measures.place + measures.inner,
              ),
              child: playing
                  ? name
                  : Visibility(
                      visible: false,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: ExcludeFocus(child: name),
                    ),
            ),
            if (widget.playerCounts.contains(index + 1))
              Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                width: measures.count,
                child: _countButton(index + 1, measures),
              ),
            if (playing) ...[
              Positioned(
                top: 0,
                bottom: 0,
                left: measures.count + measures.offset,
                width: measures.avatar,
                child: Tappable(
                  label: 'Avatar for Player ${index + 1}',
                  onTap: () => _pickFor(index),
                  child: AvatarDisc(avatar: _avatars[index]),
                ),
              ),
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: measures.place,
                child: _place(index),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Has [child] read out as one thing, in the place [order] gives it among
  /// what it is with, wherever it is on the screen.
  ///
  /// Left alone, what a screen reader is given is put in order by where it
  /// lies, and that changes as things are cut off at the edge when the
  /// screen moves. In a browser, a box that changes place among the others
  /// loses the focus, and the keyboard goes away under the name being typed.
  Widget _inOrder(int order, Widget child, {Key? key}) => Semantics(
    key: key,
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(order.toDouble()),
    child: child,
  );

  /// The box for the name of the player at [index]. One that is not [typed]
  /// in only takes up the room of one.
  Widget _nameBox(int index, double row, {required bool typed}) {
    return TextField(
      controller: typed ? _names[index] : null,
      focusNode: typed ? _focus[index] : null,
      maxLength: maxNameLength,
      textCapitalization: TextCapitalization.words,
      textInputAction: index == _count - 1
          ? TextInputAction.done
          : TextInputAction.next,
      style: TextStyle(fontSize: row * 0.42, color: textColour),
      cursorColor: accentColour,
      // The box being typed in is marked in white, like everything else
      // that is marked: colour is kept for the resources.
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
    );
  }

  /// The button for [count] players, drawn the way that is being tried.
  Widget _countButton(int count, _Measures measures) {
    final chosen = count == _count;
    return BoardButton(
      label: '$count players',
      strong: chosen,
      onTap: () => _setCount(count),
      content: (ink, high) => FittedBox(
        fit: BoxFit.scaleDown,
        child: switch (widget.look.count) {
          CountStyle.times => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person, size: high * 0.5, color: ink),
              Text(
                '×$count',
                style: TextStyle(
                  fontSize: high * 0.42,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ],
          ),
          CountStyle.people => _people(
            count,
            // As large as the most there can be still fit the button, so
            // that the people are the same size on every button.
            min(
              high * 0.5,
              (measures.count - high * 0.4) /
                  (1 + (widget.playerCounts.last - 1) * _step),
            ),
            ink,
            chosen ? accentColour : backgroundColour,
          ),
        },
      ),
    );
  }

  /// How far each person stands out from behind the one in front, as a
  /// share of how wide a person is.
  static const double _step = 0.32;

  /// [count] people in a row, each half hidden behind the one to the left.
  /// They are drawn in [ink], with a rim the colour of what is [behind]
  /// them, so that one can be told from the next.
  Widget _people(int count, double size, Color ink, Color behind) {
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.18
      ..strokeJoin = StrokeJoin.round
      ..color = behind;
    final person = SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The same shape as the icon, drawn as its outline only.
          Text(
            String.fromCharCode(Icons.person.codePoint),
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              inherit: false,
              fontFamily: Icons.person.fontFamily,
              package: Icons.person.fontPackage,
              fontSize: size,
              height: 1,
              leadingDistribution: TextLeadingDistribution.even,
              foreground: rim,
            ),
          ),
          Icon(Icons.person, size: size, color: ink),
        ],
      ),
    );
    return SizedBox(
      width: size * (1 + (count - 1) * _step),
      height: size,
      child: Stack(
        children: [
          // From the right, so that the one on the left is in front.
          for (var i = count - 1; i >= 0; i--)
            Positioned(left: i * size * _step, top: 0, child: person),
        ],
      ),
    );
  }

  /// The place in the turn order of the player at [index] in the list:
  /// "1st" for whoever was chosen to go first, and so on round the list. It
  /// is "?" while who goes first is left to chance. Tapping it makes that
  /// player the first. Where there is no die, tapping the first leaves it to
  /// chance again.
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
      onTap: () => setState(
        () => _first = widget.look.headings && place == 1 ? null : index,
      ),
    );
  }

  /// Where the looks being tried out are chosen between.
  Widget _trying(_Measures measures) {
    final look = widget.look;
    Widget choice(String label, String text, SetupLook to, bool chosen) =>
        Expanded(
          child: BoardButton(
            label: '$label${chosen ? ', chosen' : ''}',
            text: text,
            strong: chosen,
            onTap: () => widget.onLook(to),
          ),
        );
    Widget count(CountStyle style) => choice(
      'Count buttons: ${style.title}',
      style.title,
      SetupLook(count: style, headings: look.headings),
      look.count == style,
    );
    Widget pair(Widget one, Widget other) => SizedBox(
      height: measures.row * 0.8,
      child: Row(
        children: [
          one,
          SizedBox(width: measures.gap * 0.5),
          other,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Trying out',
          style: TextStyle(fontSize: measures.row * 0.26, color: dimTextColour),
        ),
        SizedBox(height: measures.gap * 0.3),
        pair(count(CountStyle.times), count(CountStyle.people)),
        SizedBox(height: measures.gap * 0.4),
        pair(
          choice(
            'Column headings: off',
            'No headings',
            SetupLook(count: look.count),
            !look.headings,
          ),
          choice(
            'Column headings: on',
            'Headings',
            SetupLook(count: look.count, headings: true),
            look.headings,
          ),
        ),
      ],
    );
  }
}

/// How wide the columns of the table are and how far apart, on a screen
/// whose rows are [row] high with [gap] between its parts.
class _Measures {
  const _Measures(this.row, this.gap);

  final double row;
  final double gap;

  /// The buttons for the number of players, and how far they stand off from
  /// the rest: a little further than the columns are from each other.
  double get count => row * 1.5;
  double get offset => gap;

  double get avatar => row * 1.08;

  /// A place in the turn order, and the die over them.
  double get place => row * 1.3;

  /// Between the avatar, the name and the place.
  double get inner => gap * 0.55;
}

/// A place in an order, as it is written: 1st, 2nd, 3rd, 4th.
String _ordinal(int place) => switch (place) {
  1 => '1st',
  2 => '2nd',
  3 => '3rd',
  _ => '${place}th',
};
