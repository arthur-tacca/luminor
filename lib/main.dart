import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import 'game/game.dart';
import 'platform/game_lock.dart';
import 'platform/immersive.dart';
import 'platform/storage.dart';
import 'ui/app.dart';
import 'ui/palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final GameData data;
  try {
    data = GameData.parse(
      cards: await rootBundle.loadString('assets/data/cards.csv'),
      patrons: await rootBundle.loadString('assets/data/patrons.csv'),
      setup: await rootBundle.loadString('assets/data/setup.csv'),
    );
  } on Object catch (problem) {
    // A mistake in a data table: say what it is rather than show nothing.
    runApp(_Broken('$problem'));
    return;
  }
  // The game is open in one tab at a time. What is kept is only read once
  // this tab is the one, since until then another may still be changing it.
  final lock = GameLock();
  Future<Widget> open() => openApp(
    rules: Rules(data),
    storage: DeviceStorage(),
    immersive: Immersive(),
  );
  runApp(
    OneTab(
      lock: lock,
      open: open,
      app: await lock.takeIfFree() ? await open() : null,
    ),
  );
}

class _Broken extends StatelessWidget {
  const _Broken(this.problem);

  final String problem;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: backgroundColour,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Luminor could not start.\n\n$problem',
              style: const TextStyle(fontSize: 16, color: textColour),
            ),
          ),
        ),
      ),
    );
  }
}
