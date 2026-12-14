import 'package:material_ui/material_ui.dart';

import 'palette.dart';
import 'pieces.dart';

/// The longest name a player can enter.
const int maxNameLength = 12;

/// Where a game is set up: how many players, and their names in turn order.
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

  final void Function(List<String> names) onStart;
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

  @override
  void dispose() {
    for (final name in _names) {
      name.dispose();
    }
    super.dispose();
  }

  void _start() {
    widget.onStart([
      for (var i = 0; i < _count; i++)
        _names[i].text.trim().isEmpty
            ? 'Player ${i + 1}'
            : _names[i].text.trim(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColour,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Sized for a screen 360 high; larger screens get larger controls.
            final scale = (constraints.maxWidth / 780).clamp(0.6, 1.8);
            final row = 46.0 * scale;
            final gap = 14.0 * scale;
            // Everything hangs from the top, so that the name boxes stay in
            // view when an on-screen keyboard covers the lower half. What
            // does not fit is cut off rather than squeezed.
            return SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.all(gap * 1.2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: row,
                    child: Row(
                      children: [
                        Text(
                          'Luminor',
                          style: TextStyle(
                            fontSize: row * 0.7,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            color: textColour,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Players',
                          style: TextStyle(
                            fontSize: row * 0.4,
                            color: dimTextColour,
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
                                onTap: () => setState(() => _count = count),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: gap),
                  Row(
                    children: [
                      for (var i = 0; i < _count; i++) ...[
                        if (i > 0) SizedBox(width: gap * 0.7),
                        Expanded(child: _nameBox(i, row)),
                      ],
                    ],
                  ),
                  SizedBox(height: gap * 0.6),
                  Text(
                    'Turns are taken in this order. Who goes first is drawn at random.',
                    style: TextStyle(fontSize: row * 0.3, color: dimTextColour),
                  ),
                  SizedBox(height: gap),
                  SizedBox(
                    height: row * 1.15,
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Text(
                              'build ${widget.buildStamp}',
                              style: TextStyle(
                                fontSize: row * 0.26,
                                color: dimTextColour,
                              ),
                            ),
                          ),
                        ),
                        if (widget.canResume) ...[
                          SizedBox(
                            width: row * 5,
                            child: BoardButton(
                              label: 'Resume game',
                              onTap: widget.onResume,
                            ),
                          ),
                          SizedBox(width: gap),
                        ],
                        SizedBox(
                          width: row * 5,
                          child: BoardButton(
                            label: widget.canResume ? 'New game' : 'Start game',
                            strong: true,
                            onTap: _start,
                          ),
                        ),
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

  Widget _nameBox(int index, double row) {
    return TextField(
      controller: _names[index],
      maxLength: maxNameLength,
      textCapitalization: TextCapitalization.words,
      textInputAction: index == _count - 1
          ? TextInputAction.done
          : TextInputAction.next,
      style: TextStyle(fontSize: row * 0.42, color: textColour),
      decoration: InputDecoration(
        labelText: 'Player ${index + 1}',
        counterText: '',
        isDense: true,
        filled: true,
        fillColor: panelColour,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
