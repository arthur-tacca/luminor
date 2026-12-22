import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'controls.dart';
import 'palette.dart';

/// The pictures a player can go by. These are stand-ins, kept without colour
/// like everything that is not a resource, until the game is given its look.
const List<IconData> avatars = [
  Icons.face,
  Icons.face_2,
  Icons.face_3,
  Icons.face_4,
  Icons.face_5,
  Icons.face_6,
  Icons.pets,
  Icons.cruelty_free,
  Icons.flutter_dash,
  Icons.anchor,
  Icons.castle,
  Icons.local_florist,
];

/// One avatar for each of [slots] players, no two the same: those [given],
/// as far as they can be used, and for the rest the first that are free.
List<int> distinctAvatars(List<int> given, int slots) {
  final used = <int>{};
  // A second player given the same one does not keep it.
  final kept = <int?>[
    for (var i = 0; i < slots; i++)
      i < given.length &&
              given[i] >= 0 &&
              given[i] < avatars.length &&
              used.add(given[i])
          ? given[i]
          : null,
  ];
  var free = 0;
  final all = <int>[];
  for (final avatar in kept) {
    if (avatar != null) {
      all.add(avatar);
      continue;
    }
    while (!used.add(free)) {
      free++;
    }
    all.add(free);
  }
  return all;
}

/// An avatar on a round disc, as large as the space it is given allows.
class AvatarDisc extends StatelessWidget {
  const AvatarDisc({
    super.key,
    required this.avatar,
    this.marked = false,
    this.fill = 0.62,
  });

  /// Which of [avatars].
  final int avatar;

  /// Drawn in white, as the one that is chosen or whose turn it is.
  final bool marked;

  /// How large the picture is on the disc, as a share of its width.
  final double fill;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final across = constraints.biggest.shortestSide;
        return Center(
          child: Container(
            width: across,
            height: across,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: marked ? accentColour : panelColour,
              border: Border.all(
                color: marked ? accentColour : cardLineColour,
                width: 1.5,
              ),
            ),
            child: Icon(
              avatars[avatar],
              size: across * fill,
              color: marked ? inkColour : textColour,
            ),
          ),
        );
      },
    );
  }
}

/// The screen on which a player picks their avatar: all of them in a grid
/// that fills the screen without scrolling.
class AvatarPicker extends StatelessWidget {
  const AvatarPicker({
    super.key,
    required this.player,
    required this.chosen,
    required this.taken,
    required this.onPick,
    required this.onBack,
    this.onFullScreen,
  });

  /// Whose avatar it is, by name.
  final String player;

  /// The avatar they have now.
  final int chosen;

  /// The avatars the other players have, each with the name of who has it.
  /// They cannot be picked.
  final Map<int, String> taken;

  final ValueChanged<int> onPick;

  /// Leaves the avatar as it was.
  final VoidCallback onBack;

  /// Makes the page full screen. Null while that is not on offer; while it
  /// is, there is a small button for it in the top right corner.
  final VoidCallback? onFullScreen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Measured like the set-up screen, which this one comes up over.
        final upright = constraints.maxHeight > constraints.maxWidth;
        final scale = (constraints.maxWidth / (upright ? 440 : 780)).clamp(
          0.6,
          1.8,
        );
        final row = 46.0 * scale;
        final gap = 14.0 * scale;
        return Padding(
          padding: EdgeInsets.all(gap * 1.2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: row,
                child: Row(
                  children: [
                    Expanded(
                      child: FitText(
                        'Avatar for $player',
                        size: row * 0.52,
                        bold: true,
                        alignment: Alignment.centerLeft,
                      ),
                    ),
                    SizedBox(width: gap * 0.6),
                    SizedBox(
                      width: row * 1.3,
                      child: BoardButton(
                        label: 'Back to the names',
                        icon: Icons.close,
                        onTap: onBack,
                      ),
                    ),
                    if (onFullScreen case final onFullScreen?) ...[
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
              SizedBox(height: gap * 0.6),
              Expanded(child: LayoutBuilder(builder: _grid)),
            ],
          ),
        );
      },
    );
  }

  /// All the avatars, in as many columns as make them largest.
  Widget _grid(BuildContext context, BoxConstraints room) {
    var columns = 1;
    var cell = 0.0;
    for (var across = 1; across <= avatars.length; across++) {
      final down = (avatars.length / across).ceil();
      final fits = min(room.maxWidth / across, room.maxHeight / down);
      if (fits > cell) {
        cell = fits;
        columns = across;
      }
    }
    return Center(
      child: SizedBox(
        width: cell * columns,
        child: Wrap(
          children: [
            for (var avatar = 0; avatar < avatars.length; avatar++)
              SizedBox(
                width: cell,
                height: cell,
                child: Padding(
                  padding: EdgeInsets.all(cell * 0.08),
                  child: _choice(avatar),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _choice(int avatar) {
    final holder = taken[avatar];
    if (holder != null) {
      return Tappable(
        label: 'Avatar ${avatar + 1}, taken by $holder',
        child: Opacity(opacity: 0.25, child: AvatarDisc(avatar: avatar)),
      );
    }
    final mine = avatar == chosen;
    return Tappable(
      label: 'Avatar ${avatar + 1}${mine ? ', chosen' : ''}',
      onTap: () => onPick(avatar),
      child: AvatarDisc(avatar: avatar, marked: mine),
    );
  }
}
