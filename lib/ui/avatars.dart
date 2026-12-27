import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'controls.dart';
import 'looks/look.dart';

/// How many avatars there are to choose from. Every look has a picture of its
/// own for each. What a player has is a number, and that is what is kept
/// between visits.
const int avatarCount = 12;

/// The first avatar that is not among [avatars].
int freeAvatar(List<int?> avatars) {
  var free = 0;
  while (avatars.contains(free)) {
    free++;
  }
  return free;
}

/// One avatar for each of [slots] players: those [given], as far as there are
/// such avatars, and for the rest the first that nobody has. So two have the
/// same only if they were given it.
List<int> avatarsFor(List<int> given, int slots) {
  final all = <int?>[
    for (var i = 0; i < slots; i++)
      i < given.length && given[i] >= 0 && given[i] < avatarCount
          ? given[i]
          : null,
  ];
  return [for (var i = 0; i < slots; i++) all[i] ??= freeAvatar(all)];
}

/// An avatar on a round disc, as large as the space it is given allows.
class AvatarDisc extends StatelessWidget {
  const AvatarDisc({
    super.key,
    required this.avatar,
    this.marked = false,
    this.fill = 0.62,
  });

  /// Which of them, counted from 0.
  final int avatar;

  /// Drawn as the one that is chosen or whose turn it is.
  final bool marked;

  /// How large the picture is on the disc, as a share of its width, in a look
  /// where it does not fill it.
  final double fill;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final across = constraints.biggest.shortestSide;
        return Center(
          child: SizedBox.square(
            dimension: across,
            child: look.avatar(
              avatar,
              across: across,
              fill: fill,
              marked: marked,
            ),
          ),
        );
      },
    );
  }
}

/// The screen on which a player picks their avatar: all of them in a grid
/// that fills the screen without scrolling. Nothing is said there of what the
/// others have, as several players may have the same.
class AvatarPicker extends StatelessWidget {
  const AvatarPicker({
    super.key,
    required this.player,
    required this.chosen,
    required this.onPick,
    required this.onBack,
    this.onFullScreen,
  });

  /// Whose avatar it is, by name.
  final String player;

  /// The avatar they have now.
  final int chosen;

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
                        onBackdrop: true,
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
    for (var across = 1; across <= avatarCount; across++) {
      final down = (avatarCount / across).ceil();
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
            for (var avatar = 0; avatar < avatarCount; avatar++)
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
    final mine = avatar == chosen;
    return Tappable(
      label: 'Avatar ${avatar + 1}${mine ? ', chosen' : ''}',
      onTap: () => onPick(avatar),
      child: AvatarDisc(avatar: avatar, marked: mine),
    );
  }
}
