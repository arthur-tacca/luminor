import 'package:material_ui/material_ui.dart';

import 'controls.dart';
import 'looks/look.dart';

/// A screen with only a few things on it. They stand one under another in
/// the middle, as large as there is room for, whatever shape the screen is.
class _Notice extends StatelessWidget {
  const _Notice({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Backdrop(
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.8,
          heightFactor: 0.7,
          child: FittedBox(
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }
}

/// The name of the game, at the head of such a screen.
class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 80, child: lookOf(context).title(56));
}

/// Lines of words on such a screen. They are on a sheet, as what is behind
/// everything may well be as light as they are.
class _Words extends StatelessWidget {
  const _Words(this.lines);

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 22, color: lookOf(context).words);
    return Drawn(
      (look, canvas, size) => look.sheet(canvas, size, corner: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [for (final line in lines) Text(line, style: style)],
        ),
      ),
    );
  }
}

/// A button on such a screen. Each is the same size, so that they stand
/// squarely one under another. What the screen asks for is [strong], and
/// nothing else is, so that the first is the one that stands out.
class _Button extends StatelessWidget {
  const _Button({
    required this.label,
    required this.onTap,
    this.strong = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      height: 50,
      child: BoardButton(label: label, strong: strong, onTap: onTap),
    );
  }
}

/// All that a tab shows while the game is open in another. There is nothing
/// to press: it carries on by itself when the other is closed.
class OpenElsewhere extends StatelessWidget {
  const OpenElsewhere({super.key});

  @override
  Widget build(BuildContext context) {
    return _Notice(
      children: [
        const _Title(),
        const SizedBox(height: 12),
        _Words([
          '${lookOf(context).gameName} is open on another tab',
          'Close that tab to play here',
        ]),
      ],
    );
  }
}

/// Invites a phone or tablet that is not full screen to be made so. It is
/// laid over whatever is on show: the page as it opens, and later the
/// set-up screen or the game, if full screen is left. That stays as it is
/// underneath, and nothing of it can be tapped or is read out meanwhile.
/// The invitation can be turned down.
///
/// It is the first thing to be seen of the game on such a device. So this is
/// where the Android app is offered as well, where there is a use for it.
class FullScreenInvitation extends StatelessWidget {
  const FullScreenInvitation({
    super.key,
    required this.onAccept,
    required this.onDecline,
    this.onInstall,
  });

  final VoidCallback onAccept;
  final VoidCallback onDecline;

  /// Fetches the Android app, to be installed. Null where that is not on offer.
  final VoidCallback? onInstall;

  @override
  Widget build(BuildContext context) {
    return BlockSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {},
        child: _Notice(
          children: [
            const _Title(),
            const SizedBox(height: 12),
            _Button(label: 'Full screen', strong: true, onTap: onAccept),
            const SizedBox(height: 10),
            _Button(label: 'Continue', onTap: onDecline),
            if (onInstall case final onTap?) ...[
              const SizedBox(height: 10),
              _Button(label: 'Install app', onTap: onTap),
            ],
          ],
        ),
      ),
    );
  }
}
