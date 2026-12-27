import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import 'game/game.dart';
import 'platform/android_app.dart';
import 'platform/game_lock.dart';
import 'platform/immersive.dart';
import 'platform/storage.dart';
import 'ui/app.dart';
import 'ui/looks/looks.dart';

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
  Future<Widget> open() async {
    final app = await openApp(
      rules: Rules(data),
      storage: DeviceStorage(),
      immersive: Immersive(),
      androidApp: AndroidApp(),
    );
    // Nothing is shown before there are pictures to show it with.
    await app.look.readyOrLate;
    return app;
  }

  final app = await lock.takeIfFree() ? await open() : null;
  // A tab that waits for the game says so in the look of a first visit: which
  // one was chosen is among what it may not read yet.
  if (app == null) await defaultLook.readyOrLate;
  runApp(OneTab(lock: lock, open: open, app: app));
}

class _Broken extends StatelessWidget {
  const _Broken(this.problem);

  final String problem;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: defaultLook.ground,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              '${defaultLook.gameName} could not start.\n\n$problem',
              style: TextStyle(fontSize: 16, color: defaultLook.words),
            ),
          ),
        ),
      ),
    );
  }
}
