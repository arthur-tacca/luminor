import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'avatars.dart';
import 'controls.dart';
import 'looks/look.dart';

/// The longest name a player can enter. In a hand there is room for the name
/// over the avatar and no more, and one this long can still be read there.
const int maxNameLength = 8;

/// What a player who types no name is called, such as "Player 2". Nobody
/// types that as a name, so where it turns up as one it stands for a box
/// that was left empty.
final RegExp _noName = RegExp(r'^Player \d+$');

/// Where a game is set up. The title is at the top with the button that
/// starts the game beside it, and under them is one table with a row for
/// each player: their avatar, their name and their place in the turn order.
///
/// How many play is chosen beside the table: the button for a number is by
/// the row of the last of that many players. Tapping an avatar brings up
/// [AvatarPicker] in place of this screen.
///
/// While who goes first is left to chance, each place shows a die, and it is
/// drawn at random when the game starts. Tapping a place makes that player
/// the first, and the others follow round the list. Tapping the first again
/// leaves it to chance once more.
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
    this.otherNames = const [],
    this.otherAvatars = const [],
    required this.buildStamp,
    required this.onStart,
    this.onFullScreen,
  });

  /// The numbers of players a game can have, smallest first.
  final List<int> playerCounts;

  /// The names used last time, in turn order. Its length is the number of
  /// players last time. One who typed no name is here as "Player 2", and is
  /// given an empty box again.
  final List<String> names;

  /// The avatars those players had, in the same order.
  final List<int> avatars;

  /// What those had typed for a name who sat that game out, row by row from
  /// the first that did not play, and the avatars that they had. They are in
  /// their rows again, for when they join.
  final List<String> otherNames;
  final List<int> otherAvatars;

  /// Identifies the build, so that it is plain which version is running.
  final String buildStamp;

  /// Starts a game for [names], in turn order, each with the one of
  /// [avatars] at the same place. [first] is the place in that list of the
  /// player chosen to go first, or null where that is to be drawn at random.
  ///
  /// It is told of those who sit the game out as well: what each has typed
  /// for a name, row by row from the first of them, and the avatar of each.
  final void Function(
    List<String> names,
    int? first,
    List<int> avatars,
    List<String> otherNames,
    List<int> otherAvatars,
  )
  onStart;

  /// Makes the page full screen. Null while that is not on offer: this is
  /// not a phone or tablet, it cannot be had here, or the page is full
  /// screen already. While it is on offer there is a small button for it in
  /// the top right corner, here and where the avatars are picked.
  final VoidCallback? onFullScreen;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late int _count = widget.playerCounts.contains(widget.names.length)
      ? widget.names.length
      : widget.playerCounts.first;

  late final List<TextEditingController> _names = [
    for (var i = 0; i < widget.playerCounts.last; i++)
      TextEditingController(text: _nameAtFirst(i)),
  ];

  /// The avatar of every player there can be, playing or not. All of them are
  /// different until somebody picks one that another has. Those who sat the
  /// last game out have the ones that they had.
  late final List<int> _avatars = avatarsFor([
    ...avatarsFor(widget.avatars, widget.names.length),
    ...widget.otherAvatars,
  ], widget.playerCounts.last);

  /// The player whose avatar is being picked, while the picker is up.
  int? _picking;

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

  /// What is in the box of the player at [index] when the screen comes up:
  /// the name that they had in the last game or, for one who sat that out,
  /// whatever they had typed.
  String _nameAtFirst(int index) {
    final played = widget.names.length;
    if (index < played) {
      final name = widget.names[index];
      return _noName.hasMatch(name) ? '' : name;
    }
    final others = widget.otherNames;
    return index - played < others.length ? others[index - played] : '';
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
      [for (var i = _count; i < _names.length; i++) _names[i].text.trim()],
      _avatars.sublist(_count),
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

  /// Gives [player] the [avatar] picked. Others who are playing may have the
  /// same, and keep it. If a player who is not playing had it, they get one
  /// that nobody has: whoever joins is not to look like another by chance.
  void _pick(int player, int avatar) {
    setState(() {
      _avatars[player] = avatar;
      for (var i = _count; i < _avatars.length; i++) {
        if (_avatars[i] == avatar) _avatars[i] = freeAvatar(_avatars);
      }
      _picking = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final picking = _picking;
    return Backdrop(
      child: SafeArea(
        child: picking != null
            ? AvatarPicker(
                player: _nameOf(picking),
                chosen: _avatars[picking],
                onPick: (avatar) => _pick(picking, avatar),
                onBack: () => setState(() => _picking = null),
                onFullScreen: widget.onFullScreen,
              )
            : LayoutBuilder(builder: _screen),
      ),
    );
  }

  Widget _screen(BuildContext context, BoxConstraints constraints) {
    if (_height != constraints.maxHeight) {
      _height = constraints.maxHeight;
      _keepNameInView();
    }
    // Sized for a screen 360 high on its side; larger screens get larger
    // controls, and an upright one is measured by its width alone. Whether
    // it is upright is judged with the keyboard's share of the screen put
    // back: a keyboard does not turn the device.
    final view = View.of(context);
    final keyboard = view.viewInsets.bottom / view.devicePixelRatio;
    final upright = constraints.maxHeight + keyboard > constraints.maxWidth;
    final scale = (constraints.maxWidth / (upright ? 440 : 780)).clamp(
      0.6,
      1.8,
    );
    final measures = _Measures(46.0 * scale, 14.0 * scale);
    final row = measures.row;
    final gap = measures.gap;
    final across = constraints.maxWidth - gap * 2.4;

    // The title, and on the same line what starts a game. In the corner
    // beyond that is the button for full screen, while that is on offer.
    final press = min(row * 3.2, across * 0.3);
    final top = _inOrder(
      0,
      SizedBox(
        height: row,
        child: Row(
          children: [
            Expanded(
              child: lookOf(context)
                  .title(row * 0.7, alignment: Alignment.centerLeft),
            ),
            SizedBox(width: gap * 0.6),
            SizedBox(
              width: press,
              child: BoardButton(
                // Read out in full, where there is nothing to see it by.
                label: 'Start game',
                text: 'Start',
                strong: true,
                onTap: _start,
              ),
            ),
            if (widget.onFullScreen case final onFullScreen?) ...[
              SizedBox(width: gap * 0.6),
              SizedBox(
                width: row,
                child: BoardButton(
                  label: 'Full screen',
                  icon: Icons.fullscreen,
                  onTap: onFullScreen,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    // Everything hangs from the top, with the table in the middle of the
    // width. What does not fit is not squeezed: the screen can be moved to
    // it, and moves by itself to the name being typed.
    return SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(gap * 1.2, gap * 1.2, gap * 1.2, gap * 0.6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          top,
          SizedBox(height: gap * 0.6),
          Center(
            child: SizedBox(
              width: min(across, measures.widest),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // One row for every player there can be, so that the
                  // buttons for the number of players stay where they are
                  // whatever that number is.
                  _inOrder(
                    1,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _names.length; i++)
                          _playerRow(i, measures),
                      ],
                    ),
                  ),
                  _inOrder(
                    2,
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'build ${widget.buildStamp}',
                        style: TextStyle(
                          fontSize: row * 0.26,
                          color: lookOf(context).lesserWords,
                          shadows: haloOf(lookOf(context), row * 0.26),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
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
  /// The row of a player who is not playing is there too, but drawn faintly:
  /// nothing in it can be used, and nothing of it is read out. Only the
  /// button beside it is as it always is.
  Widget _playerRow(int index, _Measures measures) {
    final playing = index < _count;
    // Everything is as high as the box for the name, however high that
    // turns out: the box alone gives the row its height.
    final Widget player = Stack(
      children: [
        Padding(
          padding: EdgeInsets.only(
            left: measures.avatar + measures.inner,
            right: measures.place + measures.inner,
          ),
          child: _nameBox(index, measures.row, playing: playing),
        ),
        Positioned(
          top: 0,
          bottom: 0,
          left: 0,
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
          child: _place(index, playing: playing),
        ),
      ],
    );
    return Padding(
      key: _boxes[index],
      padding: EdgeInsets.only(bottom: measures.gap * 0.5),
      child: _inOrder(
        index,
        Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(left: measures.count + measures.offset),
              child: playing
                  ? player
                  : IgnorePointer(
                      child: ExcludeFocus(
                        child: ExcludeSemantics(
                          child: Opacity(opacity: _faint, child: player),
                        ),
                      ),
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
          ],
        ),
      ),
    );
  }

  /// How faintly the row of a player who is not playing is drawn: as a
  /// button is that cannot be pressed.
  static const double _faint = 0.4;

  /// Has [child] read out as one thing, in the place [order] gives it among
  /// what it is with, wherever it is on the screen.
  ///
  /// Left alone, what a screen reader is given is put in order by where it
  /// lies, and that changes as things are cut off at the edge when the
  /// screen moves. In a browser, a box that changes place among the others
  /// loses the focus, and the keyboard goes away under the name being typed.
  Widget _inOrder(int order, Widget child) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(order.toDouble()),
    child: child,
  );

  /// The box for the name of the player at [index]. For one who is not
  /// [playing] it shows what it holds, and cannot be typed in.
  Widget _nameBox(int index, double row, {required bool playing}) {
    final look = lookOf(context);
    return TextField(
      controller: _names[index],
      focusNode: playing ? _focus[index] : null,
      maxLength: maxNameLength,
      textCapitalization: TextCapitalization.words,
      textInputAction: index == _count - 1
          ? TextInputAction.done
          : TextInputAction.next,
      style: TextStyle(fontSize: row * 0.42, color: look.words),
      cursorColor: look.caret,
      decoration: look
          .nameBox('Player ${index + 1}')
          .copyWith(counterText: '', isDense: true, filled: true),
    );
  }

  /// The button for [count] players: that many people, one behind another.
  Widget _countButton(int count, _Measures measures) {
    final chosen = count == _count;
    return BoardButton(
      label: '$count players',
      strong: chosen,
      onTap: () => _setCount(count),
      content: (ink, high) => FittedBox(
        fit: BoxFit.scaleDown,
        child: _people(
          count,
          // As large as the most there can be still fit the button, so that
          // the people are the same size on every button.
          min(
            high * 0.5,
            (measures.count - high * 0.4) /
                (1 + (widget.playerCounts.last - 1) * _step),
          ),
          ink,
          lookOf(context).buttonGround(strong: chosen),
        ),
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
  /// is a die while who goes first is left to chance. Tapping it makes that
  /// player the first, and tapping the first leaves it to chance again.
  ///
  /// A player who is not [playing] has no place: theirs is empty.
  Widget _place(int index, {required bool playing}) {
    if (!playing) {
      return BoardButton(label: 'No place', text: '', onTap: () {});
    }
    final first = _first;
    final place = first == null ? null : (index - first + _count) % _count + 1;
    final state = switch (place) {
      null => '',
      1 => ', chosen',
      _ => ', now ${ordinal(place)}',
    };
    return BoardButton(
      label: 'Player ${index + 1} goes first$state',
      icon: place == null ? Icons.casino : null,
      text: place == null ? null : ordinal(place),
      strong: place == 1,
      onTap: () => setState(() => _first = place == 1 ? null : index),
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
  /// the rest: a good deal further than the columns are from each other.
  double get count => row * 1.5;
  double get offset => gap * 2;

  double get avatar => row * 1.08;

  /// The box for a name, where there is room for all of it.
  double get name => row * 6;

  /// A place in the turn order.
  double get place => row * 1.3;

  /// Between the avatar, the name and the place.
  double get inner => gap * 0.55;

  /// The whole table, where there is room for all of it.
  double get widest => count + offset + avatar + inner + name + inner + place;
}
