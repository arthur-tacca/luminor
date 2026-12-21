import 'package:material_ui/material_ui.dart';

import 'controls.dart';
import 'palette.dart';

/// A screen with only a few things on it. They stand one under another in
/// the middle, as large as there is room for, whatever shape the screen is.
class _Notice extends StatelessWidget {
  const _Notice({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColour,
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

/// Lays such a screen over the one that is on show. That one stays as it is
/// underneath, and nothing of it can be tapped or is read out meanwhile.
class _Over extends StatelessWidget {
  const _Over({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlockSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {},
        child: child,
      ),
    );
  }
}

/// The name of the game, at the head of such a screen.
const Widget _title = Text(
  'Luminor',
  style: TextStyle(
    fontSize: 56,
    fontWeight: FontWeight.w700,
    color: textColour,
  ),
);

/// How a line of words is written on such a screen.
const TextStyle _words = TextStyle(fontSize: 22, color: textColour);

/// A button on such a screen. Every one is the same size, so that two stand
/// squarely one under the other. What the screen asks for is [strong], and
/// the way past it is not, so that the first is the one that stands out.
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

/// How far apart two such buttons are.
const Widget _between = SizedBox(height: 10);

/// All that a tab shows while the game is open in another. There is nothing
/// to press: it carries on by itself when the other is closed.
class OpenElsewhere extends StatelessWidget {
  const OpenElsewhere({super.key});

  @override
  Widget build(BuildContext context) {
    return const _Notice(
      children: [
        _title,
        SizedBox(height: 12),
        Text('Luminor is open on another tab', style: _words),
        SizedBox(height: 6),
        Text('Close that tab to play here', style: _words),
      ],
    );
  }
}

/// Invites a phone or tablet that is not full screen to be made so. It is
/// laid over whatever is on show: the page as it opens, and later the
/// set-up screen or the game, if full screen is left. It can be turned down.
class FullScreenInvitation extends StatelessWidget {
  const FullScreenInvitation({
    super.key,
    required this.onAccept,
    required this.onDecline,
  });

  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return _Over(
      child: _Notice(
        children: [
          _title,
          const SizedBox(height: 12),
          _Button(label: 'Full screen', strong: true, onTap: onAccept),
          _between,
          _Button(label: 'Continue', onTap: onDecline),
        ],
      ),
    );
  }
}

/// Covers the app while a phone or tablet is held upright. It asks for the
/// device to be turned, offers full screen where that is to be had, and lets
/// the player go on upright all the same.
class TurnPrompt extends StatelessWidget {
  const TurnPrompt({
    super.key,
    required this.onFullScreen,
    required this.onContinue,
  });

  /// Null when full screen is not on offer: it cannot be had here, or the
  /// page is full screen already.
  final VoidCallback? onFullScreen;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final onFullScreen = this.onFullScreen;
    return _Over(
      child: _Notice(
        children: [
          const Icon(Icons.screen_rotation, size: 64, color: accentColour),
          const SizedBox(height: 12),
          const Text('Turn your device sideways to play', style: _words),
          const SizedBox(height: 18),
          if (onFullScreen != null) ...[
            _Button(label: 'Full screen', strong: true, onTap: onFullScreen),
            _between,
          ],
          _Button(label: 'Continue', onTap: onContinue),
        ],
      ),
    );
  }
}
