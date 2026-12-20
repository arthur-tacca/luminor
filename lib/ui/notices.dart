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
        Text('Game is open on another tab.', style: _words),
        SizedBox(height: 6),
        Text('Close that tab to play here.', style: _words),
      ],
    );
  }
}

/// The first screen on a phone or tablet: an invitation to go full screen,
/// which can be turned down.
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
    return _Notice(
      children: [
        _title,
        const SizedBox(height: 12),
        _MainButton(label: 'Play full screen', onTap: onAccept),
        const SizedBox(height: 6),
        _TextButton(label: 'Continue', onTap: onDecline),
      ],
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
    return BlockSemantics(
      // Nothing underneath can be tapped while this is up.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {},
        child: _Notice(
          children: [
            const Icon(Icons.screen_rotation, size: 64, color: accentColour),
            const SizedBox(height: 12),
            const Text('Turn your device sideways to play', style: _words),
            const SizedBox(height: 18),
            if (onFullScreen != null) ...[
              _MainButton(label: 'Full screen', onTap: onFullScreen),
              const SizedBox(height: 6),
            ],
            _TextButton(label: 'Continue', onTap: onContinue),
          ],
        ),
      ),
    );
  }
}

/// The button to press on a screen that asks something of the player.
class _MainButton extends StatelessWidget {
  const _MainButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: label,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        decoration: BoxDecoration(
          color: accentColour,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: inkColour,
          ),
        ),
      ),
    );
  }
}

/// The way past such a screen without doing what it asks: plain text, with
/// room around it to be hit.
class _TextButton extends StatelessWidget {
  const _TextButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: label,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 17,
            color: textColour,
            decoration: TextDecoration.underline,
            decorationColor: dimTextColour,
          ),
        ),
      ),
    );
  }
}
