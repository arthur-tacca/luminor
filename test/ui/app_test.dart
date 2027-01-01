import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/game/game.dart';
import 'package:luminor/platform/android_app.dart';
import 'package:luminor/platform/game_lock.dart';
import 'package:luminor/platform/immersive.dart';
import 'package:luminor/platform/storage.dart';
import 'package:luminor/ui/app.dart';
import 'package:luminor/ui/arrangement.dart';
import 'package:luminor/ui/avatars.dart';
import 'package:luminor/ui/board_layout.dart';
import 'package:luminor/ui/controls.dart';
import 'package:luminor/ui/deck_drag.dart';
import 'package:luminor/ui/draw_pile.dart';
import 'package:luminor/ui/final_round.dart';
import 'package:luminor/ui/kept.dart';
import 'package:luminor/ui/looks/look.dart';
import 'package:luminor/ui/looks/looks.dart';
import 'package:luminor/ui/looks/prototype.dart';
import 'package:luminor/ui/motion.dart';
import 'package:luminor/ui/notices.dart';
import 'package:luminor/ui/over_table.dart';
import 'package:luminor/ui/pieces.dart';
import 'package:luminor/ui/player_panel.dart';
import 'package:luminor/ui/pulse.dart';
import 'package:luminor/ui/sheets.dart';
import 'package:luminor/ui/solids.dart';
import 'package:luminor/ui/staging_area.dart';
import 'package:luminor/ui/table_surface.dart';
import 'package:material_ui/material_ui.dart';

import '../game/data_test.dart' show shippedData;

final rules = Rules(shippedData());

/// A phone or tablet whose browser can go full screen.
class FakeHandheld extends ChangeNotifier implements Immersive {
  int entered = 0;

  @override
  bool get isHandheld => true;

  @override
  bool get isSupported => true;

  @override
  bool isActive = false;

  @override
  Future<void> enter() async {
    entered++;
    isActive = true;
    notifyListeners();
  }

  /// Full screen is left, as its player can have the browser do at any time.
  void leave() {
    isActive = false;
    notifyListeners();
  }
}

/// The Android app where it is on offer. It counts how often it was asked for.
class FakeAndroidApp implements AndroidApp {
  int downloads = 0;

  @override
  bool get isOffered => true;

  @override
  void download() => downloads++;
}

/// A computer whose browser can go full screen.
class FakeComputer extends FakeHandheld {
  @override
  bool get isHandheld => false;
}

/// The lock while another tab has the game: this tab's turn comes when the
/// other is closed, which [handOver] stands for.
class HeldElsewhere implements GameLock {
  final Completer<void> _turn = Completer<void>();

  void handOver() => _turn.complete();

  @override
  Future<bool> takeIfFree() async => false;

  @override
  Future<void> take() => _turn.future;
}

/// A look whose pictures only come when [arrive] is completed. It takes down
/// whether they were there each time it drew a hand.
class LateLook extends Prototype {
  final Completer<void> arrive = Completer<void>();
  final List<bool> drewHandsWith = [];

  @override
  String get id => 'late';

  @override
  Future<void> load() => arrive.future;

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) {
    drewHandsWith.add(isReady);
    super.panel(canvas, size, marked: marked);
  }
}

/// A look that is left short of something each time it asks, for as long as it
/// is [lacking]. It takes down how often it [asked], and how often it drew a
/// hand.
class ShortLook extends Prototype {
  bool lacking = true;
  int asked = 0;
  int drewHands = 0;
  bool _short = false;
  int _held = 0;

  @override
  String get id => 'short';

  @override
  String get name => 'Short';

  @override
  bool get isShort => _short;

  @override
  int get held => _held;

  @override
  Future<void> load() async {
    asked++;
    _short = lacking;
    if (!lacking) _held++;
  }

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) {
    drewHands++;
    super.panel(canvas, size, marked: marked);
  }
}

/// A look with lights. It takes down how strong the one of each kind was
/// whenever that was drawn, as it falls on the table and in the token, how
/// strong all those on the cards were, and how often a card was drawn.
class LitLook extends Prototype {
  final Map<Resource?, List<double>> onTable = {};
  final Map<Resource?, List<double>> inTokens = {};
  final List<double> onCards = [];
  int cards = 0;

  void forget() {
    onTable.clear();
    inTokens.clear();
    onCards.clear();
    cards = 0;
  }

  @override
  String get id => 'lit';

  @override
  bool get hasLights => true;

  @override
  void tokenLight(
    Canvas canvas,
    Size size,
    Resource? resource,
    double strength,
  ) => (onTable[resource] ??= []).add(strength);

  @override
  void dimToken(
    Canvas canvas,
    Size size,
    Resource? resource,
    double strength,
  ) => (inTokens[resource] ??= []).add(strength);

  @override
  void litEmblem(
    Canvas canvas,
    Size size,
    Resource resource,
    double strength,
  ) => onCards.add(strength);

  @override
  void cardFace(Canvas canvas, Size size, GameCard card, double strip) {
    cards++;
    super.cardFace(canvas, size, card, strip);
  }
}

/// The app with what [storage] holds, as it is when the page is opened.
///
/// The lights in the tokens are steady here unless something else has been
/// chosen. Nothing on the table would ever come to rest otherwise, and
/// `pumpAndSettle` would wait for that in vain.
Future<LuminorApp> opened(MemoryStorage storage, {Immersive? immersive}) {
  storage.entries.putIfAbsent('luminor.pulse', () => Pulse.steady.name);
  return openApp(
    rules: rules,
    storage: storage,
    immersive: immersive ?? NoImmersive(),
  );
}

/// Opens the page as a tab of a browser does: the app if this tab has the
/// game, and what [storage] holds is only read once it has.
Future<void> pumpTab(
  WidgetTester tester, {
  required GameLock lock,
  required MemoryStorage storage,
  Immersive? immersive,
}) async {
  tester.view.physicalSize = const Size(915, 412);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Future<Widget> open() => opened(storage, immersive: immersive);
  await tester.pumpWidget(
    OneTab(
      lock: lock,
      open: open,
      app: await lock.takeIfFree() ? await open() : null,
    ),
  );
  await tester.pumpAndSettle();
}

/// Shows the app on a screen of the given size. The lights in the tokens are
/// steady (see [opened]), unless they are to go in the way of [pulse], which is
/// null where none has been chosen.
Future<MemoryStorage> pumpApp(
  WidgetTester tester, {
  Size size = const Size(915, 412),
  Immersive? immersive,
  GameState? savedGame,
  GameState? before,
  List<String> names = const [],
  List<int> avatars = const [],
  String? look,
  Pulse? pulse = Pulse.steady,
  MemoryStorage? storage,
  AndroidApp androidApp = const NoAndroidApp(),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = storage ?? MemoryStorage();
  await tester.pumpWidget(
    LuminorApp(
      rules: rules,
      kept: Kept(store, rules),
      immersive: immersive ?? NoImmersive(),
      androidApp: androidApp,
      last: LastVisit(
        names: names,
        avatars: avatars,
        game: savedGame == null ? null : SavedGame(savedGame, before: before),
        look: look,
        pulse: pulse?.name,
      ),
      random: Random(4),
    ),
  );
  return store;
}

/// Shows the app on a phone whose player has turned the invitation to full
/// screen down, and so plays in the browser window.
Future<FakeHandheld> pumpPhone(
  WidgetTester tester, {
  Size size = const Size(915, 412),
  GameState? savedGame,
}) async {
  final device = FakeHandheld();
  await pumpApp(tester, size: size, immersive: device, savedGame: savedGame);
  await tapOver(tester, 'Continue');
  return device;
}

Finder labelled(Pattern label) => find.bySemanticsLabel(label);

/// The name of the game at the head of a screen, in the look of a first visit.
/// It is a picture, with the name for those who are read to.
final Finder title = find.byWidgetPredicate(
  (widget) =>
      widget is Semantics && widget.properties.label == defaultLook.gameName,
);

/// Everything a screen reader is given at this moment, by its label and in
/// order. Unlike [labelled], it leaves out what was read out before and has
/// since been covered by something laid over it.
List<String> spoken(WidgetTester tester) {
  final labels = <String>[];
  void visit(SemanticsNode node) {
    if (node.label.isNotEmpty) labels.add(node.label);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(tester.binding.renderViews.first.debugSemantics!);
  return labels;
}

/// Where the panel of the hand of player number [index] is on the screen.
Rect panelOf(WidgetTester tester, int index) =>
    tester.getRect(find.byType(PlayerPanel).at(index));

/// How many tokens a player's panel shows, of all kinds together.
int tokensIn(WidgetTester tester, int index) => tester
    .widget<PlayerPanel>(find.byType(PlayerPanel).at(index))
    .view
    .tokens
    .total;

/// Taps what is labelled [label], and waits for the pieces to come to rest.
Future<void> tapLabel(WidgetTester tester, Pattern label) async {
  await tester.tap(labelled(label).first);
  await tester.pumpAndSettle();
}

/// Taps the reserved card labelled [label] in a hand, like [tapLabel]. What has
/// that label is only for a screen reader: the tap is one on the hand.
Future<void> tapReserved(WidgetTester tester, Pattern label) async {
  await tester.tap(labelled(label).first, warnIfMissed: false);
  await tester.pumpAndSettle();
}

/// Taps the last card of the near row of the market where it is seen,
/// whatever may be over it.
Future<void> tapTable(WidgetTester tester) async {
  final market = labelled(RegExp(r'^Market: tier 1 ')).last;
  await tester.tapAt(tester.getCenter(market));
  await tester.pumpAndSettle();
}

/// What is labelled [label] on whatever is laid over the screen: a sheet
/// over the game, or the invitation to full screen. The screen under it may
/// have something of the same label, which [labelled] can find as well.
Finder over(Pattern label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is Sheet || widget is FullScreenInvitation,
  ),
  matching: labelled(label),
);

/// Taps what is labelled [label] there.
Future<void> tapOver(WidgetTester tester, Pattern label) async {
  await tester.tap(over(label).first);
  await tester.pumpAndSettle();
}

bool canTap(WidgetTester tester, Pattern label) => tester
    .getSemantics(labelled(label).first)
    .getSemanticsData()
    .hasAction(SemanticsAction.tap);

/// Presses on what is labelled [label] and keeps holding. The gesture is
/// returned so that the test can let go.
Future<TestGesture> hold(WidgetTester tester, Pattern label) async {
  final gesture = await tester.startGesture(
    tester.getCenter(labelled(label).first),
  );
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
  return gesture;
}

/// Holds the cog down for long enough for the looks to come up.
Future<void> holdCog(WidgetTester tester) async {
  await (await hold(tester, 'Menu')).up();
  await tester.pumpAndSettle();
}

/// Uses the cog while a move is still being carried out: with a tap, for the
/// menu, or [held] down, for the looks. Either is over at once here, so that
/// the move is no further on when what the cog leads to has come up.
Future<void> useCogMeanwhile(WidgetTester tester, {required bool held}) async {
  const from = Duration(seconds: 9);
  final finger = await tester.createGesture();
  await finger.down(tester.getCenter(labelled('Menu')), timeStamp: from);
  await finger.up(timeStamp: from + Duration(milliseconds: held ? 700 : 100));
  await tester.pump();
  expect(find.byType(held ? LooksSheet : MenuSheet), findsOneWidget);
}

/// A new game with [names], the first of them to play, and then whatever
/// [change] does to it.
GameState game(
  List<String> names, [
  GameState Function(GameState state)? change,
]) {
  final state = rules.newGame(names: names, random: Random(9), firstPlayer: 0);
  return change == null ? state : change(state);
}

/// The ids of the first [count] cards that give a bonus of [resource].
List<int> cardsOf(Resource resource, int count) => [
  for (final card in rules.data.cards)
    if (card.bonus == resource) card.id,
].take(count).toList();

/// Gives the current player exactly [tokens], taken out of the supply.
GameState withTokens(GameState state, Tokens tokens) => state
    .copyWith(supply: state.supply - tokens)
    .withCurrentPlayer(state.currentPlayer.copyWith(tokens: tokens));

/// What the black resource is called in the look of a first visit. It has another
/// colour in some.
final black = defaultLook.wordFor(Resource.black);

/// A look that has chips in piles, with lights in them. That of a first visit has
/// neither.
final ultraviolet = lookNamed('ultraviolet');

void main() {
  // The page shows nothing before its pictures are there, and nor do these.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Future.wait([defaultLook.ready, ultraviolet.ready]));

  testWidgets('setting up a game: player count, names, start', (tester) async {
    final handle = tester.ensureSemantics();
    final storage = await pumpApp(tester, names: ['Ann', 'Bob']);

    // The button that starts a game says so in one word, and is read out
    // in full.
    expect(
      find.descendant(of: labelled('Start game'), matching: find.text('Start')),
      findsOneWidget,
    );
    expect(find.text('Start game'), findsNothing);

    // Last time's names are filled in.
    expect(find.text('Ann'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);

    await tapLabel(tester, '3 players');
    // A box for each of those playing. The row of the fourth is kept as high
    // as theirs by a box that cannot be seen or typed in.
    expect(find.byType(TextField).hitTestable(), findsNWidgets(3));
    // Nothing is written about the turn order.
    expect(find.textContaining('Turns'), findsNothing);
    // The names are listed one under another, in the order of play.
    for (var i = 1; i < 3; i++) {
      final above = tester.getRect(find.byType(TextField).at(i - 1));
      final below = tester.getRect(find.byType(TextField).at(i));
      expect(below.top, greaterThanOrEqualTo(above.bottom));
      expect(below.left, above.left);
      expect(below.width, above.width);
    }
    await tester.enterText(find.byType(TextField).at(0), '  Zed ');
    await tapLabel(tester, 'Start game');

    // The third name was left empty, so it gets a default.
    expect(labelled(RegExp(r'^Zed.*: 0 points')), findsOneWidget);
    expect(labelled(RegExp(r'^Bob.*: 0 points')), findsOneWidget);
    expect(labelled(RegExp(r'^Player 3.*: 0 points')), findsOneWidget);
    expect(labelled(RegExp(r', to play:')), findsOneWidget);
    expect(jsonDecode(storage.entries['luminor.names']!), [
      'Zed',
      'Bob',
      'Player 3',
    ]);
    expect(jsonDecode(storage.entries['luminor.avatars']!), [0, 1, 2]);
    expect(restoreGame(rules, storage.entries['luminor.game']), isNotNull);
    handle.dispose();
  });

  testWidgets('names kept in a form that cannot be read are forgotten, and '
      'the page opens all the same', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpTab(
      tester,
      lock: const NoGameLock(),
      storage: MemoryStorage({
        'luminor.names': '[1, 2]',
        'luminor.avatars': '[4, 0]',
      }),
    );
    expect(tester.takeException(), isNull);
    // The set-up screen is as when nothing was kept: two to play, with
    // nothing in their boxes.
    expect(labelled('Start game'), findsOneWidget);
    expect(find.byType(TextField).hitTestable(), findsNWidgets(2));
    for (final box in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(box.controller!.text, isEmpty);
    }
    handle.dispose();
  });

  group('one tab at a time', () {
    const elsewhere = 'Plunder is open on another tab';
    final left = rules.apply(
      game(['Ann', 'Bob']),
      TakeTokens(Counts([1, 0, 1, 1, 0])),
    );

    testWidgets('the tab that has the game opens as ever', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpTab(tester, lock: const NoGameLock(), storage: MemoryStorage());
      expect(find.text(elsewhere), findsNothing);
      expect(labelled('Start game'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('while the game is open in another tab, a second one says so '
        'and offers nothing', (tester) async {
      final handle = tester.ensureSemantics();
      // There is a game kept, and names: none of it is shown.
      final storage = MemoryStorage({
        'luminor.names': jsonEncode(['Ann', 'Bob']),
        'luminor.game': saveGame(rules, left),
      });
      await pumpTab(tester, lock: HeldElsewhere(), storage: storage);
      expect(find.text(elsewhere), findsOneWidget);
      // The name of the game is the large thing on the screen, and the two
      // lines under it are the same size and colour as each other.
      TextStyle style(String text) =>
          tester.widget<Text>(find.text(text)).style!;
      double size(String text) => style(text).fontSize!;
      expect(size('Close that tab to play here'), size(elsewhere));
      expect(
        style('Close that tab to play here').color,
        style(elsewhere).color,
      );
      expect(
        tester.getSize(title).height,
        greaterThan(tester.getSize(find.text(elsewhere)).height * 1.5),
      );
      expect(labelled('Start game'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(labelled(RegExp(r': \d+ points')), findsNothing);
      expect(find.byType(Tappable), findsNothing);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('it carries on by itself when the other is closed, in the '
        'game as the other left it', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = MemoryStorage();
      final lock = HeldElsewhere();
      await pumpTab(tester, lock: lock, storage: storage);
      expect(find.text(elsewhere), findsOneWidget);

      // The other tab plays on, and is then closed.
      storage.entries['luminor.game'] = saveGame(rules, left);
      lock.handOver();
      await tester.pumpAndSettle();
      expect(find.text(elsewhere), findsNothing);
      expect(labelled(RegExp(r'^Ann: 0 points, 3 tokens')), findsOneWidget);
      expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('with no game left, it comes to the set-up screen as the '
        'other left that', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = MemoryStorage();
      final lock = HeldElsewhere();
      await pumpTab(tester, lock: lock, storage: storage);

      storage.entries['luminor.names'] = jsonEncode(['Ann', 'Bob', 'Cy']);
      lock.handOver();
      await tester.pumpAndSettle();
      expect(find.text(elsewhere), findsNothing);
      expect(labelled('Start game'), findsOneWidget);
      expect(find.byType(TextField).hitTestable(), findsNWidgets(3));
      expect(find.text('Cy'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('on a phone the invitation to full screen comes after the '
        'wait, not before', (tester) async {
      final handle = tester.ensureSemantics();
      final lock = HeldElsewhere();
      await pumpTab(
        tester,
        lock: lock,
        storage: MemoryStorage(),
        immersive: FakeHandheld(),
      );
      expect(find.text(elsewhere), findsOneWidget);
      expect(find.text('Full screen'), findsNothing);

      lock.handOver();
      await tester.pumpAndSettle();
      expect(find.text(elsewhere), findsNothing);
      expect(labelled('Full screen'), findsOneWidget);
      handle.dispose();
    });

    for (final size in const [
      Size(640, 360),
      Size(412, 915),
      Size(1920, 1080),
    ]) {
      testWidgets('what the waiting tab says fits the screen: '
          '${size.width.round()}x${size.height.round()}', (tester) async {
        await pumpTab(tester, lock: HeldElsewhere(), storage: MemoryStorage());
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final said = tester.getRect(find.text(elsewhere));
        expect(said.left, greaterThanOrEqualTo(0));
        expect(said.right, lessThanOrEqualTo(size.width));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('who goes first', () {
    Finder place(int player) =>
        labelled(RegExp('^Player $player goes first')).first;

    testWidgets('each name is followed by its place in the turn order, and '
        'left alone every place shows a die', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: ['Ann', 'Bob', 'Cy']);

      for (var i = 0; i < 3; i++) {
        final box = tester.getRect(find.byType(TextField).at(i));
        final at = tester.getRect(place(i + 1));
        expect(at.left, greaterThan(box.right));
        expect(at.top, box.top);
        expect(at.bottom, box.bottom);
      }
      // Who goes first is drawn at random, and a die in each place says so.
      // Nothing else there does: no die of its own, and no line of text.
      final dice = find.byIcon(Icons.casino);
      expect(dice, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        final at = tester.getRect(place(i + 1));
        final die = tester.getRect(dice.at(i));
        expect(at.contains(die.topLeft), isTrue);
        expect(at.contains(die.bottomRight), isTrue);
      }
      expect(find.text('?'), findsNothing);
      expect(find.textContaining('Turn'), findsNothing);
      handle.dispose();
    });

    testWidgets('tapping a place makes that player the first, and tapping '
        'the first again leaves it to chance', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: ['Ann', 'Bob', 'Cy']);
      double height(String text) => tester.getCenter(find.text(text)).dy;

      // The others follow round the list.
      await tapLabel(tester, 'Player 2 goes first');
      expect(labelled('Player 2 goes first, chosen'), findsOneWidget);
      expect(labelled('Player 3 goes first, now 2nd'), findsOneWidget);
      expect(labelled('Player 1 goes first, now 3rd'), findsOneWidget);
      expect(find.byIcon(Icons.casino), findsNothing);
      expect(height('3rd'), lessThan(height('1st')));
      expect(height('1st'), lessThan(height('2nd')));

      // Another place takes it over.
      await tapLabel(tester, 'Player 3 goes first, now 2nd');
      expect(labelled('Player 3 goes first, chosen'), findsOneWidget);
      expect(labelled('Player 1 goes first, now 2nd'), findsOneWidget);
      expect(labelled('Player 2 goes first, now 3rd'), findsOneWidget);

      await tapLabel(tester, 'Player 3 goes first, chosen');
      expect(find.byIcon(Icons.casino), findsNWidgets(3));
      expect(labelled('Player 3 goes first'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a player who is no longer among those playing cannot go '
        'first', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: ['Ann', 'Bob', 'Cy']);
      await tapLabel(tester, 'Player 3 goes first');
      await tapLabel(tester, '2 players');
      expect(find.byIcon(Icons.casino), findsNWidgets(2));

      // One who still is keeps the place.
      await tapLabel(tester, 'Player 2 goes first');
      await tapLabel(tester, '4 players');
      expect(labelled('Player 2 goes first, chosen'), findsOneWidget);
      expect(labelled('Player 1 goes first, now 4th'), findsOneWidget);
      handle.dispose();
    });

    const names = ['Ann', 'Bob', 'Cy'];
    for (var first = 0; first < names.length; first++) {
      testWidgets('the player chosen starts the game: ${names[first]}', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpApp(tester, names: names);
        await tapLabel(tester, 'Player ${first + 1} goes first');
        await tapLabel(tester, 'Start game');
        expect(
          labelled(RegExp('^${names[first]}, to play: 0 points')),
          findsOneWidget,
        );
        handle.dispose();
      });
    }

    testWidgets('the choice is for one game: back at the set-up screen it is '
        'left to chance again', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: names);
      await tapLabel(tester, 'Player 3 goes first');
      await tapLabel(tester, 'Start game');
      expect(labelled(RegExp(r'^Cy, to play:')), findsOneWidget);

      await tapLabel(tester, RegExp(r'^Menu'));
      await tapLabel(tester, 'New game');
      await tapLabel(tester, 'Abandon game');
      expect(find.byIcon(Icons.casino), findsNWidgets(3));
      handle.dispose();
    });

    for (final size in const [
      Size(480, 320),
      Size(320, 568),
      Size(1920, 1080),
    ]) {
      testWidgets('the die is whole and in the middle of its place, however '
          'narrow that is: ${size.width.round()}x${size.height.round()}', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpApp(tester, size: size, names: ['Ann', 'Bob', 'Cy', 'Dee']);
        await tester.pumpAndSettle();
        final dice = find.byIcon(Icons.casino);
        expect(dice, findsNWidgets(4));
        for (var i = 0; i < 4; i++) {
          final at = tester.getRect(place(i + 1));
          final die = tester.getRect(dice.at(i));
          // Shrunk to fit where it has to be, and never squeezed.
          expect(die.width, closeTo(die.height, 0.01));
          expect(die.width, lessThan(at.width));
          expect(die.height, lessThan(at.height));
          expect(die.center.dx, closeTo(at.center.dx, 0.01));
          expect(die.center.dy, closeTo(at.center.dy, 0.01));
        }
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }
  });

  group('the table of players', () {
    Finder box(int index) => find.byType(TextField).at(index);
    Rect count(WidgetTester tester, int players) =>
        tester.getRect(labelled('$players players').first);

    testWidgets('the buttons for the number of players stand well to the '
        'left of it, each by the row of the last of that many', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: ['Ann', 'Bob']);
      // Two are playing. Their button is by the second row, and the others
      // go on down where the rows of a third and a fourth would be.
      final apart = tester.getRect(box(1)).top - tester.getRect(box(0)).top;
      expect(count(tester, 2).top, tester.getRect(box(1)).top);
      expect(count(tester, 2).bottom, tester.getRect(box(1)).bottom);
      expect(count(tester, 3).top - count(tester, 2).top, closeTo(apart, 0.01));
      expect(count(tester, 4).top - count(tester, 3).top, closeTo(apart, 0.01));
      expect(count(tester, 3).left, count(tester, 2).left);
      // They stand off from the row by a good deal more than the parts of
      // the row do from each other.
      final avatar = tester.getRect(labelled('Avatar for Player 2').first);
      final between = tester.getRect(box(1)).left - avatar.right;
      expect(avatar.left - count(tester, 2).right, greaterThan(between * 3));

      // With four playing, none of them has moved, and each is by its row.
      final before = [for (var n = 2; n <= 4; n++) count(tester, n)];
      await tapLabel(tester, '4 players');
      expect([for (var n = 2; n <= 4; n++) count(tester, n)], before);
      for (var n = 2; n <= 4; n++) {
        expect(count(tester, n).top, tester.getRect(box(n - 1)).top);
      }
      expect(find.byType(TextField).hitTestable(), findsNWidgets(4));
      handle.dispose();
    });

    testWidgets('the row of a player who is not playing is there, drawn '
        'faintly, and nothing in it can be used', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: ['Ann', 'Bob', 'Cy']);
      Finder faint(int index) => find.ancestor(
        of: box(index),
        matching: find.byWidgetPredicate(
          (widget) => widget is Opacity && widget.opacity < 1,
        ),
      );
      // Three are playing. The row of a fourth is in line with theirs.
      expect(find.byType(TextField), findsNWidgets(4));
      expect(faint(2), findsNothing);
      expect(faint(3), findsOneWidget);
      final third = tester.getRect(box(2));
      final fourth = tester.getRect(box(3));
      expect(fourth.left, closeTo(third.left, 0.01));
      expect(fourth.width, closeTo(third.width, 0.01));
      expect(fourth.height, closeTo(third.height, 0.01));
      expect(
        fourth.top - third.top,
        closeTo(third.top - tester.getRect(box(1)).top, 0.01),
      );

      // Nothing of it is read out, and it takes neither a tap nor typing.
      expect(labelled('Avatar for Player 4'), findsNothing);
      expect(labelled(RegExp('^Player 4 goes first')), findsNothing);
      expect(find.byType(TextField).hitTestable(), findsNWidgets(3));
      await tester.tapAt(tester.getCenter(box(3)));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.text('Avatar for Player 4'), findsNothing);
      // The button beside it is as it always is.
      expect(canTap(tester, '4 players'), isTrue);

      // A name stays in the box of a player who stops playing, to be theirs
      // again if they come back, but the game is not for them.
      await tapLabel(tester, '2 players');
      expect(find.text('Cy'), findsOneWidget);
      expect(faint(2), findsOneWidget);
      expect(find.byType(TextField).hitTestable(), findsNWidgets(2));
      await tapLabel(tester, '3 players');
      expect(faint(2), findsNothing);
      expect(find.text('Cy'), findsOneWidget);
      await tapLabel(tester, '2 players');
      await tapLabel(tester, 'Start game');
      expect(labelled(RegExp(r': 0 points, 0 tokens')), findsNWidgets(2));
      expect(labelled(RegExp(r'^Cy')), findsNothing);
      handle.dispose();
    });

    testWidgets('each of those buttons shows that many people, one behind '
        'another', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      for (var players = 2; players <= 4; players++) {
        final people = find.descendant(
          of: labelled('$players players'),
          matching: find.byIcon(Icons.person),
        );
        expect(people, findsNWidgets(players));
        // Each is further right than the last, by less than it is wide.
        final wide = tester.getSize(people.first).width;
        final lefts = [
          for (var i = 0; i < players; i++) tester.getRect(people.at(i)).left,
        ]..sort();
        for (var i = 1; i < players; i++) {
          expect(lefts[i] - lefts[i - 1], greaterThan(0));
          expect(lefts[i] - lefts[i - 1], lessThan(wide));
        }
      }
      handle.dispose();
    });

    for (final size in const [Size(915, 412), Size(412, 915)]) {
      testWidgets('the button that starts the game is at the top, on the '
          'line of the title, and the table is in the middle of the width: '
          '${size.width.round()}x${size.height.round()}', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpApp(tester, size: size, names: ['Ann', 'Bob', 'Cy']);
        final name = tester.getRect(title);
        final start = tester.getRect(labelled('Start game').first);
        expect(start.center.dy, closeTo(name.center.dy, 1));
        expect(start.left, greaterThan(name.right));
        expect(start.bottom, lessThan(tester.getRect(box(0)).top));
        // It is as far from the right edge as the title is from the left.
        expect(size.width - start.right, closeTo(name.left, 0.01));

        final left = count(tester, 2).left;
        final right = tester
            .getRect(labelled('Player 1 goes first').first)
            .right;
        expect((left + right) / 2, closeTo(size.width / 2, 0.01));
        handle.dispose();
      });
    }

    testWidgets('a player who typed no name is not given "Player 2" as one '
        'they typed', (tester) async {
      final handle = tester.ensureSemantics();
      // The names of the last game, as the game had them.
      final storage = await pumpApp(
        tester,
        names: ['Ann', 'Player 2', 'Player 3'],
      );
      String typed(int index) =>
          tester.widget<TextField>(box(index)).controller!.text;
      expect([typed(0), typed(1), typed(2)], ['Ann', '', '']);

      // The game still calls them that, and so does what is kept.
      await tapLabel(tester, 'Start game');
      expect(labelled(RegExp(r'^Player 2.*: 0 points')), findsOneWidget);
      expect(jsonDecode(storage.entries['luminor.names']!), [
        'Ann',
        'Player 2',
        'Player 3',
      ]);
      // And back at the set-up screen their boxes are empty again.
      await tapLabel(tester, RegExp(r'^Menu'));
      await tapLabel(tester, 'New game');
      await tapLabel(tester, 'Abandon game');
      expect([typed(0), typed(1), typed(2)], ['Ann', '', '']);
      handle.dispose();
    });
  });

  group('avatars', () {
    Finder avatarOf(int player) => labelled('Avatar for Player $player').first;
    Finder shows(int player, int avatar) => find.descendant(
      of: avatarOf(player),
      matching: find.byWidgetPredicate(
        (widget) => widget is AvatarDisc && widget.avatar == avatar,
      ),
    );

    testWidgets('each player has one, to the left of their name', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: ['Ann', 'Bob', 'Cy']);
      for (var i = 0; i < 3; i++) {
        final box = tester.getRect(find.byType(TextField).at(i));
        final at = tester.getRect(avatarOf(i + 1));
        expect(at.right, lessThan(box.left));
        expect(at.top, box.top);
        expect(at.bottom, box.bottom);
        // To begin with, each has a different one.
        expect(shows(i + 1, i), findsOneWidget);
      }
      handle.dispose();
    });

    testWidgets('tapping one brings up a screen to pick another from', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(tester, names: ['Ann', 'Bob']);
      await tapLabel(tester, 'Avatar for Player 2');
      // A screen of its own: the names are gone, and all the avatars are
      // there, in rows.
      expect(find.text('Avatar for Bob'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(labelled('Start game'), findsNothing);
      expect(labelled(RegExp(r'^Avatar \d+')), findsNWidgets(avatarCount));
      expect(labelled('Avatar 2, chosen'), findsOneWidget);

      await tapLabel(tester, 'Avatar 7');
      expect(find.text('Avatar for Bob'), findsNothing);
      expect(find.text('Ann'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(shows(2, 6), findsOneWidget);
      expect(shows(1, 0), findsOneWidget);

      // Leaving the screen without picking changes nothing.
      await tapLabel(tester, 'Avatar for Player 1');
      expect(find.text('Avatar for Ann'), findsOneWidget);
      await tapLabel(tester, 'Back to the names');
      expect(shows(1, 0), findsOneWidget);

      // They are kept with the names.
      await tapLabel(tester, 'Start game');
      expect(jsonDecode(storage.entries['luminor.avatars']!), [0, 6]);
      handle.dispose();
    });

    testWidgets('the ones chosen last time are shown again', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: ['Ann', 'Bob'], avatars: [5, 3]);
      expect(shows(1, 5), findsOneWidget);
      expect(shows(2, 3), findsOneWidget);
      // A third player gets the first that neither has.
      await tapLabel(tester, '3 players');
      expect(shows(3, 0), findsOneWidget);
      handle.dispose();
    });

    Iterable<AvatarDisc> discs(WidgetTester tester) => tester.widgetList(
      find.descendant(
        of: find.byType(PlayerPanel),
        matching: find.byType(AvatarDisc),
      ),
    );

    /// The avatars in the hands, in the order of the players.
    List<int> inHands(WidgetTester tester) => [
      for (final disc in discs(tester)) disc.avatar,
    ];

    /// Which of them are drawn as that of the player to move.
    List<int> marked(WidgetTester tester) => [
      for (final (i, disc) in discs(tester).indexed)
        if (disc.marked) i,
    ];

    testWidgets('they are in the hands, and that of the player to move is '
        'marked', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(
        tester,
        names: ['Ann', 'Bob', 'Cat'],
        avatars: [5, 3, 8],
      );
      await tapLabel(tester, 'Avatar for Player 3');
      await tapLabel(tester, 'Avatar 11');
      // Bob goes first, and still has the second hand and his own avatar.
      await tapLabel(tester, RegExp('^Player 2 goes first'));
      await tapLabel(tester, 'Start game');
      expect(labelled(RegExp(r'^Bob, to play')), findsOneWidget);
      expect(inHands(tester), [5, 3, 10]);
      expect(marked(tester), [1]);

      // It is at the left of the hand, large, with the name beside it.
      for (final (i, name) in ['Ann', 'Bob', 'Cat'].indexed) {
        final panel = panelOf(tester, i);
        final at = tester.getRect(
          find.descendant(
            of: find.byType(PlayerPanel).at(i),
            matching: find.byType(AvatarDisc),
          ),
        );
        final written = tester.getRect(
          find.descendant(
            of: find.byType(PlayerPanel).at(i),
            matching: find.text(name),
          ),
        );
        expect(at.left - panel.left, lessThan(at.width * 0.2));
        expect(at.height, greaterThan(panel.height * 0.4));
        expect(written.left, greaterThan(at.right));
        expect(written.right, lessThan(panel.right));
        expect(written.top, greaterThan(panel.top));
        expect(written.bottom, lessThan(at.center.dy));
      }

      // The mark goes on to the next player with the turn, and the names
      // stay where they are.
      final before = tester.getRect(find.text('Bob'));
      for (final name in ['white', 'green', 'red']) {
        await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
      }
      await tapLabel(tester, 'Take');
      expect(inHands(tester), [5, 3, 10]);
      expect(marked(tester), [2]);
      expect(tester.getRect(find.text('Bob')), before);

      // What was kept is what a page opened again has.
      expect(jsonDecode(storage.entries['luminor.avatars']!), [5, 3, 10]);
      handle.dispose();
    });

    testWidgets('one that another player has can be picked as well', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(tester, names: ['Ann', 'Bob', 'Cat']);
      await tapLabel(tester, 'Avatar for Player 2');
      // Those that the others have can be tapped, and are drawn like the rest.
      for (var i = 1; i <= avatarCount; i++) {
        expect(canTap(tester, RegExp('^Avatar $i(, chosen)?\$')), isTrue);
      }
      expect(
        find.ancestor(
          of: find.byType(AvatarDisc),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      await tapLabel(tester, 'Avatar 1');
      expect(shows(1, 0), findsOneWidget);
      expect(shows(2, 0), findsOneWidget);
      expect(shows(3, 2), findsOneWidget);

      // They both have it in the game, and on the set-up screen after it.
      await tapLabel(tester, 'Start game');
      expect(inHands(tester), [0, 0, 2]);
      expect(jsonDecode(storage.entries['luminor.avatars']!), [0, 0, 2]);
      await tapLabel(tester, RegExp('^Menu'));
      await tapLabel(tester, 'New game');
      await tapLabel(tester, 'Abandon game');
      expect(shows(1, 0), findsOneWidget);
      expect(shows(2, 0), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a game that is come back to has them too', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: game(['Ann', 'Bob']), avatars: [9, 4]);
      expect(inHands(tester), [9, 4]);
      // The set-up screen has the same ones after it.
      await tapLabel(tester, RegExp('^Menu'));
      await tapLabel(tester, 'New game');
      await tapLabel(tester, 'Abandon game');
      expect(shows(1, 9), findsOneWidget);
      expect(shows(2, 4), findsOneWidget);

      // So has one whose players have the same.
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, savedGame: game(['Ann', 'Bob']), avatars: [4, 4]);
      expect(inHands(tester), [4, 4]);
      handle.dispose();
    });

    testWidgets('a game with none kept beside it, or not enough of them, is '
        'given some', (tester) async {
      await pumpApp(tester, savedGame: game(['Ann', 'Bob', 'Cat', 'Dan']));
      expect(inHands(tester), [0, 1, 2, 3]);
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        savedGame: game(['Ann', 'Bob', 'Cat']),
        avatars: [1, 99],
      );
      expect(inHands(tester), [1, 0, 2]);
    });

    testWidgets('what one player picks changes nobody else\'s, whether they '
        'are playing or not', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(tester, names: ['Ann', 'Bob']);
      // Ann picks the one that the row of a third player has. Whoever joins
      // there has it all the same.
      await tapLabel(tester, 'Avatar for Player 1');
      await tapLabel(tester, 'Avatar 3');
      expect(shows(1, 2), findsOneWidget);
      await tapLabel(tester, '3 players');
      expect(shows(3, 2), findsOneWidget);
      // Bob picks it too, and all three have the same.
      await tapLabel(tester, 'Avatar for Player 2');
      await tapLabel(tester, 'Avatar 3');
      for (var player = 1; player <= 3; player++) {
        expect(shows(player, 2), findsOneWidget);
      }
      // With two to play again, Ann picks the one that the fourth row has.
      await tapLabel(tester, '2 players');
      await tapLabel(tester, 'Avatar for Player 1');
      await tapLabel(tester, 'Avatar 4');
      await tapLabel(tester, '4 players');
      for (final (i, avatar) in [3, 2, 2, 3].indexed) {
        expect(shows(i + 1, avatar), findsOneWidget);
      }

      // So it is in the game, and in what is kept of those who sit it out.
      await tapLabel(tester, '2 players');
      await tapLabel(tester, 'Start game');
      expect(inHands(tester), [3, 2]);
      expect(jsonDecode(storage.entries['luminor.avatars']!), [3, 2]);
      expect(jsonDecode(storage.entries['luminor.otherAvatars']!), [2, 3]);

      // Back from that game Bob picks the same as Ann, which the fourth has
      // as well, and that changes only his.
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'New game');
      await tapLabel(tester, 'Abandon game');
      await tapLabel(tester, 'Avatar for Player 2');
      await tapLabel(tester, 'Avatar 4');
      await tapLabel(tester, '4 players');
      for (final (i, avatar) in [3, 3, 2, 3].indexed) {
        expect(shows(i + 1, avatar), findsOneWidget);
      }
      handle.dispose();
    });

    testWidgets('those who sit a game out have their names and avatars again '
        'when it is left, and play with them when they join', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(tester, names: ['Ann', 'Bob', 'Cy']);
      // The third has an avatar of their own choosing, and the fourth a name.
      await tapLabel(tester, 'Avatar for Player 3');
      await tapLabel(tester, 'Avatar 9');
      await tapLabel(tester, '4 players');
      await tester.enterText(find.byType(TextField).at(3), ' Di ');
      await tapLabel(tester, '2 players');
      await tapLabel(tester, 'Start game');
      expect(inHands(tester), [0, 1]);
      // They are kept as well, beside those who play.
      expect(jsonDecode(storage.entries['luminor.names']!), ['Ann', 'Bob']);
      expect(jsonDecode(storage.entries['luminor.avatars']!), [0, 1]);
      expect(jsonDecode(storage.entries['luminor.otherNames']!), ['Cy', 'Di']);
      expect(jsonDecode(storage.entries['luminor.otherAvatars']!), [8, 3]);

      // Back from that game two are to play, as in it, and the other two
      // are as they were.
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'New game');
      await tapLabel(tester, 'Abandon game');
      expect(find.byType(TextField).hitTestable(), findsNWidgets(2));
      expect(find.text('Cy'), findsOneWidget);
      expect(find.text('Di'), findsOneWidget);
      await tapLabel(tester, '4 players');
      expect(shows(3, 8), findsOneWidget);
      expect(shows(4, 3), findsOneWidget);
      await tapLabel(tester, 'Start game');
      expect(inHands(tester), [0, 1, 8, 3]);
      expect(labelled(RegExp(r'^Cy.*: 0 points')), findsOneWidget);
      expect(labelled(RegExp(r'^Di.*: 0 points')), findsOneWidget);
      // Nobody sits that one out.
      expect(jsonDecode(storage.entries['luminor.otherNames']!), isEmpty);
      expect(jsonDecode(storage.entries['luminor.otherAvatars']!), isEmpty);
      handle.dispose();
    });

    testWidgets('they have them on the next visit as well, also where a game '
        'was left', (tester) async {
      final handle = tester.ensureSemantics();
      // The third had typed no name.
      final storage = MemoryStorage({
        'luminor.names': '["Ann","Bob"]',
        'luminor.avatars': '[4,0]',
        'luminor.otherNames': '["","Di"]',
        'luminor.otherAvatars': '[7,2]',
      });
      Future<void> seeThem() async {
        expect(find.byType(TextField).hitTestable(), findsNWidgets(2));
        expect(find.text('Di'), findsOneWidget);
        await tapLabel(tester, '4 players');
        for (final (i, avatar) in [4, 0, 7, 2].indexed) {
          expect(shows(i + 1, avatar), findsOneWidget);
        }
        final names = tester.widgetList<TextField>(find.byType(TextField));
        expect(
          [for (final name in names) name.controller!.text],
          ['Ann', 'Bob', '', 'Di'],
        );
      }

      await pumpTab(tester, lock: const NoGameLock(), storage: storage);
      await seeThem();

      await tester.pumpWidget(const SizedBox());
      storage.entries['luminor.game'] = saveGame(rules, game(['Ann', 'Bob']));
      await pumpTab(tester, lock: const NoGameLock(), storage: storage);
      expect(inHands(tester), [4, 0]);
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'New game');
      await tapLabel(tester, 'Abandon game');
      await seeThem();
      handle.dispose();
    });

    testWidgets('what was kept of those who sat out is made the best of '
        'where it does not fit', (tester) async {
      final handle = tester.ensureSemantics();
      // More of them than there are rows, one with an avatar that there is
      // not, and one with the avatar of somebody who played.
      await pumpTab(
        tester,
        lock: const NoGameLock(),
        storage: MemoryStorage({
          'luminor.names': '["Ann","Bob"]',
          'luminor.avatars': '[4,0]',
          'luminor.otherNames': '["Di","Ed","Flo"]',
          'luminor.otherAvatars': '[99,4]',
        }),
      );
      expect(tester.takeException(), isNull);
      await tapLabel(tester, '4 players');
      final names = tester.widgetList<TextField>(find.byType(TextField));
      expect(
        [for (final name in names) name.controller!.text],
        ['Ann', 'Bob', 'Di', 'Ed'],
      );
      // The third has the first that nobody has. The fourth keeps the one
      // that was kept, as two have the same if they were given it.
      for (final (i, avatar) in [4, 0, 1, 4].indexed) {
        expect(shows(i + 1, avatar), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    test('whoever has none is given the first that nobody has', () {
      expect(avatarsFor([], 4), [0, 1, 2, 3]);
      expect(avatarsFor([5, 3], 4), [5, 3, 0, 1]);
      // Two that are the same stay so.
      expect(avatarsFor([1, 1, 0], 4), [1, 1, 0, 2]);
      // There are none with these numbers.
      expect(avatarsFor([-1, 99, 2], 3), [0, 1, 2]);
    });
  });

  group('an on-screen keyboard over the set-up screen', () {
    /// Brings a keyboard this high up from the bottom of the screen. A
    /// height of nothing takes it away again.
    Future<void> keyboard(WidgetTester tester, double height) async {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
    }

    Finder box(int index) => find.byType(TextField).at(index);

    bool typingIn(WidgetTester tester, int index) =>
        tester.widget<TextField>(box(index)).focusNode!.hasFocus;

    testWidgets('the name being typed is kept in view above the keyboard', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      // A phone on its side, and a keyboard that leaves a strip 140 high.
      const size = Size(780, 360);
      const strip = 140.0;
      await pumpApp(tester, size: size);
      await tapLabel(tester, '4 players');
      // Without a keyboard everything is in view, and nothing moves.
      expect(tester.getRect(box(3)).bottom, lessThan(size.height));
      final before = tester.getTopLeft(title);

      await tester.tap(box(2));
      await keyboard(tester, size.height - strip);
      // The third box would be cut off below the strip. The screen has
      // moved to it, and it is still the one being typed in.
      expect(typingIn(tester, 2), isTrue);
      expect(tester.getRect(box(2)).top, greaterThanOrEqualTo(0));
      expect(tester.getRect(box(2)).bottom, lessThanOrEqualTo(strip));
      expect(tester.getTopLeft(title).dy, lessThan(before.dy));

      await tester.enterText(box(2), 'Cy');
      await tester.pumpAndSettle();
      expect(tester.getRect(box(2)).bottom, lessThanOrEqualTo(strip));

      // The keyboard's own key goes on to the next name, and the screen
      // follows.
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(typingIn(tester, 3), isTrue);
      expect(tester.getRect(box(3)).top, greaterThanOrEqualTo(0));
      expect(tester.getRect(box(3)).bottom, lessThanOrEqualTo(strip));

      // A finger moves the screen too, to a name that is out of view.
      expect(tester.getRect(box(0)).bottom, lessThan(0));
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(box(0)).top, greaterThanOrEqualTo(0));
      await tester.tap(box(0));
      await tester.pumpAndSettle();
      expect(typingIn(tester, 0), isTrue);
      expect(tester.getRect(box(0)).bottom, lessThanOrEqualTo(strip));

      // With the keyboard gone the whole screen is to be seen again, and
      // what was typed is there.
      await keyboard(tester, 0);
      expect(tester.getTopLeft(title).dy, greaterThanOrEqualTo(0));
      expect(tester.getRect(box(3)).bottom, lessThan(size.height));
      expect(find.text('Cy'), findsOneWidget);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    // In a browser with a screen reader on, each thing that is spoken is an
    // element of the page, and the box being typed in is one of them. If it
    // is moved among the others, or put into another, the browser takes the
    // focus from it and the keyboard goes away. So when a keyboard comes up
    // the box, and whatever it is in, has to stay what it was and where it
    // was among its neighbours.
    for (final (size, players) in const [
      (Size(640, 360), 3),
      (Size(780, 360), 4),
      (Size(1280, 800), 4),
      (Size(480, 800), 3),
      (Size(412, 915), 4),
    ]) {
      for (final reported in [true, false]) {
        testWidgets('to a screen reader the box being typed in stays where it '
            'is among the others: ${size.width.round()}x'
            '${size.height.round()}, $players players, the keyboard '
            '${reported ? 'reported' : 'making the page shorter'}', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          await pumpApp(tester, size: size);
          await tapLabel(tester, '$players players');
          await tester.tap(box(players - 1));
          await tester.pumpAndSettle();

          // What the box is to a screen reader, by the label it is spoken
          // with.
          SemanticsNode spoken() =>
              tester.getSemantics(labelled('Player $players').first);

          // The box and everything it is in, each with its neighbours in the
          // order they are read out.
          List<(int, List<int>)> place() {
            final all = <(int, List<int>)>[];
            SemanticsNode? node = spoken();
            while (node != null && node.parent != null) {
              all.add((
                node.id,
                [
                  for (final beside in node.parent!.debugListChildrenInOrder(
                    DebugSemanticsDumpOrder.traversalOrder,
                  ))
                    beside.id,
                ],
              ));
              node = node.parent;
            }
            return all;
          }

          // The row the box is in, and the table the row is in, are read
          // out in an order that is given, not one that goes by where
          // things lie: that one changes as the screen moves.
          final inRow = spoken().parent!;
          for (final node in [inRow, inRow.parent!]) {
            for (final beside in node.parent!.debugListChildrenInOrder(
              DebugSemanticsDumpOrder.traversalOrder,
            )) {
              expect(beside.sortKey, isA<OrdinalSortKey>());
            }
          }

          final before = place();
          final strip = (size.height * 0.36).roundToDouble();
          if (reported) {
            await keyboard(tester, size.height - strip);
          } else {
            tester.view.physicalSize = Size(size.width, strip);
            await tester.pumpAndSettle();
          }
          expect(typingIn(tester, players - 1), isTrue);
          final after = place();
          expect(
            [for (final (id, _) in after) id],
            [for (final (id, _) in before) id],
            reason: 'the box is still the same thing, inside the same things',
          );
          for (var level = 0; level < before.length; level++) {
            final was = before[level].$2;
            final now = after[level].$2;
            expect(
              now.where(was.contains),
              was.where(now.contains),
              reason: 'what is still beside it is in the same order',
            );
          }
          handle.dispose();
        });
      }
    }

    testWidgets('on a screen held upright it does not lay the screen out as '
        'if it were on its side', (tester) async {
      // Not a phone as far as the page knows, so nothing asks to be turned.
      const size = Size(412, 915);
      await pumpApp(tester, size: size);
      // Upright, everything is drawn larger for the width than it is on a
      // screen on its side.
      double apart() => tester.getRect(box(1)).top - tester.getRect(box(0)).top;
      final upright = apart();

      await tester.tap(box(1));
      await tester.enterText(box(1), 'Di');
      // A keyboard so high that what is left is wider than it is high.
      await keyboard(tester, 640);
      expect(apart(), upright);
      expect(typingIn(tester, 1), isTrue);
      expect(tester.getRect(box(1)).top, greaterThanOrEqualTo(0));
      expect(tester.getRect(box(1)).bottom, lessThanOrEqualTo(915 - 640));
      expect(find.text('Di'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('where the page itself is made shorter instead, the name '
        'being typed is kept in view all the same', (tester) async {
      final handle = tester.ensureSemantics();
      // Some browsers shrink the page to the strip rather than reporting a
      // keyboard: a phone asking for the desktop site does.
      await pumpApp(tester, size: const Size(780, 360));
      await tapLabel(tester, '4 players');
      await tester.tap(box(3));
      await tester.enterText(box(3), 'Di');
      tester.view.physicalSize = const Size(780, 140);
      await tester.pumpAndSettle();
      expect(typingIn(tester, 3), isTrue);
      expect(tester.getRect(box(3)).top, greaterThanOrEqualTo(0));
      expect(tester.getRect(box(3)).bottom, lessThanOrEqualTo(140));

      // Upright, the strip that is left can be wider than it is high. The
      // screen is then laid out as on its side, and the box in hand is still
      // the one being typed in, with what was typed.
      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpAndSettle();
      expect(typingIn(tester, 3), isTrue);
      tester.view.physicalSize = const Size(412, 260);
      await tester.pumpAndSettle();
      expect(typingIn(tester, 3), isTrue);
      expect(find.text('Di'), findsOneWidget);
      expect(tester.getRect(box(3)).top, greaterThanOrEqualTo(0));
      expect(tester.getRect(box(3)).bottom, lessThanOrEqualTo(260));
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  });

  testWidgets('tokens go to the staging area and are taken from there', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final storage = await pumpApp(tester, savedGame: game(['Ann', 'Bob']));
    await tester.pumpAndSettle();
    expect(
      labelled(RegExp(r'^Ann, to play: 0 points, 0 tokens')),
      findsOneWidget,
    );

    // Nothing staged: there are no buttons, and nothing says where what she
    // stages will lie.
    for (final button in ['Take', 'Buy', 'Reserve', 'Cancel move']) {
      expect(labelled(button), findsNothing);
    }
    expect(labelled('Skip turn'), findsNothing);
    expect(find.textContaining('Tap'), findsNothing);

    // It lies under the hands, in the first of three places that are for whoever is to
    // move.
    final hands = panelOf(tester, 0).expandToInclude(panelOf(tester, 1));
    Rect staged(String name) => tester.getRect(labelled('Staged: $name token'));
    await tapLabel(tester, RegExp(r'^Supply: 4 white'));
    final first = staged('white');
    expect(first.top, greaterThan(hands.bottom));
    expect(first.right, lessThan(hands.right));
    // Another goes to the next place, and the first does not move.
    await tapLabel(tester, RegExp(r'^Supply: 4 green'));
    final second = staged('green');
    expect(staged('white'), first);
    expect(second.overlaps(first), isFalse);
    expect(second.top, greaterThan(hands.bottom));
    expect(labelled('Supply: 4 white, 1 picked'), findsOneWidget);
    // Two different is not a complete move while three resources are left.
    expect(canTap(tester, 'Take'), isFalse);
    // Tokens can only be taken.
    expect(labelled('Buy'), findsNothing);
    expect(labelled('Reserve'), findsNothing);
    // A pair cannot be made once another resource is staged: tapping the
    // pile again does nothing.
    expect(canTap(tester, 'Supply: 4 white, 1 picked'), isFalse);
    await tapLabel(tester, RegExp(r'^Supply: 4 white'));
    expect(labelled('Staged: white token'), findsOneWidget);
    await tapLabel(tester, RegExp('^Supply: 4 $black'));
    final third = staged(black);
    expect(staged('white'), first);
    expect(staged('green'), second);
    expect(canTap(tester, 'Take'), isTrue);
    // With three staged, tapping any pile does nothing.
    for (final r in Resource.values) {
      await tapLabel(tester, RegExp('^Supply: 4 ${defaultLook.wordFor(r)}'));
    }
    expect(labelled(RegExp(r'^Staged: ')), findsNWidgets(3));
    expect(labelled('Staged: red token'), findsNothing);
    expect(labelled('Staged: blue token'), findsNothing);

    // A staged token goes back when it is tapped. The others stay where
    // they are, and the next one takes the place that is free.
    await tapLabel(tester, 'Staged: green token');
    expect(labelled('Staged: green token'), findsNothing);
    expect(labelled('Supply: 4 green'), findsOneWidget);
    expect(canTap(tester, 'Take'), isFalse);
    expect(staged('white'), first);
    expect(staged(black), third);
    await tapLabel(tester, RegExp(r'^Supply: 4 red'));
    expect(staged('red'), second);

    // The cross puts everything back.
    await tapLabel(tester, 'Cancel move');
    expect(labelled(RegExp(r'^Staged: ')), findsNothing);
    expect(labelled('Supply: 4 white'), findsOneWidget);
    expect(
      labelled(RegExp(r'^Ann, to play: 0 points, 0 tokens')),
      findsOneWidget,
    );

    // Two of one resource: tap the same pile twice.
    await tapLabel(tester, RegExp(r'^Supply: 4 blue'));
    await tapLabel(tester, RegExp(r'^Supply: 4 blue'));
    expect(labelled('Staged: blue token'), findsNWidgets(2));
    // A third tap does nothing, nor does one on another pile.
    await tapLabel(tester, RegExp(r'^Supply: 4 blue'));
    await tapLabel(tester, RegExp(r'^Supply: 4 white'));
    expect(labelled('Staged: blue token'), findsNWidgets(2));
    expect(labelled(RegExp(r'^Staged: ')), findsNWidgets(2));
    await tapLabel(tester, 'Take');

    expect(labelled(RegExp(r'^Ann: 0 points, 2 tokens')), findsOneWidget);
    expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
    expect(labelled('Supply: 2 blue'), findsOneWidget);
    expect(labelled(RegExp(r'^Staged: ')), findsNothing);
    // The move was saved.
    final saved = restoreGame(rules, storage.entries['luminor.game'])!.state;
    expect(saved.current, 1);
    expect(saved.players[0].tokens.colours[Resource.blue], 2);
    handle.dispose();
  });

  testWidgets('a card the player can afford can be bought', (tester) async {
    final handle = tester.ensureSemantics();
    // Give Ann exactly what the first tier 1 card in the market costs.
    late GameCard card;
    final start = game(['Ann', 'Bob'], (state) {
      card = rules.data.card(state.market[0][0]!);
      return withTokens(state, Tokens(card.cost));
    });
    final held = card.cost.total;
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    // Nothing marks the card out as one she can afford.
    final inMarket = 'Market: ${describeCard(card)}';
    expect(labelled(inMarket), findsOneWidget);
    expect(labelled(RegExp('afford')), findsNothing);

    // Tapping it moves it to the staging area: it leaves the market. Only
    // the card is staged. What it costs stays in her hand.
    await tapLabel(tester, inMarket);
    expect(labelled(inMarket), findsNothing);
    expect(labelled('Staged: ${describeCard(card)}'), findsOneWidget);
    expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
    expect(labelled(RegExp(r'^Pays|^Free$')), findsNothing);
    expect(
      labelled(RegExp('^Ann, to play: 0 points, $held tokens')),
      findsOneWidget,
    );
    // Nor is it taken off the number of tokens she has.
    expect(find.text('$held/10'), findsOneWidget);
    // It can be bought, or be reserved instead.
    expect(canTap(tester, 'Buy'), isTrue);
    expect(canTap(tester, 'Reserve instead'), isTrue);
    expect(labelled('Take'), findsNothing);

    // Tapping the staged card, or the cross, puts it back.
    await tapLabel(tester, 'Staged: ${describeCard(card)}');
    expect(labelled(inMarket), findsOneWidget);
    expect(labelled(RegExp(r'^Ann, to play: 0 points')), findsOneWidget);
    await tapLabel(tester, inMarket);
    await tapLabel(tester, 'Cancel move');
    expect(labelled(inMarket), findsOneWidget);

    await tapLabel(tester, inMarket);
    await tapLabel(tester, 'Buy');
    expect(
      labelled(RegExp('^Ann: ${card.points} points, 0 tokens, 1 cards')),
      findsOneWidget,
    );
    expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
    final given = defaultLook.wordFor(card.bonus);
    expect(labelled('Ann: 1 $given bonuses, 0 $given tokens'), findsOneWidget);
    expect(labelled(RegExp(r'^Staged: ')), findsNothing);
    handle.dispose();
  });

  testWidgets('how many tokens there are is told of the player to move, and '
      'counts what is staged', (tester) async {
    final handle = tester.ensureSemantics();
    final start = game(['Ann', 'Bob'], (state) {
      final anns = Tokens(Counts([2, 2, 2, 1, 0]), 1);
      final bobs = Tokens(Counts([1, 1, 0, 0, 0]));
      return state.copyWith(
        supply: state.supply - anns - bobs,
        players: [
          state.players[0].copyWith(tokens: anns),
          state.players[1].copyWith(tokens: bobs),
        ],
      );
    });
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    final any = find.textContaining(RegExp(r'^\d+/10$'));
    void expectCount(int count, String reason, {bool staged = false}) {
      expect(any, findsOneWidget, reason: reason);
      expect(find.text('$count/10'), findsOneWidget, reason: reason);
      expect(spoken(tester).where((label) => label.startsWith('Tokens: ')), [
        'Tokens: $count of 10${staged ? ', with what is staged' : ''}',
      ], reason: reason);
    }

    expectCount(8, 'at the beginning of her turn');
    // It is outside the hands, and stays where it is. What is staged comes up over it,
    // and the button that makes the move is in line with it.
    final at = tester.getRect(any);
    expect(at.top, greaterThan(panelOf(tester, 1).bottom));
    await tapLabel(tester, RegExp(r'^Supply: \d+ white$'));
    expectCount(9, 'with one picked', staged: true);
    expect(tester.getRect(any).left, closeTo(at.left, 0.001));
    expect(tester.getRect(any).top, closeTo(at.top, 0.001));
    final staged = tester.getRect(labelled('Staged: white token'));
    expect(staged.bottom, lessThan(at.top));
    final button = tester.getRect(labelled('Take'));
    expect(button.center.dy, closeTo(at.center.dy, 1));
    expect(button.left, greaterThan(at.right));
    await tapLabel(tester, RegExp(r'^Supply: \d+ red$'));
    await tapLabel(tester, RegExp('^Supply: \\d+ $black\$'));
    expectCount(11, 'with three', staged: true);
    await tapLabel(tester, 'Staged: $black token');
    expectCount(10, 'with one of them put back', staged: true);
    await tapLabel(tester, 'Cancel move');
    expectCount(8, 'with all of them put back');

    // A card that is to be reserved brings a wild token with it.
    await tapLabel(tester, 'Tier 3 deck, ${start.decks[2].length} cards left');
    expectCount(9, 'with a card to be reserved', staged: true);
    await tapLabel(tester, 'Cancel move');

    // When the turn passes on it is the next player's.
    await tapLabel(tester, RegExp('^Supply: \\d+ $black'));
    await tapLabel(tester, RegExp('^Supply: \\d+ $black'));
    expectCount(10, 'with two of a kind', staged: true);
    await tester.tap(labelled('Take'));
    await tester.pump();
    // It stays hers until they have all landed in her hand.
    expect(labelled(RegExp(r'^Ann, to play')), findsOneWidget);
    expectCount(10, 'while they are on their way');
    await tester.pumpAndSettle();
    expect(labelled(RegExp(r'^Bob, to play')), findsOneWidget);
    expectCount(2, "at the beginning of Bob's turn");
    handle.dispose();
  });

  testWidgets(
    'a number in a hand fills its symbol, and there is none where the '
    'player has nothing',
    (tester) async {
      final handle = tester.ensureSemantics();
      final start = game(['Ann', 'Bob'], (state) {
        final anns = Tokens(Counts([2, 0, 3, 0, 1]));
        final bobs = Tokens(Counts([0, 1, 0, 0, 0]), 1);
        final hers = rules.data.cards.firstWhere(
          (card) => card.tier == 1 && card.bonus == Resource.green,
        );
        return state.copyWith(
          supply: state.supply - anns - bobs,
          decks: [
            for (final deck in state.decks)
              [
                for (final id in deck)
                  if (id != hers.id) id,
              ],
          ],
          market: [
            for (final row in state.market)
              [for (final id in row) id == hers.id ? null : id],
          ],
          players: [
            state.players[0].copyWith(tokens: anns, cards: [hers.id]),
            state.players[1].copyWith(tokens: bobs),
          ],
        );
      });
      await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      for (final (player, bonuses, tokens) in [
        (0, ['', '', '1', '', ''], ['2', '', '3', '', '1', '']),
        (1, ['', '', '', '', ''], ['', '1', '', '', '', '1']),
      ]) {
        for (final (type, numbers) in [
          (BonusChip, bonuses),
          (TokenDot, tokens),
        ]) {
          final symbols = find.descendant(
            of: find.byType(PlayerPanel).at(player),
            matching: find.byType(type),
          );
          expect(symbols, findsNWidgets(numbers.length));
          for (final (i, number) in numbers.indexed) {
            final symbol = symbols.at(i);
            final written = find.descendant(
              of: symbol,
              matching: find.byType(Text),
            );
            final reason = '$type $i of player $player';
            if (number.isEmpty) {
              expect(written, findsNothing, reason: reason);
              continue;
            }
            expect(tester.widget<Text>(written).data, number, reason: reason);
            final (room, size) = (
              tester.getRect(symbol),
              tester.getRect(written),
            );
            expect(size.width, greaterThan(room.width * 0.9), reason: reason);
            expect(room.expandToInclude(size), room, reason: reason);
          }
        }
      }
      // Whoever cannot see that there is nothing is told so.
      expect(labelled('Ann: 0 blue bonuses, 0 blue tokens'), findsOneWidget);
      expect(labelled('Ann: 0 wild tokens'), findsOneWidget);
      handle.dispose();
    },
  );

  testWidgets('while a move is carried out only the hands that it changes are '
      'built again, and the table never is', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, savedGame: game(['Ann', 'Bob', 'Cleo', 'Dora']));
    await tester.pumpAndSettle();
    for (final colour in ['white', 'blue', 'green']) {
      await tapLabel(tester, RegExp('^Supply: \\d+ $colour'));
    }
    await tester.tap(labelled('Take'));
    await tester.pump();

    List<Widget> hands() => [...tester.widgetList(find.byType(PlayerPanel))];
    Widget table() => tester.widget(find.byType(TableSurface));
    final onTable = table();
    final built = [0, 0, 0, 0];
    var last = hands();
    while (tester.hasRunningAnimations) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = hands();
      for (final (i, hand) in now.indexed) {
        if (!identical(hand, last[i])) built[i]++;
      }
      last = now;
      expect(table(), same(onTable));
    }
    // Hers is for each token that lands. With the last of them the turn passes
    // on, which is all that changes his.
    expect(tokensIn(tester, 0), 3);
    expect(built, [3, 1, 0, 0]);
    handle.dispose();
  });

  testWidgets('a card the player can afford can be reserved instead', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    late GameCard card;
    final start = game(['Ann', 'Bob'], (state) {
      card = rules.data.card(state.market[0][0]!);
      return withTokens(state, Tokens(card.cost));
    });
    final held = card.cost.total;
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    await tapLabel(tester, 'Market: ${describeCard(card)}');
    final staged = 'Staged: ${describeCard(card)}';
    final lies = tester.getRect(labelled(staged));
    final first = tester.getRect(labelled('Buy'));
    final second = tester.getRect(labelled('Reserve instead'));

    // The button to reserve it only says that this is what will be done. It
    // is then the main button that does it, and buying is the other. The
    // wild token that comes with it joins the card, which does not move.
    await tapLabel(tester, 'Reserve instead');
    expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);
    expect(tester.getRect(labelled('Reserve')), first);
    expect(tester.getRect(labelled('Buy instead')), second);
    expect(find.text('Reserve'), findsOneWidget);
    expect(find.text('Buy'), findsOneWidget);
    expect(labelled('Buy'), findsNothing);
    expect(labelled('Reserve instead'), findsNothing);
    expect(labelled('Staged: wild token'), findsOneWidget);
    expect(labelled('Supply: 5 wild, 1 picked'), findsOneWidget);
    expect(tester.getRect(labelled(staged)), lies);

    // The other button goes back to buying it.
    await tapLabel(tester, 'Buy instead');
    expect(tester.getRect(labelled('Buy')), first);
    expect(tester.getRect(labelled('Reserve instead')), second);
    expect(labelled('Staged: wild token'), findsNothing);
    expect(labelled('Supply: 5 wild'), findsOneWidget);
    expect(tester.getRect(labelled(staged)), lies);
    // Put back and staged again, the card is one to buy once more.
    await tapLabel(tester, 'Reserve instead');
    await tapLabel(tester, 'Cancel move');
    await tapLabel(tester, 'Market: ${describeCard(card)}');
    expect(canTap(tester, 'Buy'), isTrue);

    await tapLabel(tester, 'Reserve instead');
    await tapLabel(tester, 'Reserve');

    // She keeps her tokens, and has the card face down and a wild token.
    expect(
      labelled(RegExp('^Ann: 0 points, ${held + 1} tokens, 0 cards')),
      findsOneWidget,
    );
    // It is not her turn any more, so nothing says that she can afford it.
    expect(labelled('Ann: reserved card 1, face down'), findsOneWidget);
    expect(labelled('Ann: 1 wild tokens'), findsOneWidget);
    expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a card the player cannot afford can only be reserved', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final start = game(['Ann', 'Bob']);
    final card = rules.data.card(start.market[2][0]!);
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    await tapLabel(tester, 'Market: ${describeCard(card)}');
    expect(labelled('Staged: ${describeCard(card)}'), findsOneWidget);
    expect(labelled('Buy'), findsNothing);
    expect(canTap(tester, 'Reserve'), isTrue);
    // The wild token that comes with reserving is staged with the card,
    // beside it, and goes back with it.
    final wild = labelled('Staged: wild token');
    expect(
      tester.getRect(wild).left,
      greaterThan(tester.getRect(labelled(RegExp('^Staged: tier 3'))).right),
    );
    expect(labelled('Supply: 5 wild, 1 picked'), findsOneWidget);
    await tapLabel(tester, 'Staged: wild token');
    expect(labelled(RegExp(r'^Staged: ')), findsNothing);
    expect(labelled('Supply: 5 wild'), findsOneWidget);
    await tapLabel(tester, 'Market: ${describeCard(card)}');
    await tapLabel(tester, 'Reserve');

    // Ann now holds the card, face down like every reserved card, and a
    // wild token.
    expect(labelled(RegExp(r'^Ann: 0 points, 1 tokens')), findsOneWidget);
    expect(labelled('Ann: reserved card 1, face down'), findsOneWidget);
    expect(labelled(RegExp(describeCard(card))), findsNothing);
    expect(labelled('Ann: 1 wild tokens'), findsOneWidget);
    expect(labelled('Supply: 4 wild'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('with no wild tokens left, reserving brings none', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    late GameCard cheap;
    // Bob has all the wild tokens, and Ann what one card costs.
    final start = game(['Ann', 'Bob'], (state) {
      cheap = rules.data.card(state.market[0][0]!);
      final hers = withTokens(state, Tokens(cheap.cost));
      return hers.copyWith(
        supply: Tokens(hers.supply.colours),
        players: [
          hers.players[0],
          hers.players[1].copyWith(
            tokens: Tokens(Counts.zero, hers.supply.wild),
          ),
        ],
      );
    });
    final dear = rules.data.card(start.market[2][0]!);
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    // A card that can be bought lies there by itself even when it is to be
    // reserved instead.
    await tapLabel(tester, 'Market: ${describeCard(cheap)}');
    await tapLabel(tester, 'Reserve instead');
    expect(canTap(tester, 'Reserve'), isTrue);
    expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
    // So does one that can only be reserved.
    await tapLabel(tester, 'Market: ${describeCard(dear)}');
    expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
    await tapLabel(tester, 'Reserve');
    expect(labelled('Ann: reserved card 1, face down'), findsOneWidget);
    expect(labelled('Ann: 0 wild tokens'), findsOneWidget);
    handle.dispose();
  });

  testWidgets(
    'the buttons are in a row at the bottom, each always in the same place: '
    'the one that makes the move in the middle, and the others at the right',
    (tester) async {
      final handle = tester.ensureSemantics();
      late GameCard card;
      final start = game(['Ann', 'Bob', 'Cat'], (state) {
        card = rules.data.card(state.market[0][0]!);
        return withTokens(state, Tokens(card.cost));
      });
      await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      Rect at(String label) => tester.getRect(labelled(label));
      final screen = tester.getRect(find.byType(Scaffold));

      await tapLabel(tester, 'Market: ${describeCard(card)}');
      final first = at('Buy');
      final second = at('Reserve instead');
      final cross = at('Cancel move');
      expect(first.center.dx, closeTo(screen.center.dx, 1));
      expect(second.left, greaterThan(first.right));
      expect(cross.left, greaterThan(second.right));
      // As far from the edge as the hands are at the other end.
      expect(screen.right - cross.right, panelOf(tester, 0).left);
      for (final button in [first, second, cross]) {
        expect(button.top, greaterThan(panelOf(tester, 2).bottom));
        expect(button.top, first.top);
        expect(button.bottom, first.bottom);
      }

      // The two change places, and nothing else.
      await tapLabel(tester, 'Reserve instead');
      expect(at('Reserve'), first);
      expect(at('Buy instead'), second);
      expect(at('Cancel move'), cross);

      // Reserving takes the place of buying where a card is too dear.
      await tapLabel(tester, RegExp(r'^Market: tier 3 '));
      expect(at('Reserve'), first);
      expect(at('Cancel move'), cross);
      await tapLabel(tester, RegExp(r'^Tier 2 deck'));
      expect(at('Reserve'), first);
      // Tokens are taken with the same button, by every player.
      for (final (i, name) in ['Ann', 'Bob', 'Cat'].indexed) {
        expect(labelled(RegExp('^$name, to play')), findsOneWidget);
        const colours = ['white', 'blue', 'green'];
        for (final colour in colours) {
          await tapLabel(tester, RegExp('^Supply: \\d+ $colour'));
        }
        expect(at('Take'), first);
        expect(at('Cancel move'), cross);
        // The number of tokens is at the other end of that row, under all the hands. What is
        // staged is beside the hand of that player.
        final hand = panelOf(tester, i);
        final count = tester.getRect(find.textContaining(RegExp(r'^\d+/10$')));
        expect(count.center.dy, closeTo(first.center.dy, 1));
        expect(count.left, greaterThan(hand.left));
        expect(count.right, lessThan(hand.right));
        final staged = [
          for (final colour in colours) at('Staged: $colour token'),
        ].reduce((a, b) => a.expandToInclude(b));
        expect(staged.left, greaterThan(hand.right));
        expect(staged.top, closeTo(hand.top, 3));
        expect(staged.bottom, lessThan(first.top));
        await tapLabel(tester, 'Take');
      }
      handle.dispose();
    },
  );

  testWidgets('with four hands down the left side the number of tokens is by '
      'that of the player to move, next to what they have staged', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final names = ['Ann', 'Bob', 'Cat', 'Dan'];
    await pumpApp(tester, savedGame: game(names, (state) => state));
    await tester.pumpAndSettle();
    final screen = tester.getRect(find.byType(Scaffold));
    // The hands go from the top to the bottom, beside the buttons as well.
    expect(
      screen.bottom - panelOf(tester, 3).bottom,
      closeTo(panelOf(tester, 0).top, 4),
    );
    for (final (i, name) in names.indexed) {
      expect(labelled(RegExp('^$name, to play')), findsOneWidget);
      const colours = ['white', 'blue', 'green'];
      for (final colour in colours) {
        await tapLabel(tester, RegExp('^Supply: \\d+ $colour'));
      }
      final hand = panelOf(tester, i);
      expect(hand.right, lessThan(tester.getRect(labelled('Take')).left));
      final count = tester.getRect(find.textContaining(RegExp(r'^\d+/10$')));
      expect(count.left, greaterThan(hand.right));
      expect(count.top, greaterThanOrEqualTo(hand.top));
      expect(count.bottom, lessThanOrEqualTo(hand.bottom));
      final staged = [
        for (final colour in colours)
          tester.getRect(labelled('Staged: $colour token')),
      ].reduce((a, b) => a.expandToInclude(b));
      expect(staged.left, greaterThan(hand.right));
      // It is under the number, or for the last of them over it.
      if (i < 3) {
        expect(staged.top, greaterThan(count.bottom));
      } else {
        expect(staged.bottom, lessThan(count.top));
      }
      await tapLabel(tester, 'Take');
    }
    handle.dispose();
  });

  testWidgets('a finger that comes down right beside one of those buttons is '
      'meant for it', (tester) async {
    final handle = tester.ensureSemantics();
    late GameCard card;
    final start = game(['Ann', 'Bob'], (state) {
      card = rules.data.card(state.market[0][0]!);
      return withTokens(state, Tokens(card.cost));
    });
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    final screen = tester.getRect(find.byType(Scaffold));
    // They are not as high as a finger is wide.
    Future<void> tapBeside(
      String label,
      Offset Function(Rect button) at,
    ) async {
      final button = tester.getRect(labelled(label));
      expect(button.height, lessThan(40));
      expect(button.contains(at(button)), isFalse);
      await tester.tapAt(at(button));
      await tester.pumpAndSettle();
    }

    Offset over(Rect button) => Offset(button.left + 20, button.top - 3);
    Offset under(Rect button) => Offset(button.left + 20, screen.bottom - 1);

    await tapLabel(tester, 'Market: ${describeCard(card)}');
    await tapBeside('Reserve instead', under);
    await tapBeside('Buy instead', over);
    // That of the cross goes on into the corner of the screen.
    await tapBeside(
      'Cancel move',
      (_) => screen.bottomRight - const Offset(1, 1),
    );
    expect(labelled(RegExp('^Staged: ')), findsNothing);
    await tapLabel(tester, 'Market: ${describeCard(card)}');
    await tapBeside('Cancel move', over);
    expect(labelled(RegExp('^Staged: ')), findsNothing);

    // One that cannot be pressed cannot be from there either.
    await tapLabel(tester, RegExp(r'^Supply: \d+ white'));
    await tapBeside('Take', under);
    expect(labelled(RegExp(r'^Ann, to play')), findsOneWidget);
    expect(labelled('Staged: white token'), findsOneWidget);
    await tapLabel(tester, 'Cancel move');

    await tapLabel(tester, 'Market: ${describeCard(card)}');
    await tapBeside('Buy', under);
    expect(labelled(RegExp(r'^Bob, to play')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('on an upright phone, where the buttons in the corner are low, a '
      'tap a little under one of those is meant for it', (tester) async {
    final handle = tester.ensureSemantics();
    // With as little height as that, all of the patrons are under them.
    await pumpApp(
      tester,
      size: const Size(360, 640),
      savedGame: game(['Ann', 'Bob', 'Cat', 'Dan']),
    );
    await tester.pumpAndSettle();
    Future<void> tapUnder(IconData icon) async {
      final button = tester.getRect(
        find
            .ancestor(of: find.byIcon(icon), matching: find.byType(Drawn))
            .first,
      );
      expect(button.height, lessThan(30));
      await tester.tapAt(button.bottomCenter + const Offset(0, 10));
      await tester.pumpAndSettle();
    }

    await tapUnder(Icons.settings);
    expect(labelled('Undo last move'), findsOneWidget);
    await tapLabel(tester, 'Back to game');
    expect(labelled('Undo last move'), findsNothing);
    await tapUnder(Icons.emoji_events);
    expect(find.text('No points'), findsNWidgets(4));
    handle.dispose();
  });

  testWidgets('with three cards reserved, a card too dear cannot be staged '
      'for anything', (tester) async {
    final handle = tester.ensureSemantics();
    final start = game(['Ann', 'Bob'], (state) {
      final deck = [...state.decks[2]];
      return state
          .copyWith(decks: [state.decks[0], state.decks[1], deck.sublist(3)])
          .withCurrentPlayer(
            state.currentPlayer.copyWith(reserved: deck.take(3).toList()),
          );
    });
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    await tapLabel(tester, RegExp(r'^Market: tier 3 '));
    // The button to reserve it cannot be pressed: there is only the cross.
    // No wild token is staged, since none will come of it.
    expect(labelled('Buy'), findsNothing);
    expect(canTap(tester, 'Reserve'), isFalse);
    expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
    await tapLabel(tester, 'Cancel move');

    await tapLabel(tester, RegExp(r'^Tier 1 deck'));
    expect(labelled('Buy'), findsNothing);
    expect(canTap(tester, 'Reserve'), isFalse);

    // Staging tokens instead replaces the card.
    await tapLabel(tester, RegExp(r'^Supply: 4 white'));
    expect(labelled('Reserve'), findsNothing);
    expect(labelled('Staged: white token'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the top card of a deck is staged and reserved unseen', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final start = game(['Ann', 'Bob']);
    final top = rules.data.card(start.decks[0].last);
    final count = start.decks[0].length;
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    final cardsShown = find.byType(CardFace).evaluate().length;
    // How many cards are to be seen in the draw pile of tier 1.
    int inPile() => tester
        .widgetList<DrawPile>(find.byType(DrawPile))
        .singleWhere((pile) => pile.tier == 1)
        .cards;
    expect(inPile(), count);
    await tapLabel(tester, 'Tier 1 deck, $count cards left');
    expect(labelled('Staged: unseen tier 1 card'), findsOneWidget);
    // It stays unseen in the staging area too.
    expect(find.byType(CardFace), findsNWidgets(cardsShown));
    // There is one card less in the pile for it.
    expect(inPile(), count - 1);
    // A card nobody has seen cannot be bought. A wild token comes with it.
    expect(labelled('Buy'), findsNothing);
    expect(labelled('Staged: wild token'), findsOneWidget);
    await tapLabel(tester, 'Reserve');

    expect(labelled('Ann: reserved card 1, face down'), findsOneWidget);
    expect(labelled('Tier 1 deck, ${count - 1} cards left'), findsOneWidget);
    expect(labelled(RegExp(describeCard(top))), findsNothing);
    handle.dispose();
  });

  testWidgets(
    'the number by a stack stays there and says 0 when nothing is left of '
    'it. On a pile of chips there is none then',
    (tester) async {
      final handle = tester.ensureSemantics();
      final start = game([
        'Ann',
        'Bob',
      ], (state) => withTokens(state, Tokens(Counts([3, 0, 0, 0, 0]))));
      final white = find.byWidgetPredicate(
        (widget) =>
            widget is CountBadge &&
            widget.tier == null &&
            widget.resource == Resource.white,
      );
      int? number() => tester
          .widgetList<CountBadge>(white)
          .map((label) => label.count)
          .firstOrNull;
      for (final (look, stacks) in [
        ('plunder', true),
        ('bazaar', true),
        ('starlight', false),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await pumpApp(tester, savedGame: start, look: look);
        await tester.pumpAndSettle();
        expect(number(), 1, reason: look);
        final at = tester.getRect(white);

        await tapLabel(tester, 'Supply: 1 white');
        expect(labelled('Staged: white token'), findsOneWidget, reason: look);
        expect(number(), stacks ? 0 : null, reason: look);
        if (stacks) expect(tester.getRect(white), at, reason: look);
        // A tap there takes nothing else.
        final staged = spoken(tester);
        await tester.tapAt(at.center);
        await tester.pumpAndSettle();
        expect(spoken(tester), staged, reason: look);

        await tapLabel(tester, 'Cancel move');
        expect(number(), 1, reason: look);
        expect(tester.getRect(white), at, reason: look);
      }
      handle.dispose();
    },
  );

  group('the number by a draw pile', () {
    Finder labelOf(int tier) => find.byWidgetPredicate(
      (widget) => widget is CountBadge && widget.tier == tier,
    );

    /// The numbers that there are, by tier.
    Map<int, int> numbers(WidgetTester tester) => {
      for (var tier = 1; tier <= tierCount; tier++)
        for (final label in tester.widgetList<CountBadge>(labelOf(tier)))
          tier: label.count,
    };

    testWidgets('is that of the cards in it at any moment. There is none when '
        'that is empty', (tester) async {
      final handle = tester.ensureSemantics();
      final start = game(['Ann', 'Bob'], (state) {
        final [first, second, third] = state.decks;
        return state.copyWith(decks: [first, second, third.sublist(0, 1)]);
      });
      final [first, second, _] = [for (final deck in start.decks) deck.length];
      await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      expect(numbers(tester), {1: first, 2: second, 3: 1});
      final places = [
        for (var tier = 1; tier <= tierCount; tier++)
          tester.getRect(labelOf(tier)),
      ];

      // The last card is staged, and put back.
      await tapLabel(tester, 'Tier 3 deck, 1 cards left');
      expect(labelled('Staged: unseen tier 3 card'), findsOneWidget);
      expect(numbers(tester), {1: first, 2: second});
      await tapLabel(tester, 'Cancel move');
      expect(numbers(tester), {1: first, 2: second, 3: 1});

      // One is reserved, unseen.
      await tapLabel(tester, RegExp('^Tier 1 deck'));
      expect(numbers(tester), {1: first - 1, 2: second, 3: 1});
      await tapLabel(tester, 'Reserve');
      expect(numbers(tester), {1: first - 1, 2: second, 3: 1});

      // One from the market is replaced out of its deck.
      await tapLabel(tester, RegExp('^Market: tier 3 '));
      expect(numbers(tester), {1: first - 1, 2: second, 3: 1});
      await tapLabel(tester, 'Reserve');
      expect(numbers(tester), {1: first - 1, 2: second});

      // They are where they were, and are not read out. The decks are.
      for (final tier in [1, 2]) {
        expect(tester.getRect(labelOf(tier)), places[tier - 1]);
      }
      expect(
        spoken(tester).where((label) => RegExp(r'^\d+$').hasMatch(label)),
        isEmpty,
      );
      expect(labelled('Tier 1 deck, ${first - 1} cards left'), findsOneWidget);
      expect(labelled('Tier 3 deck, 0 cards left'), findsOneWidget);
      handle.dispose();
    });

    for (final look in ['plunder', 'starlight']) {
      testWidgets(
        'can be tapped like the pile, on every kind of phone and with '
        'something else staged, in $look',
        (tester) async {
          final handle = tester.ensureSemantics();
          for (final size in const [
            Size(640, 360),
            Size(752, 360),
            Size(780, 360),
            Size(412, 915),
          ]) {
            for (final names in [
              ['Ann', 'Bob'],
              ['Ann', 'Bob', 'Cat'],
              ['Ann', 'Bob', 'Cat', 'Dan'],
            ]) {
              await tester.pumpWidget(const SizedBox());
              final start = game(names);
              await pumpApp(tester, size: size, savedGame: start, look: look);
              await tester.pumpAndSettle();
              await tapLabel(tester, RegExp('^Market: tier 2 '));
              // In the middle, and just within its edge on each side. It is never the
              // same pile twice in a row: a tap that does nothing would not be noticed.
              for (final side in const [
                Alignment.center,
                Alignment.centerLeft,
                Alignment.centerRight,
                Alignment.topCenter,
                Alignment.bottomCenter,
              ]) {
                for (final tier in [1, 2, 3]) {
                  final reason = '$side of $tier on $size with ${names.length}';
                  final at = tester.getRect(labelOf(tier));
                  final inside = at.deflate(at.width * 0.06);
                  await tester.tapAt(side.withinRect(inside));
                  await tester.pumpAndSettle();
                  expect(
                    spoken(tester).where((label) => label.contains('unseen')),
                    ['Staged: unseen tier $tier card'],
                    reason: reason,
                  );
                  expect(
                    numbers(tester)[tier],
                    start.decks[tier - 1].length - 1,
                    reason: reason,
                  );
                }
              }
            }
          }
          expect(tester.takeException(), isNull);
          handle.dispose();
        },
      );
    }

    testWidgets(
      'is not dimmed while that is looked through, and goes with what '
      'is left in it',
      (tester) async {
        final handle = tester.ensureSemantics();
        final over = game(['Ann', 'Bob'])
            .copyWith(finalRound: true, phase: Phase.gameOver);
        await pumpApp(tester, savedGame: over);
        await tester.pumpAndSettle();
        await tapLabel(tester, 'Back to game');

        /// Of which piles the number is drawn after what dims the table.
        List<int> undimmed() {
          final drawn = tester.allWidgets.toList();
          final dim = drawn.indexWhere((widget) => widget is OverTable);
          return [
            for (final widget in drawn.skip(dim))
              if (widget case CountBadge(:final tier?)) tier,
          ];
        }

        final all = {
          for (final (i, deck) in over.decks.indexed) i + 1: deck.length,
        };
        expect(numbers(tester), all);
        expect(undimmed(), isEmpty);
        final at = tester.getRect(labelOf(2));
        await tapLabel(tester, RegExp('^Tier 2 deck'));
        expect(undimmed(), [2]);
        expect(tester.getRect(labelOf(2)), at);
        final row = tester.widget<DeckDrag>(find.byType(DeckDrag)).least;
        expect(numbers(tester), {...all, 2: all[2]! - row});
        // A tap on it puts them back, as one on the pile does.
        await tester.tapAt(at.center);
        await tester.pumpAndSettle();
        expect(undimmed(), isEmpty);
        expect(numbers(tester), all);
        handle.dispose();
      },
    );
  });

  /// A game in which Ann, whose turn it is, has reserved the top three
  /// cards of tier 2 and Bob the next one. She holds exactly what the first
  /// of hers costs, and can afford no other. The supply is full all the same.
  (GameState, List<GameCard>, GameCard) withReserved() {
    late List<GameCard> anns;
    late GameCard bobs;
    final start = game(['Ann', 'Bob'], (state) {
      final deck = [...state.decks[1]];
      anns = [for (final id in deck.take(3)) rules.data.card(id)];
      bobs = rules.data.card(deck[3]);
      final dealt = state.copyWith(
        decks: [state.decks[0], deck.sublist(4), state.decks[2]],
      );
      final price = Tokens(anns[0].cost);
      return dealt.copyWith(
        players: [
          dealt.players[0].copyWith(
            tokens: price,
            reserved: [for (final card in anns) card.id],
          ),
          dealt.players[1].copyWith(tokens: price, reserved: [bobs.id]),
        ],
      );
    });
    for (final card in anns.skip(1)) {
      expect(rules.payment(start.players[0], card), isNull);
    }
    return (start, anns, bobs);
  }

  testWidgets('reserved cards lie face down, and their holder gets them out '
      'to look at by tapping them', (tester) async {
    final handle = tester.ensureSemantics();
    final (start, anns, bobs) = withReserved();
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    // Everything reserved is face down, whoever holds it.
    final cardsShown = find.byType(CardFace).evaluate().length;
    expect(
      labelled(RegExp(r'^Ann: reserved card \d, face down')),
      findsNWidgets(3),
    );
    expect(labelled('Bob: reserved card 1, face down'), findsOneWidget);
    for (final card in [...anns, bobs]) {
      expect(labelled(RegExp(describeCard(card))), findsNothing);
    }

    // Ann taps one of hers: all of them are held up over the table, side by
    // side, face up and as large as the cards on it.
    await tapReserved(tester, 'Ann: reserved card 2, face down');
    expect(find.byType(CardFace), findsNWidgets(cardsShown + 3));
    final out = [
      for (final card in anns)
        tester.getRect(labelled('Reserved: ${describeCard(card)}')),
    ];
    final panel = panelOf(tester, 0);
    for (var i = 0; i < 3; i++) {
      expect(out[i].left, greaterThan(i == 0 ? panel.right : out[i - 1].right));
      expect(out[i].top, out[0].top);
      expect(
        out[i].width,
        greaterThan(
          tester.getRect(labelled('Bob: reserved card 1, face down')).width,
        ),
      );
    }
    expect(
      labelled(RegExp(r'^Ann: reserved card \d, out to look at$')),
      findsNWidgets(3),
    );
    expect(labelled('Bob: reserved card 1, face down'), findsOneWidget);
    expect(labelled(RegExp(r'^Staged: ')), findsNothing);
    // The table is dimmed, and nothing on it is read out. The hands are not.
    final read = spoken(tester);
    expect(read, contains('Reserved: ${describeCard(anns[0])}'));
    expect(read.where((label) => label.startsWith('Market: ')), isEmpty);
    expect(read.where((label) => label.startsWith('Menu')), isEmpty);
    expect(
      read.where((label) => label.startsWith('Bob: 0 points')),
      isNotEmpty,
    );

    // Tapping the table anywhere else puts them back, and does nothing more,
    // even on a card of the market.
    await tapTable(tester);
    expect(find.byType(CardFace), findsNWidgets(cardsShown));
    expect(
      labelled(RegExp(r'^Ann: reserved card \d, face down')),
      findsNWidgets(3),
    );
    expect(labelled(RegExp(r'^Reserved: ')), findsNothing);
    expect(labelled(RegExp(r'^Staged: ')), findsNothing);
    expect(
      spoken(tester).where((label) => label.startsWith('Market: ')),
      isNotEmpty,
    );

    // So does tapping the places they came from.
    await tapReserved(tester, 'Ann: reserved card 3, face down');
    expect(find.byType(CardFace), findsNWidgets(cardsShown + 3));
    await tapReserved(tester, 'Ann: reserved card 3, out to look at');
    expect(find.byType(CardFace), findsNWidgets(cardsShown));

    // Nobody can get another player's cards out, however long they press.
    for (final label in [
      RegExp(r'^Bob: 0 points'),
      'Bob: reserved card 1, face down',
    ]) {
      final press = await hold(tester, label);
      expect(find.byType(CardFace), findsNWidgets(cardsShown));
      await press.up();
      await tester.pumpAndSettle();
      expect(find.byType(CardFace), findsNWidgets(cardsShown));
    }
    handle.dispose();
  });

  testWidgets('a reserved card sticks up out of the fan while its holder is '
      'to move and can afford it', (tester) async {
    final handle = tester.ensureSemantics();
    final (start, anns, _) = withReserved();
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    final backs = find.byType(HeldCardBack);
    expect(backs, findsNWidgets(4));
    // How far above its place in the fan a card is, as a share of its height.
    double raised(int player, int slot) {
      final panel = find.byType(PlayerPanel).at(player);
      final count = start.players[player].reserved.length;
      final spot = tester
          .widget<PlayerPanel>(panel)
          .layout
          .reserved(slot, count)
          .spot;
      final place = tester.getTopLeft(panel) + spot.center;
      final card = backs.at(player == 0 ? slot : 3 + slot);
      return (place.dy - tester.getCenter(card).dy) /
          tester.getSize(card).height;
    }

    expect(
      labelled('Ann: reserved card 1, face down, can be bought'),
      findsOneWidget,
    );
    expect(raised(0, 0), closeTo(PanelLayout.reservedRise, 0.02));
    expect(labelled('Ann: reserved card 2, face down'), findsOneWidget);
    expect(raised(0, 1), closeTo(0, 0.001));
    expect(labelled('Ann: reserved card 3, face down'), findsOneWidget);
    expect(raised(0, 2), closeTo(0, 0.001));
    // Bob holds as much, but it is not his turn.
    expect(labelled('Bob: reserved card 1, face down'), findsOneWidget);
    expect(raised(1, 0), closeTo(0, 0.001));

    // Once she has moved, none of hers is.
    await tapLabel(tester, 'Supply: 4 white');
    await tapLabel(tester, 'Supply: 4 white, 1 picked');
    await tapLabel(tester, 'Take');
    expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
    expect(labelled('Ann: reserved card 1, face down'), findsOneWidget);
    expect(raised(0, 0), closeTo(0, 0.001));
    expect(rules.payment(start.players[0], anns[0]), isNotNull);
    handle.dispose();
  });

  testWidgets('reserved cards that are out are put back by a tap anywhere on '
      'any hand', (tester) async {
    final handle = tester.ensureSemantics();
    final (start, _, _) = withReserved();
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    await tapLabel(tester, 'Supply: 4 white');
    final out = labelled(RegExp(r'^Reserved: '));
    final first = tester.getCenter(
      labelled(RegExp(r'^Ann: reserved card 1, face down')),
    );
    final second = tester.getCenter(
      labelled(RegExp(r'^Ann: reserved card 2, face down')),
    );
    final places = {
      'where the first tap was': first,
      'another card': second,
      'between the two': Offset.lerp(first, second, 0.5)!,
      'her name': tester.getCenter(labelled(RegExp(r'^Ann, to play:'))),
      'her tokens': tester.getCenter(
        labelled(RegExp(r'^Ann: \d+ white bonuses')),
      ),
      "Bob's reserved card": tester.getCenter(
        labelled('Bob: reserved card 1, face down'),
      ),
      for (var i = 0; i < 2; i++) ...{
        'the avatar of player $i': tester.getCenter(
          find.byType(AvatarDisc).at(i),
        ),
        'the edge of the hand of player $i':
            panelOf(tester, i).bottomRight - const Offset(3, 3),
      },
    };
    for (final MapEntry(key: name, value: place) in places.entries) {
      await tester.tapAt(first);
      await tester.pumpAndSettle();
      expect(out, findsNWidgets(3), reason: name);
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(out, findsNothing, reason: name);
      expect(
        labelled(RegExp(r'^Ann: reserved card \d, face down')),
        findsNWidgets(3),
        reason: name,
      );
      // What is staged stays there all the while.
      expect(labelled('Staged: white token'), findsOneWidget, reason: name);
    }

    // With nothing out, a tap on the hand of someone else does nothing.
    for (final name in [
      "Bob's reserved card",
      'the avatar of player 1',
      'the edge of the hand of player 1',
    ]) {
      await tester.tapAt(places[name]!);
      await tester.pumpAndSettle();
      expect(out, findsNothing, reason: name);
      expect(labelled('Staged: white token'), findsOneWidget, reason: name);
    }
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  // The number of players decides how a hand is put together.
  for (final names in [
    ['Ann', 'Bob'],
    ['Ann', 'Bob', 'Cat'],
    ['Ann', 'Bob', 'Cat', 'Dan'],
  ]) {
    testWidgets('one reserved card is got out by a tap anywhere on the hand, '
        'with ${names.length} players', (tester) async {
      final handle = tester.ensureSemantics();
      final start = game(names, (state) {
        final deck = [...state.decks[0]];
        return state.copyWith(
          players: [
            for (final (i, player) in state.players.indexed)
              i < 2 ? player.copyWith(reserved: [deck.removeLast()]) : player,
          ],
          decks: [deck, state.decks[1], state.decks[2]],
        );
      });
      await pumpApp(tester, size: const Size(780, 360), savedGame: start);
      await tester.pumpAndSettle();
      final out = labelled(RegExp(r'^Reserved: '));
      final hand = tester
          .widget<PlayerPanel>(find.byType(PlayerPanel).first)
          .layout;
      final anns = panelOf(tester, 0).topLeft;
      final bobs = panelOf(tester, 1).topLeft;
      final area = (Offset.zero & hand.size).deflate(3);
      final card = hand.reserved(0, 1).spot.center;
      final places = {
        'the card': card,
        'where another would be': hand.reserved(2, 3).spot.center,
        'the avatar': hand.avatar.topCenter + const Offset(0, 4),
        'the name': hand.name.center,
        'the points': hand.points.center,
        'a bonus': hand.bonuses[2].center,
        'a token': hand.tokens[3].center,
        'the wild tokens': hand.tokens[wildKind].center,
        'the top left': area.topLeft,
        'the top right': area.topRight,
        'the bottom left': area.bottomLeft,
        'the bottom right': area.bottomRight,
      };
      for (final MapEntry(key: name, value: place) in places.entries) {
        await tester.tapAt(anns + place);
        await tester.pumpAndSettle();
        expect(out, findsOneWidget, reason: name);
        await tester.tapAt(anns + place);
        await tester.pumpAndSettle();
        expect(out, findsNothing, reason: '$name, again');
        // Bob is not to move, and his stay where they are.
        await tester.tapAt(bobs + place);
        await tester.pumpAndSettle();
        expect(out, findsNothing, reason: "$name in Bob's hand");
      }

      // With her only card staged there is none to get out.
      await tester.tapAt(anns + card);
      await tester.pumpAndSettle();
      await tapLabel(tester, RegExp(r'^Reserved: '));
      for (final MapEntry(key: name, value: place) in places.entries) {
        await tester.tapAt(anns + place);
        await tester.pumpAndSettle();
        expect(out, findsNothing, reason: '$name, with the card staged');
        expect(labelled(RegExp(r'^Staged: ')), findsOneWidget, reason: name);
      }
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  }

  testWidgets('with nothing reserved, a tap on the hand does nothing', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, savedGame: game(['Ann', 'Bob']));
    await tester.pumpAndSettle();
    final before = spoken(tester);
    expect(before.where((label) => label.contains('reserved')), isEmpty);
    final hand = tester
        .widget<PlayerPanel>(find.byType(PlayerPanel).first)
        .layout;
    for (final place in [
      hand.avatar.center,
      hand.reserved(0, 1).spot.center,
      hand.bonuses[2].center,
    ]) {
      await tester.tapAt(panelOf(tester, 0).topLeft + place);
      await tester.pumpAndSettle();
      expect(spoken(tester), before);
    }
    handle.dispose();
  });

  testWidgets('the reserved cards close up when one of them is staged, and '
      'make room for it again when it comes back', (tester) async {
    final handle = tester.ensureSemantics();
    final (start, anns, _) = withReserved();
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    final hand = tester
        .widget<PlayerPanel>(find.byType(PlayerPanel).first)
        .layout;
    final corner = panelOf(tester, 0).topLeft;
    final backs = find.descendant(
      of: find.byType(PlayerPanel).first,
      matching: find.byType(HeldCardBack),
    );
    void expectFan(int count) {
      expect(backs, findsNWidgets(count));
      for (var i = 0; i < count; i++) {
        expect(
          tester.getCenter(backs.at(i)).dx,
          closeTo(
            corner.dx + hand.reserved(i, count).spot.center.dx,
            hand.unit * 0.1,
          ),
        );
      }
    }

    expectFan(3);
    await tapReserved(tester, 'Ann: reserved card 2, face down');
    expect(backs, findsNothing);
    await tapLabel(tester, 'Reserved: ${describeCard(anns[1])}');
    expectFan(2);
    // All three are still hers, and are still read out in their order.
    expect(labelled('Ann: reserved card 2, staged'), findsOneWidget);
    expect(labelled('Ann: reserved card 3, face down'), findsOneWidget);
    await tapLabel(tester, RegExp('^Staged: '));
    expectFan(3);
    handle.dispose();
  });

  testWidgets('a screen reader gets the reserved cards out by any of them', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final (start, _, _) = withReserved();
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    for (var card = 1; card <= 3; card++) {
      for (final out in [3, 0]) {
        tester.semantics.tap(
          find.semantics.byLabel(RegExp('^Ann: reserved card $card, ')),
        );
        await tester.pumpAndSettle();
        expect(labelled(RegExp(r'^Reserved: ')), findsNWidgets(out));
      }
    }
    handle.dispose();
  });

  testWidgets('a reserved card the player can afford is picked and bought', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final (start, anns, _) = withReserved();
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    final cardsShown = find.byType(CardFace).evaluate().length;
    final first = 'Reserved: ${describeCard(anns[0])}';

    // Picking it stages it, and the others go back into her hand.
    await tapReserved(tester, RegExp(r'^Ann: reserved card 1, face down'));
    await tapLabel(tester, first);
    expect(labelled('Staged: ${describeCard(anns[0])}'), findsOneWidget);
    expect(labelled('Ann: reserved card 1, staged'), findsOneWidget);
    expect(
      labelled(RegExp(r'^Ann: reserved card [23], face down$')),
      findsNWidgets(2),
    );
    expect(labelled(RegExp(r'^Reserved: ')), findsNothing);
    expect(find.byType(CardFace), findsNWidgets(cardsShown + 1));
    // It is hers already: there is nothing to reserve.
    expect(canTap(tester, 'Buy'), isTrue);
    expect(labelled(RegExp(r'^Reserve')), findsNothing);
    await tapLabel(tester, 'Cancel move');
    expect(
      labelled(RegExp(r'^Ann: reserved card \d, face down')),
      findsNWidgets(3),
    );

    await tapReserved(tester, RegExp(r'^Ann: reserved card 1, face down'));
    await tapLabel(tester, first);
    await tapLabel(tester, 'Buy');
    expect(
      labelled(RegExp(r'^Ann: \d+ points, 0 tokens, 1 cards')),
      findsOneWidget,
    );
    expect(
      labelled(RegExp(r'^Ann: reserved card \d, face down')),
      findsNWidgets(2),
    );
    handle.dispose();
  });

  testWidgets('a reserved card the player cannot afford is staged too, but '
      'cannot be bought', (tester) async {
    final handle = tester.ensureSemantics();
    final (start, anns, _) = withReserved();
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    await tapReserved(tester, 'Ann: reserved card 2, face down');
    await tapLabel(tester, 'Reserved: ${describeCard(anns[1])}');
    expect(labelled('Staged: ${describeCard(anns[1])}'), findsOneWidget);
    expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
    expect(canTap(tester, 'Buy'), isFalse);
    expect(labelled(RegExp(r'^Reserve')), findsNothing);
    expect(canTap(tester, 'Cancel move'), isTrue);

    // The others can still be looked at, and picked in its place.
    await tapReserved(tester, 'Ann: reserved card 2, staged');
    expect(labelled(RegExp(r'^Reserved: ')), findsNWidgets(2));
    expect(labelled('Staged: ${describeCard(anns[1])}'), findsOneWidget);
    await tapLabel(tester, 'Reserved: ${describeCard(anns[0])}');
    expect(labelled('Staged: ${describeCard(anns[0])}'), findsOneWidget);
    expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
    expect(canTap(tester, 'Buy'), isTrue);
    handle.dispose();
  });

  testWidgets('looking at reserved cards leaves what is staged as it is', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final (start, anns, _) = withReserved();
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    await tapLabel(tester, 'Supply: 4 white');
    await tapLabel(tester, 'Supply: 4 red');

    await tapReserved(tester, 'Ann: reserved card 2, face down');
    // The buttons are dimmed with the table, and cannot be pressed.
    expect(spoken(tester), isNot(contains('Cancel move')));
    await tapTable(tester);
    expect(labelled('Staged: white token'), findsOneWidget);
    expect(labelled('Staged: red token'), findsOneWidget);
    expect(spoken(tester), contains('Cancel move'));

    // Picking a card puts the tokens back, as staging any other card does.
    await tapReserved(tester, 'Ann: reserved card 2, face down');
    await tapLabel(tester, 'Reserved: ${describeCard(anns[1])}');
    expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
    handle.dispose();
  });

  testWidgets("another player's reserved cards cannot be got out", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final start = game(['Ann', 'Bob'], (state) {
      final deck = [...state.decks[0]];
      final id = deck.removeLast();
      return state.copyWith(
        decks: [deck, state.decks[1], state.decks[2]],
        players: [
          state.players[0],
          state.players[1].copyWith(reserved: [id]),
        ],
      );
    });
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    expect(canTap(tester, 'Bob: reserved card 1, face down'), isFalse);
    await tapReserved(tester, 'Bob: reserved card 1, face down');
    expect(labelled(RegExp(r'^(Staged|Reserved): ')), findsNothing);
    handle.dispose();
  });

  testWidgets('the tokens chosen to give back stay chosen when full screen '
      'is left', (tester) async {
    final handle = tester.ensureSemantics();
    final screen = FakeHandheld();
    await pumpApp(
      tester,
      immersive: screen,
      savedGame: game([
        'Ann',
        'Bob',
        'Cat',
      ], (state) => withTokens(state, Tokens(Counts([2, 2, 2, 2, 1])))),
    );
    await tester.pumpAndSettle();
    await tapOver(tester, 'Continue');
    await tapLabel(tester, 'Full screen');
    for (final name in ['white', 'blue', black]) {
      await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
    }
    await tapLabel(tester, 'Take');
    await tapLabel(tester, 'Keeping: 3 white');
    expect(labelled('Giving back: 1 white'), findsOneWidget);
    screen.leave();
    await tester.pumpAndSettle();
    expect(labelled('Giving back: 1 white'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('going over ten tokens means choosing which to give back', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final start = game([
      'Ann',
      'Bob',
      'Cat',
    ], (state) => withTokens(state, Tokens(Counts([2, 2, 2, 2, 1]))));
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    for (final name in ['white', 'blue', black]) {
      await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
    }
    await tapLabel(tester, 'Take');

    // Twelve tokens: two must go. The move is not made yet: it is still
    // Ann's turn, and what she wants to take is still staged.
    expect(find.textContaining('tap 2 to give back'), findsOneWidget);
    expect(labelled(RegExp(r'^Ann, to play: 0 points, 9 tokens')), findsOne);
    expect(labelled(RegExp(r'^Staged: ')), findsNWidgets(3));
    expect(labelled(RegExp(r'^Giving back: ')), findsNothing);
    expect(canTap(tester, 'Give back'), isFalse);
    // Only the choice and the hands are read out.
    final read = spoken(tester);
    expect(read, contains('Keeping: 3 white'));
    expect(read, isNot(contains('Cancel move')));
    expect(read.where((label) => label.startsWith('Market: ')), isEmpty);
    expect(read.where((label) => label.startsWith('Bob: ')), isNotEmpty);
    await tapLabel(tester, 'Keeping: 3 white');
    expect(labelled('Giving back: 1 white'), findsOneWidget);
    // Changing her mind.
    await tapLabel(tester, 'Giving back: 1 white');
    expect(labelled('Keeping: 3 white'), findsOneWidget);
    expect(labelled(RegExp(r'^Giving back: ')), findsNothing);
    await tapLabel(tester, 'Keeping: 2 green');
    await tapLabel(tester, 'Keeping: 2 $black');
    // A third is not accepted.
    expect(canTap(tester, 'Keeping: 3 blue'), isFalse);
    await tapLabel(tester, 'Keeping: 3 blue');
    expect(labelled('Keeping: 3 blue'), findsOneWidget);
    expect(canTap(tester, 'Give back'), isTrue);
    await tapLabel(tester, 'Give back');

    expect(labelled(RegExp(r'^Ann: 0 points, 10 tokens')), findsOneWidget);
    expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
    expect(find.textContaining('to give back'), findsNothing);
    handle.dispose();
  });

  testWidgets('a move that means giving tokens back can be given up, and is '
      'then still staged', (tester) async {
    final handle = tester.ensureSemantics();
    // It is Ann's turn, after one of Cat's that can be taken back.
    final cats = game([
      'Ann',
      'Bob',
      'Cat',
    ], (state) => withTokens(state, Tokens(Counts([2, 2, 2, 2, 2]))));
    final before = cats.copyWith(current: 2);
    final start = rules.apply(before, TakeTokens(Counts([1, 1, 1, 0, 0])));
    expect(start.current, 0);
    final storage = await pumpApp(tester, savedGame: start, before: before);
    await tester.pumpAndSettle();
    final kept = storage.entries['luminor.game'];

    final card = rules.data.card(start.market[2][0]!);
    await tapLabel(tester, 'Market: ${describeCard(card)}');
    await tapLabel(tester, 'Reserve');
    expect(find.textContaining('tap 1 to give back'), findsOneWidget);
    await tapLabel(tester, 'Keeping: 1 wild');
    await tapLabel(tester, 'Cancel');

    // Everything is as it was before she pressed the button.
    expect(find.textContaining('to give back'), findsNothing);
    expect(labelled('Staged: ${describeCard(card)}'), findsOneWidget);
    expect(labelled('Staged: wild token'), findsOneWidget);
    expect(labelled(RegExp(r'^Ann, to play: 0 points, 10 tokens')), findsOne);
    expect(canTap(tester, 'Reserve'), isTrue);
    // No move was made: nothing new is kept, and the one that can be taken
    // back is still Cat's.
    expect(storage.entries['luminor.game'], kept);
    await tapLabel(tester, 'Cancel move');
    await tapLabel(tester, RegExp('^Menu'));
    await tapOver(tester, 'Undo last move');
    expect(labelled(RegExp(r'^Cat, to play: 0 points, 0 tokens')), findsOne);
    handle.dispose();
  });

  testWidgets('a game left in the middle of giving tokens back, by an '
      'earlier version, goes on from there', (tester) async {
    final handle = tester.ensureSemantics();
    final begun = rules.apply(
      game([
        'Ann',
        'Bob',
        'Cat',
      ], (state) => withTokens(state, Tokens(Counts([2, 2, 2, 2, 1])))),
      TakeTokens(Counts([1, 1, 0, 0, 1])),
    );
    expect(begun.phase, Phase.returnTokens);
    await pumpApp(tester, savedGame: begun);
    await tester.pumpAndSettle();
    // The move has been made already, so it cannot be given up here.
    expect(labelled('Cancel'), findsNothing);
    await tapLabel(tester, 'Keeping: 3 white');
    await tapLabel(tester, 'Keeping: 2 white');
    await tapLabel(tester, 'Give back');
    expect(labelled(RegExp(r'^Ann: 0 points, 10 tokens')), findsOneWidget);
    expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
    handle.dispose();
  });

  /// Checks that each patron tile on the screen is drawn as a square, and
  /// that what is on it is inside it.
  void expectSquareTiles(WidgetTester tester, Matcher count) {
    final tiles = find.byType(PatronTile);
    expect(tiles, count);
    for (final tile in tiles.evaluate()) {
      final face = find
          .descendant(
            of: find.byWidget(tile.widget),
            matching: find.byType(Drawn),
          )
          .first;
      final size = tester.getSize(face);
      expect(size.width, closeTo(size.height, 0.01));
      expect(size.width, closeTo(tile.size!.shortestSide, 0.01));
      expect(tile.size!.width, closeTo(tile.size!.height, 0.02));
    }
  }

  for (final size in const [
    Size(640, 360),
    Size(780, 360),
    Size(1280, 800),
    Size(412, 915),
    Size(480, 800),
  ]) {
    testWidgets('the patrons are square on the table, among the scores and to '
        'choose from: ${size.width.round()}x${size.height.round()}', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final count in [2, 3, 5]) {
        // Ann has enough of everything for each of them, and one already.
        final [won, ...open] = rules.data.patrons.reversed
            .take(count + 1)
            .toList();
        final start = game(['Ann', 'Bob', 'Cat', 'Dan'], (state) {
          final cards = [for (final r in Resource.values) ...cardsOf(r, 4)];
          return state
              .copyWith(patrons: [for (final patron in open) patron.id])
              .withCurrentPlayer(
                state.currentPlayer.copyWith(cards: cards, patrons: [won.id]),
              );
        });
        await tester.pumpWidget(const SizedBox());
        await pumpApp(tester, size: size, savedGame: start);
        await tester.pumpAndSettle();
        expectSquareTiles(tester, findsNWidgets(count));
        await tapLabel(tester, 'Scores');
        expectSquareTiles(tester, findsNWidgets(count + 1));
        await tapLabel(tester, 'Put the scores away');

        for (final name in ['white', 'blue', 'green']) {
          await tapLabel(tester, RegExp('^Supply: \\d $name'));
        }
        await tapLabel(tester, 'Take');
        final choices = labelled(RegExp(r'^Choose pirate: '));
        expect(choices, findsNWidgets(count));
        expectSquareTiles(tester, findsNWidgets(count * 2));
        for (final choice in choices.evaluate()) {
          // Large enough to hit, and to tell apart.
          expect(choice.size!.shortestSide, greaterThan(60));
        }
        expect(tester.takeException(), isNull);
      }
      handle.dispose();
    });
  }

  // What they are called, and what is done with them, goes by the look.
  for (final (look, asked, button, word, named) in [
    (defaultLook, 'Ann: recruit one pirate', 'Recruit', 'pirate', 'Pirate'),
    (ultraviolet, 'Ann: choose one patron', 'Take patron', 'patron', 'Patron'),
  ]) {
    testWidgets('choosing between two patrons, each of them a $word in '
        '${look.name}', (tester) async {
      final handle = tester.ensureSemantics();
      // Put out one patron of each of two shapes and give Ann the bonuses for
      // both.
      final first = rules.data.patrons[0];
      final second = rules.data.patrons[5];
      final start = game(['Ann', 'Bob'], (state) {
        final cards = [
          for (final r in Resource.values)
            ...cardsOf(r, max(first.requirement[r], second.requirement[r])),
        ];
        return state
            .copyWith(patrons: [first.id, second.id, rules.data.patrons[9].id])
            .withCurrentPlayer(state.currentPlayer.copyWith(cards: cards));
      });
      await pumpApp(tester, look: look.id, savedGame: start);
      await tester.pumpAndSettle();

      /// What they are called in the other look is neither seen nor read out.
      void expectNoOtherWord() {
        final other = RegExp(
          word == 'pirate' ? 'patron' : 'pirate',
          caseSensitive: false,
        );
        expect(find.textContaining(other), findsNothing);
        expect(spoken(tester).where((said) => said.contains(other)), isEmpty);
      }

      expect(
        labelled(RegExp('^$named: 3 points, requires ')),
        findsNWidgets(3),
      );
      expectNoOtherWord();
      await tapLabel(tester, RegExp(r'^Supply: 4 white'));
      await tapLabel(tester, RegExp(r'^Supply: 4 blue'));
      await tapLabel(tester, RegExp(r'^Supply: 4 green'));
      await tapLabel(tester, 'Take');

      expect(find.text(asked), findsOneWidget);
      expect(find.text(button), findsOneWidget);
      expect(labelled(RegExp('^Choose $word: ')), findsNWidgets(2));
      expect(canTap(tester, button), isFalse);
      expectNoOtherWord();
      await tapLabel(tester, 'Choose $word: ${describePatron(second, look)}');
      await tapLabel(tester, button);

      expect(
        labelled(RegExp('^Ann: \\d+ points, 3 tokens, \\d+ cards, 1 ${word}s')),
        findsOneWidget,
      );
      expect(labelled('$named: ${describePatron(second, look)}'), findsNothing);
      expect(
        labelled('$named: ${describePatron(first, look)}'),
        findsOneWidget,
      );
      await tapLabel(tester, 'Scores');
      expect(
        labelled('Ann scores: $word, ${describePatron(second, look)}'),
        findsOneWidget,
      );
      expectNoOtherWord();
      handle.dispose();
    });
  }

  /// Ann has the bonuses for every patron on the table, and so a choice of
  /// them after whatever she does next. She takes three tokens, and the cog is
  /// used while those are still on their way: with a tap, or [held] down.
  Future<void> takeAndUseCog(WidgetTester tester, {required bool held}) async {
    final start = game(['Ann', 'Bob'], (state) {
      final cards = [for (final r in Resource.values) ...cardsOf(r, 4)];
      return state.withCurrentPlayer(
        state.currentPlayer.copyWith(cards: cards),
      );
    });
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();
    for (final name in ['white', 'blue', 'green']) {
      await tapLabel(tester, RegExp('^Supply: 4 $name'));
    }
    await tester.tap(labelled('Take'));
    await tester.pump(const Duration(milliseconds: 100));
    await useCogMeanwhile(tester, held: held);
    expect(find.byType(ChoosePatronSheet), findsNothing);
  }

  for (final held in [false, true]) {
    final what = held ? 'the looks' : 'the menu';
    testWidgets('the choice of a patron takes the place of $what, brought up '
        'while the move was carried out, and that does not come back', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await takeAndUseCog(tester, held: held);
      await tester.pumpAndSettle();
      expect(find.byType(ChoosePatronSheet), findsOneWidget);
      expect(find.byType(held ? LooksSheet : MenuSheet), findsNothing);

      // When she has chosen it is Bob's turn, with nothing over the game.
      await tapLabel(tester, RegExp(r'^Choose pirate: '));
      await tapLabel(tester, 'Recruit');
      expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
      expect(find.byType(Sheet), findsNothing);

      // The cog is as it ever was.
      await tapLabel(tester, 'Menu');
      expect(canTap(tester, 'Undo last move'), isTrue);
      await tapLabel(tester, 'Back to game');
      expect(find.byType(Sheet), findsNothing);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  }

  testWidgets('a move can be taken back from the menu while it is still being '
      'carried out, and then there is no patron to choose', (tester) async {
    final handle = tester.ensureSemantics();
    await takeAndUseCog(tester, held: false);
    await tester.tap(labelled('Undo last move'));
    await tester.pumpAndSettle();
    expect(find.byType(Sheet), findsNothing);
    expect(labelled(RegExp(r'^Ann, to play: 0 points, 0 tokens')), findsOne);
    for (final name in ['white', 'blue', 'green']) {
      expect(labelled('Supply: 4 $name'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a player with no possible move skips their turn', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final start = game(['Ann', 'Bob'], (state) {
      final all = state.supply.colours;
      return state.copyWith(
        supply: const Tokens(Counts.zero, 5),
        players: [
          state.players[0].copyWith(reserved: state.decks[2].take(3).toList()),
          state.players[1].copyWith(tokens: Tokens(all)),
        ],
      );
    });
    await pumpApp(tester, savedGame: start, before: start);
    await tester.pumpAndSettle();
    // The button for it is all there is: no sheet lies over the game, and
    // the menu can be reached, with the last move to take back.
    expect(canTap(tester, 'Skip turn'), isTrue);
    expect(find.byType(Sheet), findsNothing);
    await tapLabel(tester, 'Menu');
    expect(canTap(tester, 'Undo last move'), isTrue);
    await tapLabel(tester, 'Back to game');

    // A card can still be looked at, with its own buttons meanwhile.
    final button = tester.getRect(labelled('Skip turn'));
    await tapLabel(tester, RegExp(r'^Market: tier 1 '));
    expect(labelled('Skip turn'), findsNothing);
    expect(canTap(tester, 'Reserve'), isFalse);
    expect(tester.getRect(labelled('Reserve')), button);
    await tapLabel(tester, 'Cancel move');

    await tapLabel(tester, 'Skip turn');
    expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
    expect(labelled('Skip turn'), findsNothing);
    handle.dispose();
  });

  for (final due in [1, 2]) {
    testWidgets('a patron that is due comes at the end of a skipped turn as '
        'well: $due of them', (tester) async {
      final handle = tester.ensureSemantics();
      const nothing = <int?>[null, null, null, null];
      // Ann can do nothing, and has the bonuses for one of the patrons, or
      // for two of them.
      final start = game(['Ann', 'Bob'], (state) {
        final all = state.supply.colours;
        return state.copyWith(
          supply: const Tokens(Counts.zero, 5),
          market: const [nothing, nothing, nothing],
          decks: const [[], [], []],
          patrons: const [1, 3, 5],
          players: [
            state.players[0].copyWith(
              reserved: state.decks[2].take(3).toList(),
              cards: [
                ...cardsOf(Resource.white, 4),
                ...cardsOf(Resource.blue, 4),
                if (due == 2) ...cardsOf(Resource.green, 4),
              ],
            ),
            state.players[1].copyWith(tokens: Tokens(all)),
          ],
        );
      });
      expect(rules.qualifyingPatrons(start), hasLength(due));
      await pumpApp(tester, savedGame: start, before: start);
      await tester.pumpAndSettle();
      final patron = RegExp(
        '^${defaultLook.patronWord}: ',
        caseSensitive: false,
      );
      expect(labelled(patron), findsNWidgets(3));

      await tapLabel(tester, 'Skip turn');
      if (due == 2) {
        // She chooses first, as at the end of any other turn.
        expect(find.byType(ChoosePatronSheet), findsOneWidget);
        await tapLabel(tester, RegExp(r'^Choose \w+: '));
        await tapLabel(tester, defaultLook.patronChoice.button);
      }
      expect(find.byType(Sheet), findsNothing);
      expect(labelled(RegExp(r'^Ann: 3 points')), findsOneWidget);
      expect(labelled(patron), findsNWidgets(2));
      expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);

      // The turn is taken back like any other, and the patron with it.
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'Undo last move');
      expect(labelled(RegExp(r'^Ann, to play: 0 points')), findsOneWidget);
      expect(labelled(patron), findsNWidgets(3));
      expect(canTap(tester, 'Skip turn'), isTrue);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  }

  group('the end of the game', () {
    /// A game that Bob began and Ann is about to end: she can buy the first
    /// tier 1 card, and has 15 points.
    (GameState, GameCard) ending() {
      final almost = rules
          .newGame(names: ['Ann', 'Bob'], random: Random(2), firstPlayer: 1)
          .copyWith(current: 0);
      final cheap = rules.data.card(almost.market[0][0]!);
      final start = withTokens(almost, Tokens(cheap.cost));
      final held = [
        for (final id in almost.decks[2])
          if (rules.data.card(id).points == 5) id,
      ].take(3).toList();
      return (
        start.copyWith(
          decks: [
            for (final deck in start.decks)
              [
                for (final id in deck)
                  if (!held.contains(id)) id,
              ],
          ],
          players: [
            start.players[0].copyWith(cards: held),
            start.players[1],
          ],
        ),
        cheap,
      );
    }

    Future<MemoryStorage> annEndsIt(WidgetTester tester) async {
      final (start, cheap) = ending();
      final storage = await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      expect(labelled(RegExp(r'^Ann, to play: 15 points')), findsOneWidget);
      await tapLabel(tester, 'Market: ${describeCard(cheap)}');
      await tapLabel(tester, 'Buy');
      return storage;
    }

    /// What it says over the avatar of player number [index].
    String signOf(WidgetTester tester, int index) => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(PlayerPanel).at(index),
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data!)
        .where((text) => RegExp(r'^(\d(st|nd|rd|th)|Finished)$').hasMatch(text))
        .join(' ');

    testWidgets('says that it is over and who won, and the way out leads to '
        'the names', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await annEndsIt(tester);
      expect(find.text('Game over'), findsOneWidget);
      expect(find.text('Ann wins'), findsOneWidget);
      // There is nothing to do but choose between the two buttons.
      expect(
        spoken(tester).where((label) => label != 'Dimmed board'),
        unorderedEquals(['Game over', 'Ann wins', 'Exit', 'Back to game']),
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Game over'), findsOneWidget);

      await tapLabel(tester, 'Exit');
      expect(labelled('Start game'), findsOneWidget);
      expect(storage.entries.containsKey('luminor.game'), isFalse);
      // The names are still there for another game.
      expect(find.text('Ann'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('leaves the table to look at, with the place of each player '
        'and no move to make', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await annEndsIt(tester);
      await tapLabel(tester, 'Back to game');
      expect(find.text('Game over'), findsNothing);
      // Bob went first, which is no longer said: he came second.
      expect(find.text('1st'), findsOneWidget);
      expect(signOf(tester, 0), '1st');
      expect(signOf(tester, 1), '2nd');
      expect(labelled(RegExp(r'^Ann, 1st: 1\d points')), findsOneWidget);
      expect(labelled(RegExp(r'^Bob, 2nd: 0 points')), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        final avatar = tester.getRect(find.byType(AvatarDisc).at(i));
        final sign = tester.getRect(find.text(i == 0 ? '1st' : '2nd'));
        expect(avatar.contains(sign.topLeft), isTrue);
        expect(avatar.contains(sign.bottomRight), isTrue);
      }
      // Nobody is marked as the player to move any more.
      expect(
        find.byWidgetPredicate((w) => w is AvatarDisc && w.marked),
        findsNothing,
      );
      expect(find.textContaining('/10'), findsNothing);

      // Nothing on the table can be moved, and nobody has reserved a card.
      final kept = storage.entries['luminor.game'];
      for (final label in [
        RegExp(r'^Supply: \d+ white'),
        RegExp(r'^Market: tier 2 '),
        RegExp(r'^Ann, 1st: 15 points'),
      ]) {
        expect(canTap(tester, label), isFalse, reason: '$label');
        await tester.tapAt(tester.getCenter(labelled(label).first));
        await tester.pumpAndSettle();
      }
      expect(labelled(RegExp(r'^Staged: ')), findsNothing);
      expect(labelled(RegExp(r'^(Take|Buy|Reserve|Skip turn)')), findsNothing);
      expect(storage.entries['luminor.game'], kept);

      // The scores can be looked at, as during the game.
      await tapLabel(tester, 'Scores');
      expect(labelled(RegExp(r'^Ann scores: tier 3 ')), findsNWidgets(3));
      expect(labelled('Bob has no points'), findsOneWidget);
      await tapLabel(tester, 'Put the scores away');

      // The way out is in the menu, and does not ask whether to abandon it.
      await tapLabel(tester, 'Menu');
      expect(labelled('New game'), findsNothing);
      await tapLabel(tester, 'Back to game');
      expect(find.text('Game over'), findsNothing);
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'Exit');
      expect(labelled('Start game'), findsOneWidget);
      expect(storage.entries.containsKey('luminor.game'), isFalse);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    for (final held in [false, true]) {
      final what = held ? 'the looks' : 'the menu';
      testWidgets('is said in the place of $what, brought up while the last '
          'move was carried out, and that does not come back', (tester) async {
        final handle = tester.ensureSemantics();
        final (start, cheap) = ending();
        await pumpApp(tester, savedGame: start);
        await tester.pumpAndSettle();
        await tapLabel(tester, 'Market: ${describeCard(cheap)}');

        // The cog is used while the card is still on its way to Ann.
        await tester.tap(labelled('Buy'));
        await tester.pump(const Duration(milliseconds: 100));
        await useCogMeanwhile(tester, held: held);
        expect(find.text('Game over'), findsNothing);
        await tester.pumpAndSettle();
        expect(find.text('Game over'), findsOneWidget);
        expect(find.byType(held ? LooksSheet : MenuSheet), findsNothing);

        // Back in the game there is the table to look at, with nothing over it.
        await tapLabel(tester, 'Back to game');
        expect(find.byType(Sheet), findsNothing);
        expect(labelled(RegExp(r'^Ann, 1st: 1\d points')), findsOneWidget);

        // The cog is as it ever was.
        await tapLabel(tester, 'Menu');
        expect(canTap(tester, 'Undo last move'), isTrue);
        await tapLabel(tester, 'Back to game');
        expect(find.byType(Sheet), findsNothing);
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }

    for (final size in const [Size(780, 360), Size(412, 915)]) {
      testWidgets('there are no secrets left: a tap gets out the reserved '
          'cards of any player, or a deck, on '
          '${size.width.round()}x${size.height.round()}', (tester) async {
        final handle = tester.ensureSemantics();
        final dealt = game(['Ann', 'Bob', 'Cat']);
        final top = dealt.decks[1].sublist(dealt.decks[1].length - 3);
        final start = dealt.copyWith(
          decks: [
            dealt.decks[0],
            dealt.decks[1].sublist(0, dealt.decks[1].length - 3),
            const [],
          ],
          players: [
            dealt.players[0].copyWith(reserved: [top[0]]),
            dealt.players[1].copyWith(reserved: [top[1], top[2]]),
            dealt.players[2],
          ],
        );
        String words(int id) => describeCard(rules.data.card(id));
        Finder inHand(int index) => find.descendant(
          of: find.byType(PlayerPanel).at(index),
          matching: find.byType(HeldCardBack),
        );

        final storage = await pumpApp(
          tester,
          size: size,
          savedGame: start.copyWith(finalRound: true, phase: Phase.gameOver),
        );
        await tester.pumpAndSettle();
        await tapLabel(tester, 'Back to game');
        final kept = storage.entries['luminor.game'];
        // They stay face down in the hands.
        expect(
          [for (var i = 0; i < 3; i++) inHand(i).evaluate().length],
          [1, 2, 0],
        );
        expect(labelled('Bob: reserved card 2, face down'), findsOneWidget);
        expect(spoken(tester).where((l) => l.contains(words(top[1]))), isEmpty);

        // Any hand can be tapped, anywhere on it. The cards come out of it,
        // and a second tap in the same place puts them back.
        for (final (index, cards) in [(0, top.take(1)), (1, top.skip(1))]) {
          final at = panelOf(tester, index).topRight + const Offset(-9, 9);
          await tester.tapAt(at);
          await tester.pumpAndSettle();
          expect(inHand(index), findsNothing);
          expect(
            spoken(tester).where((label) => label.startsWith('Reserved: ')),
            [for (final id in cards) 'Reserved: ${words(id)}'],
          );
          await tester.tapAt(at);
          await tester.pumpAndSettle();
          expect(labelled(RegExp('^Reserved: ')), findsNothing);
          expect(inHand(index), findsNWidgets(cards.length));
        }
        // So does a tap on another hand, or on one of the cards: there is
        // nothing to be done with it.
        await tester.tapAt(panelOf(tester, 1).center);
        await tester.pumpAndSettle();
        await tester.tapAt(panelOf(tester, 2).center);
        await tester.pumpAndSettle();
        expect(labelled(RegExp('^Reserved: ')), findsNothing);
        await tester.tapAt(panelOf(tester, 1).center);
        await tester.pumpAndSettle();
        await tester.tapAt(
          tester.getCenter(labelled('Reserved: ${words(top[1])}')),
        );
        await tester.pumpAndSettle();
        expect(labelled(RegExp('^(Reserved|Staged): ')), findsNothing);
        // One with nothing in it has nothing to show.
        await tester.tapAt(panelOf(tester, 2).center);
        await tester.pumpAndSettle();
        expect(labelled(RegExp('^Put the ')), findsNothing);

        // A deck shows all that is left of it, the next card first. Not all
        // of them are off it at once.
        final faces = find.byType(CardFace).evaluate().length;
        for (final tier in [1, 2]) {
          final deck = start.decks[tier - 1];
          final pile = tester.getCenter(labelled(RegExp('^Tier $tier deck')));
          await tester.tapAt(pile);
          await tester.pumpAndSettle();
          expect(
            spoken(tester).where((label) => label.startsWith('In the deck: ')),
            [for (final id in deck.reversed) 'In the deck: ${words(id)}'],
          );
          final seen = find.byType(CardFace).evaluate().length - faces;
          expect(seen, inInclusiveRange(4, deck.length - 1));
          // A second tap in the same place puts them all back.
          await tester.tapAt(pile);
          await tester.pumpAndSettle();
          expect(labelled(RegExp('^In the deck: ')), findsNothing);
          expect(find.byType(CardFace), findsNWidgets(faces));
        }
        expect(canTap(tester, 'Tier 3 deck, 0 cards left'), isFalse);
        // And so does a tap on a hand.
        await tapLabel(tester, RegExp('^Tier 2 deck'));
        await tester.tapAt(panelOf(tester, 0).center);
        await tester.pumpAndSettle();
        expect(labelled(RegExp('^(In the deck|Reserved): ')), findsNothing);

        // Nothing of the game has changed with all that.
        expect(storage.entries['luminor.game'], kept);
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }

    for (final size in const [Size(780, 360), Size(412, 915)]) {
      testWidgets('the cards of a deck are dragged off it and back on again, '
          'on ${size.width.round()}x${size.height.round()}', (tester) async {
        final handle = tester.ensureSemantics();
        final over = game(['Ann', 'Bob'])
            .copyWith(finalRound: true, phase: Phase.gameOver);
        await pumpApp(tester, size: size, savedGame: over);
        await tester.pumpAndSettle();
        await tapLabel(tester, 'Back to game');
        final deck = over.decks[0].reversed.toList();
        final pile = tester.getCenter(labelled(RegExp('^Tier 1 deck')));
        await tester.tapAt(pile);
        await tester.pumpAndSettle();
        final drag = tester.widget<DeckDrag>(find.byType(DeckDrag));
        final row = drag.least;
        final step = drag.step;

        // Which cards of the deck are seen face up, by their order in it, and
        // how far across the screen.
        Map<int, double> seen() => {
          for (final (order, id) in deck.indexed)
            for (final element
                in find
                    .byWidgetPredicate(
                      (widget) => widget is CardFace && widget.card.id == id,
                    )
                    .evaluate())
              order: tester
                  .getCenter(find.byElementPredicate((e) => e == element))
                  .dx,
        };
        // The next that would have come is the furthest from the deck.
        final places = seen().values.toList();
        expect(seen().keys, [for (var i = 0; i < row; i++) i]);
        for (var i = 1; i < row; i++) {
          expect(places[i], lessThan(places[i - 1]));
        }
        expect(places.last, greaterThan(pile.dx));
        void expectInPlace({required int off}) {
          final now = seen();
          expect(now.keys, [for (var i = off - row; i < off; i++) i]);
          for (var i = 0; i < row; i++) {
            // The furthest are on a pile, which leans a little as it grows.
            expect(now[off - row + i], closeTo(places[i], i == 0 ? 4 : 0.5));
          }
          expect(
            spoken(tester).where((label) => label.startsWith('In the deck: ')),
            hasLength(deck.length),
          );
        }

        // They follow the finger, from wherever that is on the table. One
        // that is let go of on its way goes on to the nearest place. That is
        // not a tap.
        final from = Offset(
          size.width * 0.5,
          tester.getCenter(find.byType(DeckDrag)).dy,
        );
        final finger = await tester.startGesture(from);
        Future<void> move(double dx) async {
          await finger.moveBy(Offset(dx, 0));
          await tester.pump(const Duration(milliseconds: 100));
        }

        await move(25);
        final begun = seen()[row - 1]!;
        await move(step * 0.4);
        expect(seen()[row - 1], closeTo(begun + step * 0.4, step * 0.03));
        await move(step * 0.4);
        // The next has turned over by now, and is not where it is going yet.
        expect(seen()[row], lessThan(places.last - 1));
        expect(seen()[row], greaterThan(pile.dx));
        await tester.pump(const Duration(milliseconds: 400));
        await finger.up();
        await tester.pumpAndSettle();
        expectInPlace(off: row + 1);
        // Some of the way is lost until it is known for a drag.
        await tester.dragFrom(from, Offset(-step * 0.7 - kTouchSlop, 0));
        await tester.pumpAndSettle();
        expectInPlace(off: row);
        // No more go back on it than there have to be to fill the row.
        await tester.dragFrom(from, Offset(-step * 2, 0));
        await tester.pumpAndSettle();
        expectInPlace(off: row);

        // Thrown, they go on by themselves. A tap stops them and does no
        // more, and then too none is left on its way.
        await tester.flingFrom(from, const Offset(60, 0), 900);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final going = seen();
        await tester.pump(const Duration(milliseconds: 60));
        expect(seen(), isNot(going));
        await tester.tapAt(from);
        await tester.pumpAndSettle();
        final stopped = seen().keys.last + 1;
        expect(stopped, inExclusiveRange(row, deck.length));
        expectInPlace(off: stopped);
        await tester.flingFrom(from, const Offset(60, 0), 900);
        await tester.pumpAndSettle();
        final further = seen().keys.last + 1;
        expect(further, inExclusiveRange(stopped + 1, deck.length));
        expectInPlace(off: further);

        // The last card is the end of it.
        for (var i = 0; i < 8; i++) {
          await tester.flingFrom(from, const Offset(100, 0), 5000);
          await tester.pumpAndSettle();
        }
        expectInPlace(off: deck.length);
        for (var i = 0; i < 8; i++) {
          await tester.flingFrom(from, const Offset(-100, 0), 5000);
          await tester.pumpAndSettle();
        }
        expectInPlace(off: row);

        // At rest, a tap puts the cards back. It begins afresh the next time.
        await tester.flingFrom(from, const Offset(100, 0), 900);
        await tester.pumpAndSettle();
        await tester.tapAt(from);
        await tester.pumpAndSettle();
        expect(labelled(RegExp('^In the deck: ')), findsNothing);
        expect(seen(), isEmpty);
        await tester.tapAt(pile);
        await tester.pumpAndSettle();
        expectInPlace(off: row);
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }

    testWidgets('three reserved cards are read out in their order, though the '
        'middle one is the highest', (tester) async {
      final handle = tester.ensureSemantics();
      final dealt = game(['Ann', 'Bob']);
      final held = dealt.decks[1].take(3).toList();
      await pumpApp(
        tester,
        savedGame: dealt.copyWith(
          finalRound: true,
          phase: Phase.gameOver,
          decks: [dealt.decks[0], dealt.decks[1].sublist(3), dealt.decks[2]],
          players: [
            dealt.players[0].copyWith(reserved: held),
            dealt.players[1],
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tapLabel(tester, 'Back to game');
      expect(
        [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.label.startsWith('Ann: reserved')) node.label,
        ],
        [for (var i = 1; i <= 3; i++) 'Ann: reserved card $i, face down'],
      );
      handle.dispose();
    });

    testWidgets('what is hidden is hidden again when the last move is taken '
        'back', (tester) async {
      final handle = tester.ensureSemantics();
      final (start, cheap) = ending();
      final card = start.decks[0].last;
      final other = start.decks[0][start.decks[0].length - 2];
      await pumpApp(
        tester,
        savedGame: start.copyWith(
          decks: [
            start.decks[0].sublist(0, start.decks[0].length - 2),
            ...start.decks.skip(1),
          ],
          players: [
            start.players[0].copyWith(reserved: [card]),
            start.players[1].copyWith(reserved: [other]),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tapLabel(tester, 'Market: ${describeCard(cheap)}');
      await tapLabel(tester, 'Buy');
      await tapLabel(tester, 'Back to game');
      await tester.tapAt(panelOf(tester, 1).center);
      await tester.pumpAndSettle();
      expect(
        labelled('Reserved: ${describeCard(rules.data.card(other))}'),
        findsOneWidget,
      );
      await tester.tapAt(panelOf(tester, 1).center);
      await tester.pumpAndSettle();

      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'Undo last move');
      await tester.tapAt(panelOf(tester, 1).center);
      await tester.pumpAndSettle();
      expect(labelled(RegExp('^Reserved: ')), findsNothing);
      // A deck is there to reserve from again, unseen.
      await tapLabel(tester, RegExp('^Tier 1 deck'));
      expect(labelled(RegExp('^In the deck: ')), findsNothing);
      expect(labelled('Staged: unseen tier 1 card'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the last move can still be taken back, and the end is told '
        'again when it comes again', (tester) async {
      final handle = tester.ensureSemantics();
      await annEndsIt(tester);
      await tapLabel(tester, 'Back to game');
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'Undo last move');
      expect(labelled(RegExp(r'^Ann, to play: 15 points')), findsOneWidget);
      expect(
        [signOf(tester, 0), signOf(tester, 1)],
        ['', '1st'],
        reason: 'Bob went first',
      );

      final (_, cheap) = ending();
      await tapLabel(tester, 'Market: ${describeCard(cheap)}');
      await tapLabel(tester, 'Buy');
      expect(find.text('Game over'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a finished game is there again after a reload, until it is '
        'left', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await annEndsIt(tester);
      await tapLabel(tester, 'Back to game');
      Future<void> reload() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(await opened(storage));
        await tester.pumpAndSettle();
      }

      await reload();
      expect(find.text('Ann wins'), findsOneWidget);
      await tapLabel(tester, 'Back to game');
      expect(signOf(tester, 0), '1st');
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'Exit');
      await reload();
      expect(labelled('Start game'), findsOneWidget);
      expect(find.byType(PlayerPanel), findsNothing);
      handle.dispose();
    });

    testWidgets('players who share the first place have drawn: both are '
        'first, and the next is third', (tester) async {
      final handle = tester.ensureSemantics();
      final start = game(['Ann', 'Bob', 'Cat']);
      // As many points as each other, on as many cards.
      final alike = start.decks[2]
          .where((id) => rules.data.card(id).points == 4)
          .take(4)
          .toList();
      final three = start.copyWith(
        phase: Phase.gameOver,
        finalRound: true,
        players: [
          start.players[0].copyWith(cards: alike.take(2).toList()),
          start.players[1].copyWith(cards: alike.skip(2).toList()),
          start.players[2],
        ],
        decks: [
          start.decks[0],
          start.decks[1],
          [
            for (final id in start.decks[2])
              if (!alike.contains(id)) id,
          ],
        ],
      );
      await pumpApp(tester, savedGame: three);
      await tester.pumpAndSettle();
      expect(find.text('Ann and Bob draw'), findsOneWidget);
      await tapLabel(tester, 'Back to game');
      expect(
        [for (var i = 0; i < 3; i++) signOf(tester, i)],
        ['1st', '1st', '3rd'],
      );
      handle.dispose();
    });

    /// A game that is over, in which the first [level] of those called
    /// [names] have as many points as each other, on as many cards, and the
    /// others have none.
    GameState drawn(List<String> names, int level) {
      final start = game(names);
      final alike = start.decks[2]
          .where((id) => rules.data.card(id).points == 4)
          .take(level)
          .toList();
      return start.copyWith(
        phase: Phase.gameOver,
        finalRound: true,
        players: [
          for (final (i, player) in start.players.indexed)
            i < level ? player.copyWith(cards: [alike[i]]) : player,
        ],
        decks: [
          start.decks[0],
          start.decks[1],
          [
            for (final id in start.decks[2])
              if (!alike.contains(id)) id,
          ],
        ],
      );
    }

    // Between all who played a draw names nobody, and between two of them
    // it is no more than the word.
    for (final (names, level, news) in [
      (['Ann', 'Bob'], 2, 'Draw'),
      (['Ann', 'Bob', 'Cat'], 3, 'Everyone draws'),
      (['Ann', 'Bob', 'Cat', 'Dan'], 4, 'Everyone draws'),
      (['Ann', 'Bob', 'Cat'], 2, 'Ann and Bob draw'),
      (['Ann', 'Bob', 'Cat', 'Dan'], 2, 'Ann and Bob draw'),
      (['Ann', 'Bob', 'Cat', 'Dan'], 3, 'Ann, Bob and Cat draw'),
    ]) {
      testWidgets('a draw between $level of ${names.length} players is told '
          'as "$news"', (tester) async {
        final handle = tester.ensureSemantics();
        final over = drawn(names, level);
        expect(rules.winners(over), [for (var i = 0; i < level; i++) i]);
        await pumpApp(tester, savedGame: over);
        await tester.pumpAndSettle();
        // That is all that is said there, on one line under "Game over".
        expect(
          spoken(tester).where((label) => label != 'Dimmed board'),
          unorderedEquals(['Game over', news, 'Exit', 'Back to game']),
        );
        expect(find.text(news), findsOneWidget);
        // Back in the game each of them is first.
        await tapLabel(tester, 'Back to game');
        for (var i = 0; i < names.length; i++) {
          expect(signOf(tester, i) == '1st', i < level);
        }
        handle.dispose();
      });
    }
  });

  group('the scores', () {
    /// A game under way: Ann has cards of every tier, with points and
    /// without, and a patron; Bob has a card with points, and Cat has only
    /// cards without.
    GameState underWay() {
      final start = game(['Ann', 'Bob', 'Cat']);
      final given = <int>{};
      List<int> some(int tier, int count, {bool scoring = true}) {
        final ids = start.decks[tier - 1]
            .where(
              (id) =>
                  !given.contains(id) &&
                  (rules.data.card(id).points > 0) == scoring,
            )
            .take(count)
            .toList();
        given.addAll(ids);
        return ids;
      }

      final players = [
        start.players[0].copyWith(
          cards: [
            ...some(2, 3),
            ...some(1, 2, scoring: false),
            ...some(3, 1),
            ...some(1, 1),
          ],
          patrons: [start.patrons.first],
          reserved: some(3, 1),
        ),
        start.players[1].copyWith(cards: some(2, 1)),
        start.players[2].copyWith(cards: some(1, 2, scoring: false)),
      ];
      return start.copyWith(
        players: players,
        patrons: start.patrons.skip(1).toList(),
        decks: [
          for (final deck in start.decks)
            [
              for (final id in deck)
                if (!given.contains(id)) id,
            ],
        ],
      );
    }

    Finder out() => labelled(RegExp(r'^\w+ scores: '));

    for (final size in const [
      Size(780, 360),
      Size(1280, 800),
      Size(412, 915),
    ]) {
      testWidgets('are out of the hands at a tap on the button beside the cog, '
          'each player\'s next to their hand and sorted by tier: '
          '${size.width.round()}x${size.height.round()}', (tester) async {
        final handle = tester.ensureSemantics();
        final state = underWay();
        await pumpApp(tester, size: size, savedGame: state);
        await tester.pumpAndSettle();
        final button = tester.getRect(find.byIcon(Icons.emoji_events));
        final cog = tester.getRect(find.byIcon(Icons.settings));
        expect(button.right, lessThan(cog.left));
        expect(button.center.dy, closeTo(cog.center.dy, 0.5));

        // They lie where the buttons and the number of tokens are, which are gone meanwhile.
        double buttons() => tester
            .widget<AnimatedOpacity>(
              find.ancestor(
                of: find.byType(StagingArea),
                matching: find.byType(AnimatedOpacity),
              ),
            )
            .opacity;
        expect(buttons(), 1);
        await tapLabel(tester, 'Scores');
        expect(buttons(), 0);
        // Everything that scores, and nothing else.
        final scoring = {
          for (final (i, player) in state.players.indexed)
            for (final id in player.cards)
              if (rules.data.card(id).points > 0)
                '${player.name} scores: ${describeCard(rules.data.card(id))}': (
                  i,
                  rules.data.card(id).tier,
                ),
        };
        expect(out(), findsNWidgets(scoring.length + 1));
        expect(
          labelled(
            'Ann scores: pirate, '
            '${describePatron(rules.data.patron(state.players[0].patrons[0]))}',
          ),
          findsOneWidget,
        );
        expect(labelled('Cat has no points'), findsOneWidget);
        expect(labelled('Ann has no points'), findsNothing);

        // Away from the hand it goes by tier, and the patrons are the last.
        final upright = size.height > size.width;
        double along(Rect rect) => upright ? -rect.center.dy : rect.center.dx;
        final spots = <(int, int), List<Rect>>{};
        scoring.forEach((label, who) {
          (spots[who] ??= []).add(tester.getRect(labelled(label)));
        });
        for (final MapEntry(key: (player, _), value: rects) in spots.entries) {
          final panel = panelOf(tester, player);
          for (final rect in rects) {
            expect(rect.overlaps(panel), isFalse);
            if (upright) {
              expect(rect.center.dx, closeTo(panel.center.dx, panel.width / 2));
            } else {
              expect(rect.center.dy, closeTo(panel.center.dy, 6));
            }
          }
        }
        final [first] = spots[(0, 1)]!;
        final second = spots[(0, 2)]!..sort((a, b) => a.left.compareTo(b.left));
        final [third] = spots[(0, 3)]!;
        final patron = tester.getRect(
          labelled(RegExp(r'^Ann scores: pirate, ')),
        );
        for (final rect in second) {
          expect(along(rect), greaterThan(along(first)));
          expect(along(rect), lessThan(along(third)));
        }
        expect(along(patron), greaterThan(along(third)));
        // Fanned out: each covers part of the one before it.
        expect(second, hasLength(3));
        for (var i = 1; i < 3; i++) {
          expect(second[i].left, greaterThan(second[i - 1].left));
          expect(second[i].left, lessThan(second[i - 1].right));
        }
        // The table is covered, and the hands are not.
        final read = spoken(tester);
        expect(read.where((label) => label.startsWith('Market')), isEmpty);
        expect(read.where((label) => label.startsWith('Menu')), isEmpty);
        expect(read.where((label) => label.startsWith('Ann, to play')), [
          anything,
        ]);
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }

    testWidgets('are put away by a tap anywhere, and nothing else comes of '
        'it', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: underWay());
      await tester.pumpAndSettle();
      await tapLabel(tester, RegExp(r'^Supply: \d white'));
      final button = tester.getCenter(labelled('Scores'));
      final places = {
        'where the button is': button,
        'the menu': tester.getCenter(labelled('Menu')),
        'the market': tester.getCenter(
          labelled(RegExp(r'^Market: tier 1 ')).last,
        ),
        'the staged token': tester.getCenter(labelled('Staged: white token')),
        'her reserved card': tester.getCenter(
          labelled('Ann: reserved card 1, face down'),
        ),
        'her name': tester.getCenter(labelled(RegExp(r'^Ann, to play:'))),
        'the hand of another': panelOf(tester, 1).center,
      };
      for (final MapEntry(key: name, value: place) in places.entries) {
        await tester.tapAt(button);
        await tester.pumpAndSettle();
        expect(out(), findsWidgets, reason: name);
        await tester.tapAt(place);
        await tester.pumpAndSettle();
        expect(out(), findsNothing, reason: name);
        expect(labelled('Staged: white token'), findsOneWidget, reason: name);
        expect(labelled(RegExp(r'^Reserved: ')), findsNothing, reason: name);
        expect(labelled('Back to game'), findsNothing, reason: name);
      }
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('change no number in the hands while they come and go', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: underWay());
      await tester.pumpAndSettle();
      List<String> written() => [
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: find.byType(PlayerPanel),
            matching: find.byType(Text),
          ),
        ))
          text.data!,
      ];
      final before = written();
      for (final place in ['Scores', 'Put the scores away']) {
        await tester.tap(labelled(place));
        for (var i = 0; i < 25; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(written(), before);
        }
      }
      handle.dispose();
    });
  });

  testWidgets('the page opens in the game that was left unfinished, which '
      'can be abandoned from its menu', (tester) async {
    final handle = tester.ensureSemantics();
    final left = rules.apply(
      game(['Ann', 'Bob']),
      TakeTokens(Counts([1, 0, 1, 1, 0])),
    );
    final storage = await pumpApp(tester, savedGame: left);
    await tester.pumpAndSettle();
    // No set-up screen, and nothing to press first: the game is there as it
    // was, with Bob to play.
    expect(labelled('Start game'), findsNothing);
    expect(labelled(RegExp(r'^Ann: 0 points, 3 tokens')), findsOneWidget);
    expect(
      labelled(RegExp(r'^Bob, to play: 0 points, 0 tokens')),
      findsOneWidget,
    );

    await tapLabel(tester, 'Menu');
    await tapLabel(tester, 'New game');
    await tapLabel(tester, 'Abandon game');
    expect(labelled('Start game'), findsOneWidget);
    expect(storage.entries.containsKey('luminor.game'), isFalse);
    handle.dispose();
  });

  group('the buttons of the menu', () {
    for (final size in const [
      Size(412, 915),
      Size(360, 660),
      Size(780, 360),
      Size(820, 1180),
      Size(1280, 800),
    ]) {
      testWidgets('have words that are all as large, on a screen of '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpApp(tester, size: size, savedGame: game(['Ann', 'Bob']));
        await tapLabel(tester, 'Menu');
        final heights = <double>[];
        void measure(List<String> labels) {
          for (final label in labels) {
            heights.add(tester.getRect(find.text(label)).height);
            final button = tester.getSize(labelled(label));
            expect(button.width, greaterThan(button.height * 3), reason: label);
          }
        }

        measure(['Back to game', 'Undo last move', 'New game']);
        await tapLabel(tester, 'New game');
        measure(['Abandon game', 'Keep playing']);
        for (final height in heights) {
          expect(height, closeTo(heights.first, 0.01));
        }
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }
  });

  testWidgets('on a phone the invitation comes first, and then the game '
      'that was left', (tester) async {
    final handle = tester.ensureSemantics();
    final device = FakeHandheld();
    await pumpApp(tester, immersive: device, savedGame: game(['Ann', 'Bob']));
    expect(labelled('Full screen'), findsOneWidget);
    expect(labelled(RegExp(r', to play:')), findsNothing);

    await tapOver(tester, 'Full screen');
    expect(device.entered, 1);
    expect(labelled('Start game'), findsNothing);
    expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('turning the invitation down leads to the game that was left '
      'as well', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(
      tester,
      immersive: FakeHandheld(),
      savedGame: game(['Ann', 'Bob']),
    );
    await tapLabel(tester, 'Continue');
    expect(labelled('Start game'), findsNothing);
    expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the menu can be opened and closed, and backs out of leaving', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, savedGame: game(['Ann', 'Bob']));
    await tester.pumpAndSettle();
    // Opening the menu puts back whatever was staged.
    await tapLabel(tester, RegExp(r'^Supply: 4 white'));
    // The button for it is a cog.
    expect(
      find.descendant(
        of: find.bySemanticsLabel('Menu'),
        matching: find.byIcon(Icons.settings),
      ),
      findsOneWidget,
    );
    await tapLabel(tester, 'Menu');
    // Full screen is not offered there: on a phone there is a button for
    // it beside the cog.
    expect(labelled('Full screen'), findsNothing);
    await tapLabel(tester, 'New game');
    await tapLabel(tester, 'Keep playing');
    await tapLabel(tester, 'Back to game');
    expect(labelled('Back to game'), findsNothing);
    expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);
    expect(labelled(RegExp(r'^Staged: ')), findsNothing);
    handle.dispose();
  });

  group('the looks', () {
    /// The one that everything has now.
    Look lookNow(WidgetTester tester) =>
        lookOf(tester.element(find.byType(Scaffold)));

    testWidgets('come up when the cog is held down, and the one that is '
        'tapped is there at once and for the next visit', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(tester, savedGame: game(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      expect(lookNow(tester).name, 'Plunder');
      await tapLabel(tester, RegExp(r'^Supply: 4 white'));

      await holdCog(tester);
      // It is not the menu that comes up.
      expect(labelled('Undo last move'), findsNothing);
      expect(over('Theme: Plunder, chosen'), findsOneWidget);
      expect(storage.entries.keys, isNot(contains('luminor.look')));

      // The picker stays open while each choice is tried, including
      // returning to the default. Only the current one is marked.
      for (final look in [...looks.skip(1), defaultLook]) {
        await tapOver(tester, 'Theme: ${look.name}');
        expect(lookNow(tester), same(look));
        expect(storage.entries['luminor.look'], look.id);
        expect(over('Theme: ${look.name}, chosen'), findsOneWidget);
        expect(over(RegExp(r'^Theme: .*, chosen$')), findsOneWidget);
      }
      await tapOver(tester, 'Theme: Prototype');

      await tapOver(tester, 'Back to game');
      expect(find.byType(LooksSheet), findsNothing);
      expect(lookNow(tester).name, 'Prototype');
      // Nothing has happened to the game.
      expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);
      expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);

      // A tap on the cog leads to the menu, as ever.
      await tapLabel(tester, 'Menu');
      expect(over('Undo last move'), findsOneWidget);
      expect(find.byType(LooksSheet), findsNothing);
      handle.dispose();
    });

    for (final size in const [
      Size(780, 360),
      Size(412, 915),
      Size(640, 360),
      Size(1024, 768),
      Size(1280, 800),
    ]) {
      testWidgets('fit in balanced rows with every choice tappable at $size', (
        tester,
      ) async {
        await pumpApp(tester, size: size, savedGame: game(['Ann', 'Bob']));
        await tester.pumpAndSettle();
        await holdCog(tester);
        final rows = <double, int>{};
        for (final look in looks) {
          final label =
              'Theme: ${look.name}${look == defaultLook ? ', chosen' : ''}';
          final choice = over(label);
          expect(choice.hitTestable(), findsOneWidget);
          final y = tester.getCenter(choice).dy;
          rows.update(y, (n) => n + 1, ifAbsent: () => 1);
        }
        // Only the last may be shorter, and that by no more than one.
        final columns = rows.values.first;
        expect(rows.values.take(rows.length - 1), everyElement(columns));
        expect(rows.values.last, anyOf(columns, columns - 1));
      });
    }

    testWidgets('come up too if the page was so busy that it only heard of the '
        'press when that was over', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: game(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      final cog = tester.getCenter(labelled('Menu'));

      /// Presses it for so many milliseconds, which are over at once here.
      Future<void> press(int milliseconds) async {
        const from = Duration(seconds: 9);
        final finger = await tester.createGesture();
        await finger.down(cog, timeStamp: from);
        await finger.up(timeStamp: from + Duration(milliseconds: milliseconds));
        await tester.pumpAndSettle();
      }

      await press(700);
      expect(find.byType(LooksSheet), findsOneWidget);
      await tapOver(tester, 'Back to game');
      await press(200);
      expect(find.byType(LooksSheet), findsNothing);
      expect(over('Undo last move'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('are put away by a tap beside them', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: game(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      await holdCog(tester);
      expect(find.byType(LooksSheet), findsOneWidget);
      await tester.tapAt(const Offset(12, 200));
      await tester.pumpAndSettle();
      expect(find.byType(LooksSheet), findsNothing);
      expect(lookNow(tester), defaultLook);
      handle.dispose();
    });

    testWidgets('the page opens in the one that was chosen, once it may know '
        'which that is', (tester) async {
      final handle = tester.ensureSemantics();
      final lock = HeldElsewhere();
      await pumpTab(
        tester,
        lock: lock,
        storage: MemoryStorage({'luminor.look': 'prototype'}),
      );
      expect(labelled('Start game'), findsNothing);
      expect(lookNow(tester), defaultLook);
      lock.handOver();
      await tester.pumpAndSettle();
      expect(labelled('Start game'), findsOneWidget);
      expect(lookNow(tester).name, 'Prototype');
      handle.dispose();
    });

    testWidgets('one that there is no longer is the default', (tester) async {
      await pumpApp(tester, look: 'steampunk');
      expect(lookNow(tester), defaultLook);
    });

    testWidgets('one whose pictures are late is drawn without them, and '
        'again when they come', (tester) async {
      final late_ = LateLook();
      looks.add(late_);
      addTearDown(() => looks.remove(late_));
      await pumpApp(tester, look: 'late', savedGame: game(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      expect(lookNow(tester), late_);
      expect(late_.drewHandsWith, isNotEmpty);
      expect(late_.drewHandsWith, everyElement(isFalse));

      late_.drewHandsWith.clear();
      late_.arrive.complete();
      await tester.pumpAndSettle();
      expect(late_.drewHandsWith, isNotEmpty);
      expect(late_.drewHandsWith, everyElement(isTrue));
    });

    testWidgets('one that was left short of some pictures is asked for them '
        'again after a while, and all is drawn again once they have come', (
      tester,
    ) async {
      final short = ShortLook();
      looks.add(short);
      addTearDown(() => looks.remove(short));
      await pumpApp(tester, look: 'short', savedGame: game(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      expect(lookNow(tester), short);
      final drawn = short.drewHands;
      expect(drawn, greaterThan(0));

      // After 2 seconds, then after 4, 8, 16 and 30 more: that is a minute.
      // Nothing came, so there was nothing to draw again.
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();
      expect(short.asked, 6);
      expect(short.drewHands, drawn);

      short.lacking = false;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(short.asked, 7);
      expect(short.drewHands, greaterThan(drawn));
      await tester.pump(const Duration(minutes: 5));
      expect(short.asked, 7);
      expect(tester.takeException(), isNull);
    });

    testWidgets('one that is short of pictures is not asked for them while '
        'the page is behind another, and is at once when that is over', (
      tester,
    ) async {
      final short = ShortLook();
      looks.add(short);
      addTearDown(() => looks.remove(short));
      await pumpApp(tester, look: 'short', savedGame: game(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      final asked = short.asked;
      expect(asked, greaterThan(0));

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(minutes: 5));
      expect(short.asked, asked);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(short.asked, asked + 1);
      await tester.pump(const Duration(seconds: 2));
      expect(short.asked, asked + 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('one that was left short of pictures is asked again when the '
        'list of looks comes up, and when it is chosen', (tester) async {
      final short = ShortLook();
      looks.add(short);
      addTearDown(() => looks.remove(short));
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: game(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      // Nobody has wanted it yet.
      expect(short.asked, 0);
      await holdCog(tester);
      expect(short.asked, 1);
      // By itself it is asked again five times in the next minute, and then
      // not for half a minute.
      await tester.pump(const Duration(seconds: 61));
      await tester.pump();
      expect(short.asked, 6);

      await tapOver(tester, 'Back to game');
      expect(short.asked, 6);
      await holdCog(tester);
      expect(short.asked, 7);
      await tapOver(tester, 'Theme: Short');
      expect(lookNow(tester), short);
      expect(short.asked, 8);

      // One that is short of nothing is asked by neither.
      short.lacking = false;
      await tapOver(tester, 'Theme: ${defaultLook.name}');
      await tapOver(tester, 'Theme: Short');
      expect(short.asked, 9);
      expect(short.isShort, isFalse);
      await tapOver(tester, 'Theme: ${defaultLook.name}');
      await tapOver(tester, 'Theme: Short');
      await tapOver(tester, 'Back to game');
      await holdCog(tester);
      expect(short.asked, 9);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('one with clusters has every token taken by a tap on it, where '
        'they hide some of each other as well', (tester) async {
      final handle = tester.ensureSemantics();
      final look = looks.firstWhere((look) => look.statureOf(null) != null);
      await pumpApp(
        tester,
        look: look.id,
        size: const Size(780, 360),
        savedGame: game(['Ann', 'Bob', 'Cy', 'Di']),
      );
      await tester.pumpAndSettle();
      for (final resource in Resource.values) {
        final tokens = find.byWidgetPredicate(
          (widget) => widget is TokenPiece && widget.kind == resource.index,
        );
        final places = [
          for (final token in tokens.evaluate())
            tester.getCenter(find.byWidget(token.widget)),
        ];
        expect(places, hasLength(7));
        for (final at in places) {
          await tester.tapAt(at);
          await tester.pumpAndSettle();
          expect(
            labelled('Staged: ${look.wordFor(resource)} token'),
            findsOneWidget,
            reason: '$resource at $at',
          );
          await tapLabel(tester, 'Cancel move');
        }
      }
      handle.dispose();
    });

    /// Where all the pieces, the symbols and what can be tapped are, each
    /// with what it is.
    List<String> laidOut(WidgetTester tester) {
      const kinds = {
        Tappable,
        PlayerPanel,
        AvatarDisc,
        CardFace,
        CardBack,
        HeldCardBack,
        PatronTile,
        TokenPiece,
        TokenDot,
        TokenPile,
        BonusChip,
        Emblem,
        TextField,
      };
      return [
        for (final element
            in find
                .byWidgetPredicate((w) => kinds.contains(w.runtimeType))
                .evaluate())
          if (element.renderObject! as RenderBox case final box)
            '${element.widget.runtimeType} '
                '${MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size)}',
      ];
    }

    for (final size in const [
      Size(780, 360),
      Size(412, 915),
      Size(1280, 800),
    ]) {
      testWidgets('everything is in the same place in all of them, but for the '
          'table where the tokens are in clusters, and is called the same but '
          'for the game itself, a patron and a colour that is another: '
          '${size.width.round()}x${size.height.round()}', (tester) async {
        final handle = tester.ensureSemantics();
        final playing = game(['Ann', 'Bob', 'Cy'], (state) {
          final deck = [...state.decks[0]];
          final player = state.currentPlayer.copyWith(
            cards: [for (var i = 0; i < 6; i++) deck.removeLast()],
            reserved: [deck.removeLast(), deck.removeLast()],
          );
          return withTokens(
            state
                .copyWith(decks: [deck, ...state.decks.skip(1)])
                .withCurrentPlayer(player),
            Tokens(Counts([2, 2, 2, 2, 1])),
          );
        });
        final choosing = game(['Ann', 'Bob', 'Cy'], (state) {
          final patrons = rules.data.patrons.take(2);
          return state
              .copyWith(patrons: [for (final patron in patrons) patron.id])
              .withCurrentPlayer(
                state.currentPlayer.copyWith(
                  cards: [
                    for (final r in Resource.values)
                      ...cardsOf(
                        r,
                        patrons
                            .map((patron) => patron.requirement[r])
                            .reduce(max),
                      ),
                  ],
                ),
              );
        });
        Future<Map<String, List<String>>> screensOf(Look look) async {
          final screens = <String, List<String>>{};
          void take(String name) =>
              screens[name] = [...laidOut(tester), ...spoken(tester)];

          await tester.pumpWidget(const SizedBox());
          await pumpApp(tester, size: size, look: look.id);
          await tester.pumpAndSettle();
          expect(lookNow(tester), look);
          await tapLabel(tester, '4 players');
          take('setting up');
          await tapLabel(tester, 'Avatar for Player 2');
          take('avatars');

          await tester.pumpWidget(const SizedBox());
          await pumpApp(tester, size: size, look: look.id, savedGame: playing);
          await tester.pumpAndSettle();
          take('the game');
          await tapReserved(tester, RegExp(': reserved card 1, face down'));
          take('reserved cards');
          await tapLabel(tester, RegExp(r'^Reserved: '));
          take('a card staged');
          await tapLabel(tester, 'Cancel move');
          await tapLabel(tester, 'Scores');
          take('the scores');
          await tapLabel(tester, 'Put the scores away');
          for (final name in ['white', 'blue', 'green']) {
            await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
          }
          take('tokens staged');
          await tapLabel(tester, 'Take');
          take('giving back');
          await tapLabel(tester, 'Cancel');
          await tapLabel(tester, 'Menu');
          take('the menu');

          await tester.pumpWidget(const SizedBox());
          await pumpApp(tester, size: size, look: look.id, savedGame: choosing);
          await tester.pumpAndSettle();
          for (final name in ['white', 'blue', 'green']) {
            await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
          }
          await tapLabel(tester, 'Take');
          take('the choice of a patron');

          await tester.pumpWidget(const SizedBox());
          await pumpApp(
            tester,
            size: size,
            look: look.id,
            savedGame: playing.copyWith(phase: Phase.gameOver),
          );
          await tester.pumpAndSettle();
          take('the end');
          await tapLabel(tester, 'Back to game');
          await tapLabel(tester, RegExp('^Tier 2 deck'));
          take('a deck');
          return screens;
        }

        // One with its tokens in piles, as most have.
        final first = looks.firstWhere((look) => look.statureOf(null) == null);
        final as_ = await screensOf(first);
        for (final MapEntry(:key, :value) in as_.entries) {
          expect(value, hasLength(greaterThan(3)), reason: key);
        }

        /// What of that is not on the table, nor as large as what is there: the
        /// hands, and all that is read out.
        List<String> besideTable(List<String> screen) => [
          for (final line in screen)
            if (!line.contains(' Rect.fromLTRB(') ||
                line.startsWith(RegExp('PlayerPanel|AvatarDisc')))
              line,
        ];
        var withClusters = 0;
        for (final look in looks.where((look) => look != first)) {
          String called(String line) =>
              [
                (first.patronChoice.asked, look.patronChoice.asked),
                (first.patronChoice.button, look.patronChoice.button),
                (first.patronWord, look.patronWord),
                (
                  '${capitalised(first.patronWord)}: ',
                  '${capitalised(look.patronWord)}: ',
                ),
                for (final r in Resource.values)
                  (first.wordFor(r), look.wordFor(r)),
              ].fold(
                line == first.gameName ? look.gameName : line,
                (line, word) => line.replaceAll(word.$1, word.$2),
              );
          final screens = await screensOf(look);
          for (final MapEntry(:key, :value) in as_.entries) {
            final reason = '$key, in ${look.name}';
            if (look.statureOf(null) != null) {
              expect(
                besideTable(screens[key]!),
                besideTable(value).map(called),
                reason: reason,
              );
            } else {
              expect(screens[key], value.map(called), reason: reason);
            }
          }
          if (look.statureOf(null) != null) {
            withClusters++;
            expect(screens['the game'], isNot(as_['the game']));
          }
        }
        expect(withClusters, greaterThan(0));
        handle.dispose();
      });
    }
  });

  group('the lights in the tokens', () {
    /// How they go now, on the table.
    Pulse pulseNow(WidgetTester tester) =>
        Pulsing.maybeOf(tester.element(find.byType(Scaffold)))!.lights.pulse;

    /// Taps what is labelled [label] in the window. While the lights go up and
    /// down there is no waiting for everything to come to rest.
    Future<void> tapThere(WidgetTester tester, Pattern label) async {
      await tester.tap(over(label));
      await tester.pump();
    }

    testWidgets('go up and down in the way that is chosen from a list beside '
        'the looks, at once and for the next visit', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(
        tester,
        look: ultraviolet.id,
        savedGame: game(['Ann', 'Bob']),
      );
      await tester.pumpAndSettle();
      await tapLabel(tester, RegExp(r'^Supply: 4 white'));
      await holdCog(tester);
      expect(storage.entries.keys, isNot(contains('luminor.pulse')));

      var now = Pulse.steady;
      for (final pulse in [...Pulse.values.skip(1), Pulse.steady]) {
        await tapThere(tester, 'Lights: ${now.title}');
        // All the ways there are, and nothing of what the list lies over.
        expect(spoken(tester), [
          'Close list',
          for (final way in Pulse.values)
            'Lights: ${way.title}${way == now ? ', chosen' : ''}',
        ]);
        for (final way in Pulse.values) {
          final choice = over(
            'Lights: ${way.title}${way == now ? ', chosen' : ''}',
          ).last;
          expect(choice.hitTestable(), findsOneWidget);
        }

        await tester.tap(over('Lights: ${pulse.title}').last);
        await tester.pump();
        expect(pulseNow(tester), pulse);
        expect(storage.entries['luminor.pulse'], pulse.name);
        // The list is gone, and the looks are still there.
        expect(over('Close list'), findsNothing);
        expect(over('Lights: ${pulse.title}'), findsOneWidget);
        expect(over('Theme: ${ultraviolet.name}, chosen'), findsOneWidget);
        now = pulse;
      }

      await tapOver(tester, 'Back to game');
      expect(find.byType(LooksSheet), findsNothing);
      // Nothing has happened to the game.
      expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);
      expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('have a list that a tap beside it closes, and nothing else', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(
        tester,
        look: ultraviolet.id,
        savedGame: game(['Ann', 'Bob']),
      );
      await tester.pumpAndSettle();
      await holdCog(tester);
      final look = tester.getCenter(over('Theme: Homespun'));
      for (final beside in [
        // On the board, on the name of the window, and on one of the looks.
        const Offset(12, 200),
        tester.getCenter(find.text('Theme')),
        tester.getCenter(over('Theme: ${ultraviolet.name}, chosen')),
      ]) {
        await tapThere(tester, 'Lights: Steady');
        expect(over('Close list'), findsOneWidget);
        await tester.tapAt(beside);
        await tester.pumpAndSettle();
        expect(over('Close list'), findsNothing);
        expect(find.byType(LooksSheet), findsOneWidget);
        expect(over('Theme: ${ultraviolet.name}, chosen'), findsOneWidget);
      }
      expect(pulseNow(tester), Pulse.steady);
      expect(storage.entries.keys, ['luminor.game']);
      // The looks can be tapped again.
      await tester.tapAt(look);
      await tester.pumpAndSettle();
      expect(over('Theme: Homespun, chosen'), findsOneWidget);
      handle.dispose();
    });

    for (final size in const [Size(780, 360), Size(412, 915)]) {
      testWidgets('go as far down and up as the knobs of a slider say, at once '
          'and for the next visit: $size', (tester) async {
        final handle = tester.ensureSemantics();
        final storage = await pumpApp(
          tester,
          size: size,
          look: ultraviolet.id,
          savedGame: game(['Ann', 'Bob']),
        );
        await tester.pumpAndSettle();
        await holdCog(tester);
        final low = over('Lights at their dimmest');
        final high = over('Lights at their brightest');
        Reach now() =>
            Pulsing.maybeOf(tester.element(find.byType(Scaffold)))!
                .lights
                .reach;
        expect(now(), reachAtFirst);
        expect(storage.entries.keys, isNot(contains('luminor.reach')));

        /// Drags from one place to another, as slowly as a finger does.
        Future<void> drag(Offset from, Offset to) async {
          final finger = await tester.startGesture(from);
          for (var i = 1; i <= 10; i++) {
            await finger.moveTo(Offset.lerp(from, to, i / 10)!);
            await tester.pump();
          }
          await finger.up();
          await tester.pumpAndSettle();
        }

        // From 0% to 100%, going by how far both knobs are apart.
        final whole =
            (tester.getCenter(high) - tester.getCenter(low)) *
            (100 / (reachAtFirst.most - reachAtFirst.least));
        await drag(tester.getCenter(low), tester.getCenter(low) - whole * 0.3);
        expect(now(), (least: 20, most: 80));
        await drag(
          tester.getCenter(high),
          tester.getCenter(high) - whole * 0.25,
        );
        expect(now(), (least: 20, most: 55));
        expect(storage.entries['luminor.reach'], '[20,55]');
        // Neither goes past the other, and from there each goes its own way.
        await drag(tester.getCenter(low), tester.getCenter(low) + whole * 1.5);
        expect(now(), (least: 55, most: 55));
        await drag(tester.getCenter(low), tester.getCenter(low) - whole * 1.5);
        expect(now(), (least: 0, most: 55));
        // A tap brings the nearer one there.
        await tester.tapAt(tester.getCenter(high) + whole * 0.35);
        await tester.pumpAndSettle();
        expect(now(), (least: 0, most: 90));

        // Another way for them to go leaves that as it is.
        await tapThere(tester, 'Lights: Steady');
        await tester.tap(over('Lights: Together').last);
        await tester.pump();
        expect(now(), (least: 0, most: 90));
        await tapThere(tester, 'Lights: Together');
        await tester.tap(over('Lights: Steady').last);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(await opened(storage));
        await tester.pumpAndSettle();
        expect(now(), (least: 0, most: 90));
        handle.dispose();
      });
    }

    for (final size in const [
      Size(780, 360),
      Size(412, 915),
      Size(1024, 768),
      Size(768, 1024),
    ]) {
      testWidgets('flicker as quickly as a slider says that is there while '
          'they do, at once and for the next visit: $size', (tester) async {
        final handle = tester.ensureSemantics();
        final storage = await pumpApp(
          tester,
          size: size,
          look: ultraviolet.id,
          savedGame: game(['Ann', 'Bob']),
        );
        await tester.pumpAndSettle();
        await holdCog(tester);
        final knob = over('Flicker');
        int now() =>
            Pulsing.maybeOf(tester.element(find.byType(Scaffold)))!
                .lights
                .flicker;
        String said() => tester.getSemantics(knob).value;
        Future<void> choose(Pulse from, Pulse to) async {
          await tapThere(tester, 'Lights: ${from.title}');
          await tester.tap(over('Lights: ${to.title}').last);
          await tester.pump();
        }

        expect(knob, findsNothing);
        await choose(Pulse.steady, Pulse.flickering);
        expect(knob.hitTestable(), findsOneWidget);
        expect(now(), flickerAtFirst);
        expect(said(), '1.7 Hz');
        expect(find.text('1.7 Hz'), findsOneWidget);
        expect(storage.entries.keys, isNot(contains('luminor.flicker')));

        // All the looks can still be chosen, and are large enough to be told
        // apart. Nothing moves when it is one that has no lights.
        List<Rect> samples() => [
          for (final look in looks)
            tester.getRect(over(RegExp('^Theme: ${look.name}')).hitTestable()),
        ];
        final before = samples();
        for (final sample in before) {
          expect(sample.height, greaterThan(50));
          expect(sample.overlaps(tester.getRect(knob)), isFalse);
        }
        await tapThere(tester, 'Theme: Prototype');
        expect(knob, findsNothing);
        expect(samples(), before);
        await tapThere(tester, 'Theme: ${ultraviolet.name}');
        expect(knob, findsOneWidget);

        // It follows the finger, and is at its end when that goes beyond.
        final from = tester.getCenter(knob);
        final finger = await tester.startGesture(from);
        await finger.moveBy(const Offset(-30, 0));
        await tester.pump();
        expect(now(), inExclusiveRange(slowestFlicker, flickerAtFirst));
        await finger.moveTo(Offset(0, from.dy));
        await tester.pump();
        expect(now(), slowestFlicker);
        expect(said(), '0.5 Hz');
        final start = tester.getCenter(knob);
        await finger.moveTo(Offset(size.width, from.dy));
        await tester.pump();
        expect(now(), quickestFlicker);
        expect(said(), '5.0 Hz');
        final end = tester.getCenter(knob);
        await finger.up();
        await tester.pump();
        expect(storage.entries['luminor.flicker'], '50');

        // A tap brings it there, and it can be moved by steps as well.
        await tester.tapAt(Offset.lerp(start, end, 2 / 3)!);
        await tester.pump();
        expect(now(), 35);
        tester.semantics.decrease(find.semantics.byLabel('Flicker'));
        await tester.pump();
        expect(now(), 34);
        expect(said(), '3.4 Hz');

        // It is left as it is while they go another way, and until the next
        // visit.
        await choose(Pulse.flickering, Pulse.together);
        expect(knob, findsNothing);
        await choose(Pulse.together, Pulse.flickering);
        expect(said(), '3.4 Hz');
        await choose(Pulse.flickering, Pulse.steady);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(await opened(storage));
        await tester.pumpAndSettle();
        expect(now(), 34);
        handle.dispose();
      });
    }

    testWidgets('cannot be chosen for a look that has none', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: game(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      await holdCog(tester);
      final lit = <String>[];
      for (final look in [...looks.skip(1), looks.first]) {
        await tapOver(tester, 'Theme: ${look.name}');
        expect(canTap(tester, 'Lights: Steady'), look.hasLights);
        expect(canTap(tester, 'Lights on the cards too'), look.hasLights);
        if (look.hasLights) lit.add(look.name);
      }
      expect(lit, ['Ultraviolet', 'Starlight']);
      handle.dispose();
    });

    testWidgets('go up and down in every token that can be seen, and nothing '
        'else is drawn again for that', (tester) async {
      final lit = LitLook();
      looks.add(lit);
      addTearDown(() => looks.remove(lit));
      final playing = game(
        ['Ann', 'Bob'],
        (state) => state.copyWith(
          supply: state.supply - Tokens(Counts([0, 4, 0, 0, 0])),
        ),
      );
      await pumpApp(
        tester,
        look: 'lit',
        pulse: Pulse.together,
        savedGame: playing,
      );
      Future<void> wait(int seconds) async {
        for (var i = 0; i < seconds * 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      // The market is dealt first.
      await wait(6);
      expect(lit.cards, greaterThan(0));
      lit.forget();
      await wait(10);
      expect(lit.cards, 0);
      // There are none of the blue ones.
      final kinds = {null, ...Resource.values}..remove(Resource.blue);
      expect(lit.onTable.keys, unorderedEquals(kinds));
      for (final kind in kinds) {
        final strengths = lit.onTable[kind]!;
        // Once at a time: those under another in a pile are left as they are.
        expect(strengths.length, inInclusiveRange(10 * 5, 10 * 20));
        expect(strengths.reduce(min), closeTo(reachAtFirst.least / 100, 0.02));
        expect(strengths.reduce(max), closeTo(reachAtFirst.most / 100, 0.02));
        expect(lit.inTokens[kind], strengths);
      }

      // Nobody sees them while the page is behind another.
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      lit.forget();
      await wait(5);
      expect(lit.onTable, isEmpty);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await wait(5);
      expect(lit.onTable.keys, unorderedEquals(kinds));
    });

    testWidgets('go up and down on the cards as well if they are to, at once '
        'and for the next visit, and nothing else on those does', (
      tester,
    ) async {
      final lit = LitLook();
      looks.add(lit);
      addTearDown(() => looks.remove(lit));
      final handle = tester.ensureSemantics();
      final playing = game(['Ann', 'Bob']);
      final storage = await pumpApp(tester, look: 'lit', savedGame: playing);
      storage.entries['luminor.look'] = 'lit';
      storage.entries['luminor.game'] = saveGame(rules, playing);
      await tester.pumpAndSettle();
      expect(lit.onCards, isEmpty);
      await holdCog(tester);
      await tapThere(tester, 'Lights on the cards too');
      expect(storage.entries['luminor.cardLights'], 'true');
      expect(over('Lights on the cards too, chosen'), findsOneWidget);
      expect(lit.onCards, isNotEmpty);
      expect(lit.onCards.toSet(), {reachAtFirst.most / 100});

      // Each does so at a time of its own, and only they are drawn again.
      await tester.pumpWidget(const SizedBox());
      storage.entries['luminor.pulse'] = Pulse.oneByOne.name;
      await tester.pumpWidget(await opened(storage));
      Future<void> wait(int seconds) async {
        for (var i = 0; i < seconds * 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await wait(6);
      lit.forget();
      await wait(10);
      expect(lit.cards, 0);
      const cards = tierCount * marketSize;
      expect(lit.onCards.length, greaterThan(10 * 5 * cards));
      expect(lit.onCards.length % cards, 0);
      final least = reachAtFirst.least / 100, most = reachAtFirst.most / 100;
      expect(lit.onCards.reduce(min), closeTo(least, 0.02));
      expect(lit.onCards.reduce(max), closeTo(most, 0.03));
      for (var i = 0; i < lit.onCards.length; i += cards) {
        final now = lit.onCards.sublist(i, i + cards)..sort();
        // One is up, and those before and after it are on their way.
        expect(now.last, greaterThan(least + (most - least) * 0.6));
        expect(now[cards - 4], closeTo(least, 0.01));
      }

      await tester.pumpWidget(const SizedBox());
      storage.entries['luminor.pulse'] = Pulse.steady.name;
      await tester.pumpWidget(await opened(storage));
      await tester.pumpAndSettle();
      await holdCog(tester);
      await tapThere(tester, 'Lights on the cards too, chosen');
      expect(storage.entries['luminor.cardLights'], 'false');
      lit.forget();
      await tapOver(tester, 'Back to game');
      expect(lit.onCards, isEmpty);
      handle.dispose();
    });

    testWidgets(
      'are steady at 80% until something else is chosen, and those on '
      'the cards stay as they are',
      (tester) async {
        await pumpApp(tester, pulse: null, savedGame: game(['Ann', 'Bob']));
        // It would wait in vain if any of them went up and down.
        await tester.pumpAndSettle();
        expect(pulseNow(tester), Pulse.steady);
        final lights = Pulsing.maybeOf(tester.element(find.byType(Scaffold)))!
            .lights;
        expect(lights.strengthOf(wildKind), 0.8);
        expect(lights.cards, isFalse);
      },
    );

    testWidgets('go as they were left when the page is opened again', (
      tester,
    ) async {
      final storage = MemoryStorage({'luminor.pulse': 'drifting'});
      await pumpTab(tester, lock: const NoGameLock(), storage: storage);
      expect(pulseNow(tester), Pulse.drifting);

      // One that there is no longer is as good as none.
      await tester.pumpWidget(const SizedBox());
      await pumpTab(
        tester,
        lock: const NoGameLock(),
        storage: MemoryStorage({'luminor.pulse': 'disco'}),
      );
      expect(pulseNow(tester), Pulse.atFirst);
    });
  });

  group('the final round', () {
    const news = 'Final round';

    /// A game in which player number [index], who is to move, has 14 points,
    /// and cards enough to buy anything in the market for nothing. The
    /// others have the patrons between them. Ann went first.
    GameState nearTheEnd(List<String> names, {int index = 0}) {
      final start = game(names);
      final cards = <int>[];
      var points = 0;
      for (final id in start.decks.reversed.expand((deck) => deck)) {
        final worth = rules.data.card(id).points;
        if (worth > 0 && points + worth > 14) continue;
        cards.add(id);
        points += worth;
      }
      return start.copyWith(
        current: index,
        patrons: [],
        decks: [
          for (final deck in start.decks)
            [
              for (final id in deck)
                if (!cards.contains(id)) id,
            ],
        ],
        players: [
          for (final (i, player) in start.players.indexed)
            i == index
                ? player.copyWith(cards: cards)
                : player.copyWith(
                    patrons: [
                      for (final (n, id) in start.patrons.indexed)
                        if ((index + 1 + n % (names.length - 1)) %
                                names.length ==
                            i)
                          id,
                    ],
                  ),
        ],
      );
    }

    /// Which players it says of that they have had their last turn.
    List<int> finished(WidgetTester tester) => [
      for (final (i, panel)
          in tester.widgetList<PlayerPanel>(find.byType(PlayerPanel)).indexed)
        if (find
            .descendant(
              of: find.byWidget(panel),
              matching: find.text('Finished'),
            )
            .evaluate()
            .isNotEmpty)
          i,
    ];

    /// Buys a card that takes the player past the target, and goes on for as
    /// long as that move is being carried out.
    Future<void> reachTheTarget(
      WidgetTester tester,
      String next, {
      Pattern? card,
    }) async {
      await tapLabel(tester, card ?? RegExp(r'^Market: tier 3 '));
      await tester.tap(labelled('Buy'));
      await tester.pump();
      for (var i = 0; i < 100; i++) {
        if (labelled(RegExp('^$next, to play:')).evaluate().isNotEmpty) break;
        // Nothing is said of it before the pieces are where they belong.
        expect(find.text(news), findsNothing);
        expect(finished(tester), isEmpty);
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(labelled(RegExp('^$next, to play:')), findsOneWidget);
    }

    testWidgets('is announced over the table for a moment, once the move that '
        'began it has been carried out', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: nearTheEnd(['Ann', 'Bob', 'Cat']));
      await tester.pumpAndSettle();
      expect(labelled(RegExp(r'^Ann, to play: 14 points')), findsOneWidget);
      await reachTheTarget(tester, 'Bob');
      expect(finished(tester), [0]);

      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(news), findsOneWidget);
      expect(spoken(tester), contains(news));
      expect(
        tester.getSemantics(labelled(news)).flagsCollection.isLiveRegion,
        isTrue,
      );
      // The words are large, and over the table: no hand is under them.
      final words = tester.getRect(labelled(news));
      expect(tester.getSize(find.text(news)).height, greaterThan(40));
      for (var i = 0; i < 3; i++) {
        expect(words.overlaps(panelOf(tester, i)), isFalse);
      }

      // Bob need not wait for them to go: a card is tapped through them.
      final under = labelled(RegExp(r'^Market: tier 2 ')).at(1);
      expect(words.contains(tester.getCenter(under)), isTrue);
      await tester.tapAt(tester.getCenter(under));
      await tester.pump(const Duration(milliseconds: 1000));
      expect(labelled(RegExp(r'^Staged: tier 2 ')), findsOneWidget);
      expect(find.text(news), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text(news), findsNothing);
      expect(spoken(tester), isNot(contains(news)));
      expect(finished(tester), [0]);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('is announced when the card that began it is paid for with '
        'tokens, whatever piles they go back to', (tester) async {
      final handle = tester.ensureSemantics();
      // Bob has fourteen points on cards that pay for nothing in one colour.
      // Every token of that colour is in somebody's hand, so that what he
      // pays goes back to a pile that was not there.
      final start = game(['Ann', 'Bob', 'Cat']);
      final wanted = rules.data.card(
        start.market[2].nonNulls.firstWhere(
          (id) => rules.data.card(id).cost.present.length > 1,
        ),
      );
      final colour = wanted.cost.present.first;
      final cards = <int>[];
      var points = 0;
      for (final id in start.decks.reversed.expand((deck) => deck)) {
        final card = rules.data.card(id);
        if (card.points == 0 || card.bonus == colour) continue;
        if (points + card.points > 14) continue;
        cards.add(id);
        points += card.points;
      }
      expect(points, 14);
      final paid = Tokens(
        Counts([
          for (final r in Resource.values)
            max(
              0,
              wanted.cost[r] -
                  cards.where((id) => rules.data.card(id).bonus == r).length,
            ),
        ]),
      );
      final rest = Tokens(
        Counts([
          for (final r in Resource.values)
            r == colour ? start.supply.colours[r] - paid.colours[r] : 0,
        ]),
      );
      await pumpApp(
        tester,
        savedGame: start.copyWith(
          current: 1,
          supply: start.supply - paid - rest,
          players: [
            start.players[0],
            start.players[1].copyWith(cards: cards, tokens: paid),
            start.players[2].copyWith(tokens: rest),
          ],
          decks: [
            for (final deck in start.decks)
              [
                for (final id in deck)
                  if (!cards.contains(id)) id,
              ],
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        labelled('Supply: 0 ${defaultLook.wordFor(colour)}'),
        findsOneWidget,
      );
      // Ann has had her last turn too, once Bob's has begun the final round.
      // Her hand does not say so before the card is his.
      await reachTheTarget(
        tester,
        'Cat',
        card: 'Market: ${describeCard(wanted)}',
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(news), findsOneWidget);
      expect(finished(tester), [0, 1]);
      handle.dispose();
    });

    testWidgets('stays announced when full screen is gone to meanwhile', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        immersive: FakeHandheld(),
        savedGame: nearTheEnd(['Ann', 'Bob', 'Cat']),
      );
      await tester.pumpAndSettle();
      await tapOver(tester, 'Continue');
      await reachTheTarget(tester, 'Bob');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(news), findsOneWidget);
      await tester.tap(labelled('Full screen'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(labelled('Full screen'), findsNothing);
      expect(find.text(news), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text(news), findsNothing);
      handle.dispose();
    });

    testWidgets('the hand of each player who has had their last turn says so, '
        'and the menu keeps its cog', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: nearTheEnd(['Ann', 'Bob', 'Cat']));
      await tester.pumpAndSettle();
      expect(finished(tester), isEmpty);
      final before = tester.getRect(find.byType(AvatarDisc).first);
      await reachTheTarget(tester, 'Bob');
      await tester.pumpAndSettle();
      expect(finished(tester), [0]);
      expect(labelled(RegExp(r'^Ann, finished: 1\d points')), findsOneWidget);
      expect(spoken(tester), contains('Menu'));
      expect(find.byIcon(Icons.settings), findsOneWidget);

      // It is over the foot of the avatar, which stays where it was, and goes on beside
      // that, but not as far as the points.
      final avatar = tester.getRect(find.byType(AvatarDisc).first);
      expect(avatar, before);
      final sign = tester.getRect(find.text('Finished'));
      expect(sign.left, greaterThan(avatar.left));
      expect(sign.top, greaterThan(avatar.center.dy));
      expect(sign.bottom, lessThan(avatar.bottom + 1));
      final points = tester.getRect(
        find.descendant(
          of: find.byType(PlayerPanel).first,
          matching: find.textContaining(RegExp(r'^1\d$')),
        ),
      );
      expect(sign.right, lessThan(points.left));

      // The next turn brings the next sign, and no second announcement.
      Future<void> takes() async {
        for (final name in ['white', 'green', 'red']) {
          await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
        }
        await tester.tap(labelled('Take'));
        for (var i = 0; i < 100; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          expect(find.text(news), findsNothing);
        }
        await tester.pumpAndSettle();
      }

      await takes();
      expect(finished(tester), [0, 1]);
      expect(labelled(RegExp(r'^Bob, finished: 6 points')), findsOneWidget);
      expect(labelled(RegExp(r'^Cat, to play: 6 points')), findsOneWidget);
      await takes();
      expect(find.text('Ann wins'), findsOneWidget);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('is not announced again to those who come back to it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(
        tester,
        savedGame: nearTheEnd(['Ann', 'Bob']),
      );
      await tester.pumpAndSettle();
      await reachTheTarget(tester, 'Bob');
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(await opened(storage));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text(news), findsNothing);
      }
      expect(finished(tester), [0]);
      expect(labelled(RegExp(r'^Ann, finished: ')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('is over when the move that began it is taken back, and is '
        'announced again when it begins again', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: nearTheEnd(['Ann', 'Bob']));
      await tester.pumpAndSettle();
      await reachTheTarget(tester, 'Bob');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(news), findsOneWidget);

      // Taken back while the words are still there, it takes them with it.
      await tester.tap(labelled('Menu'));
      await tester.pump();
      await tester.tap(labelled('Undo last move'));
      await tester.pump();
      expect(find.text(news), findsNothing);
      await tester.pumpAndSettle();
      expect(finished(tester), isEmpty);
      expect(labelled(RegExp(r'^Ann, to play: 14 points')), findsOneWidget);

      await reachTheTarget(tester, 'Bob');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(news), findsOneWidget);
      expect(finished(tester), [0]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('is not announced when the last in the turn order reaches the '
        'target, which ends the game', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, savedGame: nearTheEnd(['Ann', 'Bob'], index: 1));
      await tester.pumpAndSettle();
      await tapLabel(tester, RegExp(r'^Market: tier 3 '));
      await tester.tap(labelled('Buy'));
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.text(news), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.text('Bob wins'), findsOneWidget);
      handle.dispose();
    });

    for (final size in const [
      Size(640, 360),
      Size(780, 360),
      Size(1920, 1080),
      Size(412, 915),
    ]) {
      testWidgets('the announcement fits over the table: '
          '${size.width.round()}x${size.height.round()}', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpApp(
          tester,
          size: size,
          savedGame: nearTheEnd(['Ann', 'Bob', 'Cat', 'Dan']),
        );
        await tester.pumpAndSettle();
        await reachTheTarget(tester, 'Bob');
        await tester.pump(const Duration(milliseconds: 300));
        final table = tester.getRect(find.byType(FinalRoundNotice));
        final words = tester.getRect(labelled(news));
        expect(table.contains(words.topLeft), isTrue);
        expect(table.contains(words.bottomRight), isTrue);
        expect(words.center.dx, closeTo(table.center.dx, 0.5));
        expect(words.center.dy, closeTo(table.center.dy, 0.5));
        expect(words.width, greaterThan(table.width * 0.4));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }
  });

  group('taking the last move back', () {
    /// Ann takes a white, a green and a red token, and the turn passes.
    Future<void> annTakes(WidgetTester tester) async {
      for (final name in ['white', 'green', 'red']) {
        await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
      }
      await tapLabel(tester, 'Take');
      expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
    }

    testWidgets('the menu offers it once a move has been made, and then '
        'not again until another move is made', (tester) async {
      final handle = tester.ensureSemantics();
      final start = game(['Ann', 'Bob']);
      await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      await tapLabel(tester, 'Menu');
      expect(labelled('Undo last move'), findsOneWidget);
      expect(canTap(tester, 'Undo last move'), isFalse);
      await tapLabel(tester, 'Back to game');

      await annTakes(tester);
      await tapLabel(tester, 'Menu');
      expect(canTap(tester, 'Undo last move'), isTrue);
      await tapLabel(tester, 'Undo last move');
      // The menu goes, and the game is as it was, with Ann to move again.
      expect(labelled('Back to game'), findsNothing);
      expect(labelled(RegExp(r'^Ann, to play: 0 points, 0 tokens')), findsOne);
      expect(labelled(RegExp(r'^Bob: 0 points, 0 tokens')), findsOne);
      for (final pile in ['white', 'green', 'red']) {
        expect(labelled('Supply: 4 $pile'), findsOneWidget);
      }

      await tapLabel(tester, 'Menu');
      expect(canTap(tester, 'Undo last move'), isFalse);
      await tapLabel(tester, 'Back to game');
      await annTakes(tester);
      await tapLabel(tester, 'Menu');
      expect(canTap(tester, 'Undo last move'), isTrue);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('what it takes back to is kept with the game, and comes back '
        'with it', (tester) async {
      final handle = tester.ensureSemantics();
      final start = game(['Ann', 'Bob']);
      final storage = await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      expect(restoreGame(rules, storage.entries['luminor.game'])!.before, null);

      await annTakes(tester);
      final kept = restoreGame(rules, storage.entries['luminor.game'])!;
      expect(kept.state.current, 1);
      expect(jsonEncode(kept.before!.toJson()), jsonEncode(start.toJson()));
      final again = await opened(storage);
      expect(again.last.game!.before, isNotNull);

      // Once taken back, there is nothing more to take back, after a
      // reload as before it.
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'Undo last move');
      final after = restoreGame(rules, storage.entries['luminor.game'])!;
      expect(jsonEncode(after.state.toJson()), jsonEncode(start.toJson()));
      expect(after.before, isNull);
      handle.dispose();
    });

    testWidgets('a game come back to can have its last move taken back', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final start = game(['Ann', 'Bob']);
      final left = rules.apply(start, TakeTokens(Counts([1, 0, 1, 1, 0])));
      await pumpApp(tester, savedGame: left, before: start);
      await tester.pumpAndSettle();
      expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'Undo last move');
      expect(labelled(RegExp(r'^Ann, to play: 0 points, 0 tokens')), findsOne);
      handle.dispose();
    });
  });

  testWidgets('a phone or tablet is first invited to go full screen', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final device = FakeHandheld();
    await pumpApp(tester, immersive: device);
    expect(title, findsWidgets);
    expect(labelled('Full screen'), findsOneWidget);
    expect(labelled('Continue'), findsOneWidget);
    // Nothing of the page behind it can be reached yet.
    expect(labelled('Start game'), findsNothing);

    await tapOver(tester, 'Full screen');
    expect(device.entered, 1);
    expect(labelled('Full screen'), findsNothing);
    expect(labelled('Continue'), findsNothing);
    expect(labelled('Start game'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the invitation can be turned down: the game goes on in the '
      'browser window', (tester) async {
    final handle = tester.ensureSemantics();
    final device = FakeHandheld();
    await pumpApp(tester, immersive: device);
    expect(labelled('Full screen'), findsOneWidget);

    await tapLabel(tester, 'Continue');
    expect(device.entered, 0);
    expect(labelled('Continue'), findsNothing);
    expect(labelled('Start game'), findsOneWidget);
    // Full screen is still to be had, from the corner of each screen.
    expect(spoken(tester), contains('Full screen'));
    await tapLabel(tester, 'Start game');
    await tapLabel(tester, 'Full screen');
    expect(device.entered, 1);
    handle.dispose();
  });

  group('the invitation to full screen', () {
    /// Whether the invitation is up, going by the way past it: nothing else
    /// has that.
    void expectInvitation(bool up) {
      expect(labelled('Continue'), up ? findsOneWidget : findsNothing);
    }

    testWidgets('comes back when full screen is left, over the game as it '
        'is, and goes when full screen is entered again', (tester) async {
      final handle = tester.ensureSemantics();
      final device = FakeHandheld();
      await pumpApp(tester, immersive: device, savedGame: game(['Ann', 'Bob']));
      await tapOver(tester, 'Full screen');
      expectInvitation(false);
      // Part of a move is put together.
      await tapLabel(tester, RegExp(r'^Supply: 4 white'));
      expect(labelled('Staged: white token'), findsOneWidget);
      final pile = tester.getCenter(labelled(RegExp(r'^Supply: 4 green')));

      device.leave();
      await tester.pumpAndSettle();
      expectInvitation(true);
      // The game is under it, and none of it can be reached: not by a
      // screen reader, and not by a tap where a pile of the supply is.
      expect(spoken(tester), ['Plunder', 'Full screen', 'Continue']);
      await tester.tapAt(pile);
      await tester.pumpAndSettle();
      expectInvitation(true);

      await tapOver(tester, 'Full screen');
      expect(device.entered, 2);
      expectInvitation(false);
      // The game is as it was, with what was staged and no more.
      expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);
      expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
      expect(labelled('Staged: white token'), findsOneWidget);

      // And so every time, for as long as it has not been turned down.
      device.leave();
      await tester.pumpAndSettle();
      expectInvitation(true);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('comes back over the set-up screen too, which keeps what '
        'was being set up', (tester) async {
      final handle = tester.ensureSemantics();
      final device = FakeHandheld();
      await pumpApp(tester, immersive: device, names: ['Ann', 'Bob']);
      await tapOver(tester, 'Full screen');
      await tapLabel(tester, '3 players');
      await tapLabel(tester, 'Player 2 goes first');

      device.leave();
      await tester.pumpAndSettle();
      expectInvitation(true);
      expect(spoken(tester), ['Plunder', 'Full screen', 'Continue']);

      await tapOver(tester, 'Full screen');
      expectInvitation(false);
      expect(labelled('Player 2 goes first, chosen'), findsOneWidget);
      expect(find.byType(TextField).hitTestable(), findsNWidgets(3));
      handle.dispose();
    });

    testWidgets('is ended only by turning it down: after that, full screen '
        'can be entered and left and it does not come back', (tester) async {
      final handle = tester.ensureSemantics();
      final device = FakeHandheld();
      await pumpApp(tester, immersive: device, savedGame: game(['Ann', 'Bob']));
      // Going full screen did not end it.
      await tapOver(tester, 'Full screen');
      device.leave();
      await tester.pumpAndSettle();
      expectInvitation(true);

      await tapLabel(tester, 'Continue');
      expectInvitation(false);
      expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);

      // Full screen from the corner of the screen, and out of it again.
      await tapLabel(tester, 'Full screen');
      expect(device.entered, 2);
      device.leave();
      await tester.pumpAndSettle();
      expectInvitation(false);
      expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);

      // Nor when another game is set up and started.
      await tapLabel(tester, 'Menu');
      await tapLabel(tester, 'New game');
      await tapLabel(tester, 'Abandon game');
      expectInvitation(false);
      await tapLabel(tester, 'Start game');
      expectInvitation(false);
      expect(labelled(RegExp(r', to play:')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('being turned down is for the page as long as it is open, '
        'and is not kept: opened again, it asks again', (tester) async {
      final handle = tester.ensureSemantics();
      final storage = await pumpApp(
        tester,
        immersive: FakeHandheld(),
        savedGame: game(['Ann', 'Bob']),
      );
      await tapLabel(tester, 'Continue');
      expectInvitation(false);
      await tapLabel(tester, RegExp(r'^Supply: 4 white'));
      await tapLabel(tester, RegExp(r'^Supply: 4 green'));
      await tapLabel(tester, RegExp(r'^Supply: 4 red'));
      await tapLabel(tester, 'Take');
      // Nothing is kept but the game.
      expect(storage.entries.keys, ['luminor.game']);

      // The page is closed and opened again.
      await tester.pumpWidget(const SizedBox());
      await pumpTab(
        tester,
        lock: const NoGameLock(),
        storage: storage,
        immersive: FakeHandheld(),
      );
      expectInvitation(true);
      await tapLabel(tester, 'Continue');
      expect(labelled(RegExp(r'^Bob, to play:')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('is not made to a computer, whatever becomes of full '
        'screen there', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      expectInvitation(false);
      expect(labelled('Start game'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the way past is a button like the one for full screen, but '
        'not filled in', (tester) async {
      final handle = tester.ensureSemantics();
      BoardButton button(String label) => tester.widget<BoardButton>(
        find.ancestor(of: find.text(label), matching: find.byType(BoardButton)),
      );
      await pumpApp(tester, immersive: FakeHandheld());
      final accept = tester.getRect(over('Full screen'));
      final decline = tester.getRect(over('Continue'));
      // The same size, one squarely under the other.
      expect(decline.width, closeTo(accept.width, 0.01));
      expect(decline.height, closeTo(accept.height, 0.01));
      expect(decline.left, closeTo(accept.left, 0.01));
      expect(decline.top, greaterThan(accept.bottom));
      expect(button('Full screen').strong, isTrue);
      expect(button('Continue').strong, isFalse);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('offers the Android app where there is a use for it: that is '
        'downloaded, and nothing else happens', (tester) async {
      final handle = tester.ensureSemantics();
      final device = FakeHandheld();
      final app = FakeAndroidApp();
      final storage = await pumpApp(tester, immersive: device, androidApp: app);
      expect(spoken(tester), [
        'Plunder',
        'Full screen',
        'Continue',
        'Install app',
      ]);

      await tapLabel(tester, 'Install app');
      expect(app.downloads, 1);
      // The invitation is still there, to go on from while that comes.
      expectInvitation(true);
      expect(device.entered, 0);
      expect(storage.entries, isEmpty);
      // It can be asked for again, should it have failed.
      await tapLabel(tester, 'Install app');
      expect(app.downloads, 2);

      // Past the invitation there is nothing of it.
      await tapLabel(tester, 'Continue');
      expectInvitation(false);
      expect(labelled('Install app'), findsNothing);
      expect(labelled('Start game'), findsOneWidget);
      expect(app.downloads, 2);
      handle.dispose();
    });

    testWidgets('offers it again when full screen is left, over a game too', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final device = FakeHandheld();
      final app = FakeAndroidApp();
      await pumpApp(
        tester,
        immersive: device,
        androidApp: app,
        savedGame: game(['Ann', 'Bob']),
      );
      await tapOver(tester, 'Full screen');
      expect(labelled('Install app'), findsNothing);
      device.leave();
      await tester.pumpAndSettle();
      await tapLabel(tester, 'Install app');
      expect(app.downloads, 1);
      await tapLabel(tester, 'Continue');
      expect(labelled(RegExp(r'^Ann, to play:')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('has the button for the Android app under the others, of '
        'their size, as far apart as they are and not filled in', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        immersive: FakeHandheld(),
        androidApp: FakeAndroidApp(),
      );
      final accept = tester.getRect(over('Full screen'));
      final decline = tester.getRect(over('Continue'));
      final app = tester.getRect(over('Install app'));
      expect(app.width, closeTo(decline.width, 0.01));
      expect(app.height, closeTo(decline.height, 0.01));
      expect(app.left, closeTo(decline.left, 0.01));
      expect(
        app.top - decline.bottom,
        closeTo(decline.top - accept.bottom, 0.01),
      );
      final button = tester.widget<BoardButton>(
        find.ancestor(
          of: find.text('Install app'),
          matching: find.byType(BoardButton),
        ),
      );
      expect(button.strong, isFalse);
      handle.dispose();
    });

    testWidgets('a page that makes no invitation offers no app either', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      // One is full screen already, and the other is a computer.
      for (final device in [FakeHandheld()..isActive = true, FakeComputer()]) {
        await tester.pumpWidget(const SizedBox());
        await pumpApp(tester, immersive: device, androidApp: FakeAndroidApp());
        expectInvitation(false);
        expect(labelled('Install app'), findsNothing);
        expect(labelled('Start game'), findsOneWidget);
      }
      handle.dispose();
    });

    for (final size in const [
      Size(640, 360),
      Size(915, 412),
      Size(412, 915),
      Size(320, 568),
      Size(1280, 800),
    ]) {
      testWidgets('fits the screen: '
          '${size.width.round()}x${size.height.round()}', (tester) async {
        final handle = tester.ensureSemantics();
        final screen = Offset.zero & size;
        for (final app in [const NoAndroidApp(), FakeAndroidApp()]) {
          await tester.pumpWidget(const SizedBox());
          await pumpApp(
            tester,
            size: size,
            immersive: FakeHandheld(),
            androidApp: app,
          );
          for (final label in [
            'Full screen',
            'Continue',
            if (app.isOffered) 'Install app',
          ]) {
            final at = tester.getRect(labelled(label));
            expect(screen.contains(at.topLeft), isTrue);
            expect(screen.contains(at.bottomRight), isTrue);
            // And is large enough for a finger.
            expect(at.height, greaterThan(32), reason: label);
          }
        }
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }
  });

  testWidgets('a device that is already full screen skips the invitation', (
    tester,
  ) async {
    await pumpApp(tester, immersive: FakeHandheld()..isActive = true);
    expect(find.text('Full screen'), findsNothing);
    expect(find.text('Continue'), findsNothing);
    expect(title, findsOneWidget);
  });

  testWidgets('a phone held upright is not asked to turn it: past the '
      'invitation the game is laid out upright', (tester) async {
    final handle = tester.ensureSemantics();
    final device = FakeHandheld();
    await pumpApp(tester, size: const Size(412, 915), immersive: device);

    // The invitation is the same as on its side, with nothing about turning.
    expect(spoken(tester), ['Plunder', 'Full screen', 'Continue']);
    await tapLabel(tester, 'Continue');
    // One tap, and nothing more is asked.
    expect(labelled('Continue'), findsNothing);
    expect(find.textContaining('Turn'), findsNothing);
    expect(labelled('Start game'), findsOneWidget);

    await tapLabel(tester, 'Start game');
    expect(labelled('Continue'), findsNothing);
    expect(labelled(RegExp(r', to play:')), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('nor is it asked to turn once it is full screen, however it '
      'is held', (tester) async {
    final handle = tester.ensureSemantics();
    final device = FakeHandheld();
    await pumpApp(tester, size: const Size(412, 915), immersive: device);
    await tapOver(tester, 'Full screen');
    expect(device.entered, 1);
    // Where the browser can, full screen locks the screen on its side. Here
    // the window stays upright, and the page is laid out for that.
    expect(labelled('Continue'), findsNothing);
    expect(find.textContaining('Turn'), findsNothing);
    expect(labelled('Start game'), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a phone that cannot go full screen is asked nothing at all, '
      'upright or on its side', (tester) async {
    final handle = tester.ensureSemantics();
    for (final size in const [Size(412, 915), Size(915, 412)]) {
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        size: size,
        immersive: NoImmersive(isHandheld: true),
      );
      await tester.pumpAndSettle();
      expect(labelled('Continue'), findsNothing);
      expect(find.textContaining('Turn'), findsNothing);
      expect(labelled('Start game'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('the table is seen in perspective: the far row of the market '
      'is drawn smaller than the near row, and things are tapped where they '
      'are seen', (tester) async {
    final handle = tester.ensureSemantics();
    final start = withTokens(
      game(['Ann', 'Bob']),
      const Tokens(Counts.zero, 1),
    );
    await pumpApp(tester, savedGame: start);
    await tester.pumpAndSettle();

    Finder slot(int tier, int slot) => labelled(
      'Market: ${describeCard(rules.data.card(start.market[tier - 1][slot]!))}',
    );
    double farEdge(Finder f) =>
        tester.getTopRight(f).dx - tester.getTopLeft(f).dx;
    double nearEdge(Finder f) =>
        tester.getBottomRight(f).dx - tester.getBottomLeft(f).dx;

    // A card further off is smaller, and its own far end is narrower than
    // its near end.
    expect(nearEdge(slot(3, 1)), lessThan(nearEdge(slot(1, 1)) * 0.97));
    expect(farEdge(slot(1, 1)), lessThan(nearEdge(slot(1, 1))));
    // The columns draw together: the far row is nearer the middle.
    expect(
      tester.getCenter(slot(3, 3)).dx - tester.getCenter(slot(3, 0)).dx,
      lessThan(
        tester.getCenter(slot(1, 3)).dx - tester.getCenter(slot(1, 0)).dx,
      ),
    );

    // Each card is drawn where its place to tap is.
    final drawn = [
      for (final element in find.byType(CardPiece).evaluate())
        tester.getCenter(find.byElementPredicate((e) => e == element)),
    ];
    for (var tier = 1; tier <= 3; tier++) {
      for (var i = 0; i < 4; i++) {
        final at = tester.getCenter(slot(tier, i));
        expect(
          drawn.any((centre) => (centre - at).distance < 3),
          isTrue,
          reason: 'no card is drawn at $at, in tier $tier',
        );
      }
    }

    // Far and near, a tap finds its card.
    final far = rules.data.card(start.market[2][3]!);
    final near = rules.data.card(start.market[0][0]!);
    await tapLabel(tester, 'Market: ${describeCard(far)}');
    expect(labelled('Staged: ${describeCard(far)}'), findsOneWidget);
    await tapLabel(tester, 'Cancel move');
    await tapLabel(tester, 'Market: ${describeCard(near)}');
    final staged = labelled('Staged: ${describeCard(near)}');
    expect(staged, findsOneWidget);
    // The hands are not on the table: their panels are flat on the screen.
    final panel = labelled(RegExp(r'^Ann, to play:'));
    expect(farEdge(panel), closeTo(nearEdge(panel), 0.001));
    // Nor is the staging area. It is under the hands, clear of the table,
    // and the card staged there has been turned up to face the viewer: it
    // is drawn where its place to tap is, as large, and square to the
    // screen.
    expect(farEdge(staged), closeTo(nearEdge(staged), 0.001));
    final spot = tester.getRect(staged);
    expect(spot.top, greaterThan(panelOf(tester, 1).bottom));
    for (var tier = 1; tier <= 3; tier++) {
      for (var i = tier == 1 ? 1 : 0; i < 4; i++) {
        expect(spot.right, lessThan(tester.getTopLeft(slot(tier, i)).dx));
      }
    }
    final piece = find.byWidgetPredicate(
      (widget) => widget is CardPiece && widget.card?.id == near.id,
    );
    expect(piece, findsOneWidget);
    expect(farEdge(piece), closeTo(nearEdge(piece), 0.01));
    expect(tester.getTopLeft(piece).dx, closeTo(spot.left, 0.5));
    expect(tester.getTopLeft(piece).dy, closeTo(spot.top, 0.5));
    expect(tester.getBottomRight(piece).dx, closeTo(spot.right, 0.5));
    expect(tester.getBottomRight(piece).dy, closeTo(spot.bottom, 0.5));
    handle.dispose();
  });

  group('pieces travel', () {
    /// Taps without waiting: one frame, in which nothing has moved yet.
    Future<void> tapOnly(WidgetTester tester, Pattern label) async {
      await tester.tap(labelled(label).first);
      await tester.pump();
    }

    List<Offset> tokensOnTable(WidgetTester tester) => [
      for (final element in find.byType(TokenPiece).evaluate())
        tester.getCenter(find.byElementPredicate((e) => e == element)),
    ];

    testWidgets('the market of a new game is dealt from the decks', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, names: ['Ann', 'Bob']);
      await tapOnly(tester, 'Start game');

      // Dealing has not begun: every card is still face down on its deck.
      expect(find.byType(CardFace), findsNothing);
      expect(find.byType(CardPiece), findsNWidgets(12));
      expect(labelled(RegExp(r'^Market: ')), findsNWidgets(12));

      await tester.pump(Motion.dealDelay + Motion.dealFlight);
      final dealt = find.byType(CardFace).evaluate().length;
      expect(dealt, inInclusiveRange(1, 11));

      await tester.pumpAndSettle();
      expect(find.byType(CardFace), findsNWidgets(12));
      handle.dispose();
    });

    testWidgets('a tapped token crosses from its pile to the staging area', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        savedGame: withTokens(
          game(['Ann', 'Bob']),
          const Tokens(Counts.zero, 1),
        ),
      );
      await tester.pumpAndSettle();
      final pile = tester.getRect(labelled('Supply: 4 white'));
      final before = tokensOnTable(tester);
      expect(before, hasLength(24));

      await tapOnly(tester, 'Supply: 4 white');
      // It is staged at once as far as the game goes, and can be put back.
      expect(labelled('Staged: white token'), findsOneWidget);
      // The staging area is off the table, on the side her hand is on.
      final spot = tester.getRect(labelled('Staged: white token'));
      expect(spot.right, lessThan(pile.left));

      await tester.pump(Motion.nearFlight * (Motion.staging / 2));
      final midway = tokensOnTable(tester);
      expect(midway, hasLength(24));
      final moved = [
        for (final token in midway)
          if (!before.contains(token)) token,
      ];
      expect(moved, hasLength(1));
      expect(moved.single.dx, greaterThan(spot.center.dx));
      expect(moved.single.dx, lessThan(pile.center.dx));

      // It comes from across the table, and is not there as soon as one from
      // near by would be.
      await tester.pump(Motion.nearFlight * (Motion.staging / 2));
      final nearly = tokensOnTable(tester);

      await tester.pumpAndSettle();
      final landed = [
        for (final token in tokensOnTable(tester))
          if (!before.contains(token)) token,
      ];
      expect(landed, hasLength(1));
      expect(spot.contains(landed.single), isTrue);
      expect(nearly, isNot(contains(landed.single)));
      handle.dispose();
    });

    testWidgets('a hand counts a token when it lands, and the mark passes '
        'on when the move has been carried out', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        savedGame: withTokens(
          game(['Ann', 'Bob']),
          const Tokens(Counts.zero, 1),
        ),
      );
      await tester.pumpAndSettle();
      for (final name in ['white', 'green', 'red']) {
        await tapLabel(tester, RegExp('^Supply: 4 $name'));
      }
      expect(tokensIn(tester, 0), 1);

      await tapOnly(tester, 'Take');
      // The game has moved on, but on the table the tokens have not left
      // the staging area: Ann is still marked, and her panel shows what
      // she held.
      expect(
        labelled(RegExp(r'^Ann, to play: 0 points, 4 tokens')),
        findsOneWidget,
      );
      expect(labelled(RegExp(r'^Bob, to play')), findsNothing);
      expect(tokensIn(tester, 0), 1);

      // The first has landed, the last has not.
      await tester.pump(Motion.nearFlight + Motion.tokenStagger * 1.5);
      await tester.pump();
      expect(tokensIn(tester, 0), 2);
      expect(labelled(RegExp(r'^Ann, to play')), findsOneWidget);

      await tester.pumpAndSettle();
      expect(tokensIn(tester, 0), 4);
      expect(labelled(RegExp(r'^Bob, to play')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a sheet waits until the move has been carried out', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      // Ann has the bonuses for two patrons, whatever she does.
      final [first, second] = [rules.data.patrons[0], rules.data.patrons[5]];
      final start = game(['Ann', 'Bob'], (state) {
        final cards = [
          for (final r in Resource.values)
            ...cardsOf(r, max(first.requirement[r], second.requirement[r])),
        ];
        return state
            .copyWith(patrons: [first.id, second.id])
            .withCurrentPlayer(state.currentPlayer.copyWith(cards: cards));
      });
      await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      for (final name in ['white', 'blue', black]) {
        await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
      }

      await tapOnly(tester, 'Take');
      // She is to choose one, but not before the three tokens she took have
      // reached her.
      expect(labelled(RegExp('^Choose pirate')), findsNothing);
      await tester.pump(Motion.nearFlight ~/ 2);
      expect(labelled(RegExp('^Choose pirate')), findsNothing);
      await tester.pumpAndSettle();
      expect(labelled(RegExp('^Choose pirate')), findsNWidgets(2));
      handle.dispose();
    });

    testWidgets('tokens to give back are asked for at once, before anything '
        'moves', (tester) async {
      final handle = tester.ensureSemantics();
      final start = game([
        'Ann',
        'Bob',
      ], (state) => withTokens(state, Tokens(Counts([2, 2, 2, 1, 1]))));
      await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      for (final name in ['white', 'blue', black]) {
        await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
      }
      await tapOnly(tester, 'Take');
      expect(find.textContaining('tap 1 to give back'), findsOneWidget);
      expect(tokensIn(tester, 0), 8);
      await tapLabel(tester, 'Keeping: 3 blue');
      await tapOnly(tester, 'Give back');
      expect(tokensIn(tester, 0), 8);
      await tester.pumpAndSettle();
      expect(tokensIn(tester, 0), 10);
      handle.dispose();
    });

    testWidgets('a bought card goes to the hand and a new one is dealt in '
        'its place, turning over on the way', (tester) async {
      final handle = tester.ensureSemantics();
      late GameCard card;
      final start = game(['Ann', 'Bob'], (state) {
        card = rules.data.card(state.market[0][0]!);
        return withTokens(state, Tokens(card.cost));
      });
      final next = rules.data.card(start.decks[0].last);
      await pumpApp(tester, savedGame: start);
      await tester.pumpAndSettle();
      await tapLabel(tester, 'Market: ${describeCard(card)}');
      // The price is still in her hand.
      final price = card.cost.total;
      expect(tokensIn(tester, 0), price);
      expect(find.byType(TokenPiece), findsNWidgets(25 - price));
      expect(find.byType(CardFace), findsNWidgets(12));

      await tapOnly(tester, 'Buy');
      expect(labelled('Market: ${describeCard(next)}'), findsOneWidget);
      // It leaves her hand for the supply a token at a time, and her panel
      // counts each one until it sets off.
      expect(tokensIn(tester, 0), price - 1);
      // The new card lies face down on its deck until its turn comes.
      expect(find.byType(CardFace), findsNWidgets(12));
      await tester.pump(Motion.dealDelay + Motion.dealFlight ~/ 4);
      await tester.pump();
      expect(find.byType(CardFace), findsNWidgets(11));
      expect(find.byType(CardPiece), findsNWidgets(12));

      await tester.pumpAndSettle();
      expect(find.byType(CardFace), findsNWidgets(12));
      expect(labelled(RegExp(r'^Bob, to play')), findsOneWidget);
      // Everything she paid lies in the supply again.
      expect(tokensIn(tester, 0), 0);
      expect(find.byType(TokenPiece), findsNWidgets(25));
      handle.dispose();
    });
  });

  group('the button for full screen in the top right corner', () {
    /// Where the button with [icon] on it is drawn in the corner of the game.
    Rect drawn(WidgetTester tester, IconData icon) => tester.getRect(
      find.ancestor(of: find.byIcon(icon), matching: find.byType(Drawn)).first,
    );

    testWidgets('is on the set-up screen of a phone, beyond the button that '
        'starts a game, for as long as the page is not full screen', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final device = await pumpPhone(tester);
      final button = tester.getRect(labelled('Full screen'));
      final start = tester.getRect(labelled('Start game'));
      // On the line of the title, to the right of everything, and small.
      expect(button.left, greaterThan(start.right));
      expect(button.top, start.top);
      expect(button.bottom, start.bottom);
      expect(button.width, lessThan(start.width / 2));
      expect(915 - button.right, lessThan(button.width));
      expect(
        find.descendant(
          of: labelled('Full screen'),
          matching: find.byIcon(Icons.fullscreen),
        ),
        findsOneWidget,
      );

      await tapLabel(tester, 'Full screen');
      expect(device.entered, 1);
      // Full screen, the button is gone, and the one that starts a game is
      // where it was.
      expect(find.byIcon(Icons.fullscreen), findsNothing);
      expect(spoken(tester), isNot(contains('Full screen')));
      expect(
        tester.getRect(labelled('Start game')).right,
        closeTo(button.right, 0.01),
      );

      // It is there again when full screen is left, and the invitation,
      // which was turned down, is not.
      device.leave();
      await tester.pumpAndSettle();
      expect(labelled('Continue'), findsNothing);
      expect(tester.getRect(labelled('Full screen')), button);
      expect(tester.getRect(labelled('Start game')), start);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('is on the screen of avatars, beyond the button that leaves '
        'it', (tester) async {
      final handle = tester.ensureSemantics();
      final device = await pumpPhone(tester);
      await tapLabel(tester, 'Avatar for Player 1');
      final button = tester.getRect(labelled('Full screen'));
      final back = tester.getRect(labelled('Back to the names'));
      expect(button.left, greaterThan(back.right));
      expect(button.top, back.top);
      expect(button.bottom, back.bottom);
      expect(915 - button.right, lessThan(button.width));

      await tapLabel(tester, 'Full screen');
      expect(device.entered, 1);
      expect(find.byIcon(Icons.fullscreen), findsNothing);
      // The avatars are still there to pick from, and the way back is in
      // the corner.
      expect(labelled('Avatar 5'), findsOneWidget);
      expect(
        tester.getRect(labelled('Back to the names')).right,
        closeTo(button.right, 0.01),
      );
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('is in the game beside the cog, which makes way for it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final device = await pumpPhone(tester, savedGame: game(['Ann', 'Bob']));
      final cog = drawn(tester, Icons.settings);
      final button = drawn(tester, Icons.fullscreen);
      // Side by side, each as large as the other, the cog to the left.
      expect(button.left, greaterThan(cog.right));
      expect(button.top, cog.top);
      expect(button.bottom, cog.bottom);
      expect(button.width, closeTo(cog.width, 0.01));
      expect(spoken(tester), containsAll(['Scores', 'Menu', 'Full screen']));
      final scores = drawn(tester, Icons.emoji_events);
      expect(scores.right, lessThan(cog.left));
      expect(scores.width, closeTo(cog.width, 0.01));

      // Each is hit from where it is drawn out to the edge of the screen:
      // the very corner of the screen is full screen's.
      await tester.tapAt(const Offset(914, 1));
      await tester.pumpAndSettle();
      expect(device.entered, 1);
      expect(labelled('Back to game'), findsNothing);

      // Full screen, the cog is in the very corner again.
      expect(find.byIcon(Icons.fullscreen), findsNothing);
      final alone = drawn(tester, Icons.settings);
      expect(alone.width, greaterThanOrEqualTo(cog.width));
      expect(alone.top, cog.top);
      expect(alone.right, closeTo(button.right, 0.01));
      await tester.tapAt(const Offset(914, 1));
      await tester.pumpAndSettle();
      expect(labelled('Back to game'), findsOneWidget);
      // And the menu has no need to offer it.
      expect(over('Full screen'), findsNothing);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('is the way to full screen in the game: the menu does not '
        'offer it', (tester) async {
      final handle = tester.ensureSemantics();
      final device = await pumpPhone(tester, savedGame: game(['Ann', 'Bob']));
      await tapLabel(tester, 'Menu');
      expect(over('Back to game'), findsOneWidget);
      expect(over('New game'), findsOneWidget);
      expect(over('Full screen'), findsNothing);
      expect(spoken(tester), isNot(contains('Full screen')));

      await tapOver(tester, 'Back to game');
      await tapLabel(tester, 'Full screen');
      expect(device.entered, 1);
      // Nor does it once the page is full screen.
      await tapLabel(tester, 'Menu');
      expect(over('Full screen'), findsNothing);
      handle.dispose();
    });

    /// Looks for the button on every screen, and finds it on none.
    Future<void> expectNowhere(WidgetTester tester) async {
      expect(find.byIcon(Icons.fullscreen), findsNothing);
      expect(spoken(tester), isNot(contains('Full screen')));
      await tapLabel(tester, 'Avatar for Player 1');
      expect(find.byIcon(Icons.fullscreen), findsNothing);
      expect(spoken(tester), isNot(contains('Full screen')));
      await tapLabel(tester, 'Back to the names');
      await tapLabel(tester, 'Start game');
      expect(find.byIcon(Icons.fullscreen), findsNothing);
      expect(spoken(tester), isNot(contains('Full screen')));
      // The cog has the corner to itself.
      expect(spoken(tester), contains('Menu'));
    }

    testWidgets('is nowhere on a computer, even one whose browser can go '
        'full screen', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, immersive: FakeComputer());
      await expectNowhere(tester);
      handle.dispose();
    });

    testWidgets('is nowhere on a phone that cannot go full screen', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, immersive: NoImmersive(isHandheld: true));
      await expectNowhere(tester);
      handle.dispose();
    });

    testWidgets('is not on what a second tab shows, and under the '
        'invitation it cannot be reached', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpTab(
        tester,
        lock: HeldElsewhere(),
        storage: MemoryStorage(),
        immersive: FakeHandheld(),
      );
      expect(find.byIcon(Icons.fullscreen), findsNothing);

      // On a phone the invitation lies over the screen and its corner.
      final device = FakeHandheld();
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, immersive: device);
      expect(spoken(tester), ['Plunder', 'Full screen', 'Continue']);
      await tester.tapAt(const Offset(880, 30));
      await tester.pumpAndSettle();
      expect(device.entered, 0);
      // Past the invitation it is there, and works.
      await tapOver(tester, 'Continue');
      await tester.tapAt(tester.getCenter(labelled('Full screen')));
      await tester.pumpAndSettle();
      expect(device.entered, 1);
      handle.dispose();
    });
  });

  testWidgets('letters that are set larger on the device change nothing', (
    tester,
  ) async {
    final device = tester.platformDispatcher;
    addTearDown(device.clearTextScaleFactorTestValue);

    /// Where all that is written is, on the set-up screen and in the game, on
    /// a device whose letters are so many times as large as they are at first.
    Future<List<String>> written(double times) async {
      device.textScaleFactorTestValue = times;
      final lines = <String>[];
      for (final playing in [
        null,
        game(['Ann', 'Bob']),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await pumpApp(tester, savedGame: playing);
        await tester.pumpAndSettle();
        for (final element
            in find
                .byWidgetPredicate((w) => w is RichText || w is TextField)
                .evaluate()) {
          final box = element.renderObject! as RenderBox;
          final words = switch (element.widget) {
            RichText(:final text) => text.toPlainText(),
            _ => 'name box',
          };
          lines.add(
            '$words '
            '${MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size)}',
          );
        }
      }
      return lines;
    }

    final asEver = await written(1);
    expect(asEver, hasLength(greaterThan(60)));
    expect(await written(1.3), asEver);
    expect(await written(2), asEver);
  });

  group('nothing overflows', () {
    const sizes = [
      Size(640, 360),
      Size(780, 360),
      Size(915, 412),
      Size(1024, 768),
      Size(1280, 800),
      Size(1920, 1080),
      // A window on a computer, taller than it is wide. Nothing asks for
      // that to be turned.
      Size(480, 800),
    ];

    /// A game well under way, so that the panels are as full as they get:
    /// the longest names, ten tokens, bonuses, patrons and three reserved
    /// cards each. The player to move can afford the first tier 1 card.
    GameState busy(int players) {
      var state = rules.newGame(
        names: [for (var i = 0; i < players; i++) 'Wolfeschlege$i'],
        random: Random(players),
        firstPlayer: 0,
      );
      final decks = [
        for (final deck in state.decks) [...deck],
      ];
      final patrons = [...state.patrons];
      state = state.copyWith(
        players: [
          for (final player in state.players)
            player.copyWith(
              tokens: Tokens(Counts([2, 2, 2, 2, 1]), 1),
              cards: [
                for (var i = 0; i < 7; i++) decks[0].removeLast(),
                for (var i = 0; i < 2; i++) decks[1].removeLast(),
              ],
              reserved: [
                decks[2].removeLast(),
                decks[1].removeLast(),
                decks[0].removeLast(),
              ],
              patrons: [patrons.removeLast()],
            ),
        ],
        decks: decks,
        patrons: patrons,
      );
      return state;
    }

    for (final size in sizes) {
      testWidgets('${size.width.round()}x${size.height.round()}, the set-up '
          'screen and the avatars', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpApp(tester, size: size);
        expect(tester.takeException(), isNull);
        await tapLabel(tester, '4 players');
        await tapLabel(tester, 'Player 4 goes first');
        expect(tester.takeException(), isNull);
        await tapLabel(tester, 'Avatar for Player 4');
        expect(tester.takeException(), isNull);
        await tapLabel(tester, 'Avatar $avatarCount');
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }

    for (final size in sizes) {
      testWidgets('${size.width.round()}x${size.height.round()}, the set-up '
          'screen and the avatars with the button for full screen', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpPhone(tester, size: size);
        final screen = Offset.zero & size;
        void expectButton() {
          final button = tester.getRect(labelled('Full screen'));
          expect(screen.contains(button.topLeft), isTrue);
          expect(screen.contains(button.bottomRight), isTrue);
          final icon = tester.getRect(find.byIcon(Icons.fullscreen));
          expect(icon.width, closeTo(icon.height, 0.01));
          expect(tester.takeException(), isNull);
        }

        expectButton();
        await tapLabel(tester, '4 players');
        await tapLabel(tester, 'Player 4 goes first');
        expectButton();
        await tapLabel(tester, 'Avatar for Player 4');
        expectButton();
        handle.dispose();
      });

      for (final players in [2, 4]) {
        for (final finalRound in [false, true]) {
          testWidgets('${size.width.round()}x${size.height.round()}, '
              '$players players with the button for full screen'
              '${finalRound ? ', in the final round' : ''}', (tester) async {
            final handle = tester.ensureSemantics();
            await pumpPhone(
              tester,
              size: size,
              // With as many as there can be who have had their last turn.
              savedGame: busy(players).copyWith(
                finalRound: finalRound,
                current: finalRound ? players - 1 : 0,
              ),
            );
            expect(tester.takeException(), isNull);
            expect(
              find.text('Finished'),
              findsNWidgets(finalRound ? players - 1 : 0),
            );
            // Both buttons are on the screen, side by side, and neither is
            // over the other.
            final screen = Offset.zero & size;
            final menu = tester.getRect(labelled(RegExp(r'^Menu')));
            final full = tester.getRect(labelled('Full screen'));
            final scores = tester.getRect(labelled('Scores'));
            for (final button in [scores, menu, full]) {
              expect(screen.contains(button.topLeft), isTrue);
              expect(button.right, lessThanOrEqualTo(size.width));
              expect(button.bottom, lessThanOrEqualTo(size.height));
            }
            expect(full.left, greaterThanOrEqualTo(menu.right));
            expect(menu.left, greaterThanOrEqualTo(scores.right));
            for (final button in [scores, menu, full]) {
              expect(button.width, greaterThan(28));
              expect(button.height, greaterThan(28));
            }
            // The menu still opens, and the page can still be made full
            // screen from the corner.
            await tapLabel(tester, RegExp(r'^Menu'));
            expect(labelled('Back to game'), findsOneWidget);
            expect(tester.takeException(), isNull);
            await tapOver(tester, 'Back to game');
            await tapLabel(tester, 'Full screen');
            expect(spoken(tester), isNot(contains('Full screen')));
            expect(tester.takeException(), isNull);
            handle.dispose();
          });
        }
      }
    }

    for (final size in sizes) {
      for (var players = 2; players <= 4; players++) {
        testWidgets('${size.width.round()}x${size.height.round()}, '
            '$players players', (tester) async {
          final handle = tester.ensureSemantics();
          // With the tokens in clusters, or else in piles.
          await pumpApp(
            tester,
            size: size,
            look: players == 3 ? ultraviolet.id : null,
            savedGame: busy(players),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Everything the staging area can hold.
          for (final name in ['white', 'blue', 'green']) {
            await tapLabel(tester, RegExp('^Supply: \\d+ $name'));
          }
          expect(tester.takeException(), isNull);
          for (var tier = 1; tier <= 3; tier++) {
            await tapLabel(tester, RegExp('^Market: tier $tier '));
            expect(tester.takeException(), isNull);
            await tapLabel(tester, 'Cancel move');
            await tapLabel(tester, RegExp('^Tier $tier deck'));
            expect(tester.takeException(), isNull);
            await tapLabel(tester, 'Cancel move');
          }
          // And each reserved card, picked from all of them held up over
          // the table.
          for (var slot = 0; slot < 3; slot++) {
            await tapReserved(tester, RegExp(': reserved card 1, face down'));
            expect(tester.takeException(), isNull);
            await tester.tap(labelled(RegExp(r'^Reserved: ')).at(slot));
            await tester.pumpAndSettle();
            expect(labelled(RegExp(r'^Staged: ')), findsOneWidget);
            expect(tester.takeException(), isNull);
            await tapLabel(tester, 'Cancel move');
          }

          // What scores, out of every hand.
          await tapLabel(tester, 'Scores');
          expect(labelled(RegExp(r' scores: ')), findsWidgets);
          expect(tester.takeException(), isNull);
          await tapLabel(tester, 'Put the scores away');

          // The looks there are. What comes after is in another one.
          await (await hold(tester, RegExp(r'^Menu'))).up();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tapOver(tester, RegExp('^Theme: ${ultraviolet.name}'));
          await tapOver(tester, 'Lights: Steady');
          expect(tester.takeException(), isNull);
          await tapOver(tester, 'Lights: Steady, chosen');
          await tapOver(tester, 'Theme: ${looks.last.name}');
          expect(tester.takeException(), isNull);
          await tapOver(tester, 'Back to game');

          // The menu and the set-up screen, with every name box showing.
          await tapLabel(tester, RegExp(r'^Menu'));
          expect(tester.takeException(), isNull);
          await tapLabel(tester, 'New game');
          expect(tester.takeException(), isNull);
          await tapLabel(tester, 'Abandon game');
          await tapLabel(tester, '4 players');
          expect(tester.takeException(), isNull);
          // And with every place in the turn order written out.
          await tapLabel(tester, 'Player 4 goes first');
          expect(tester.takeException(), isNull);
          handle.dispose();
        });

        testWidgets('${size.width.round()}x${size.height.round()}, '
            '$players players, when the game is over', (tester) async {
          final handle = tester.ensureSemantics();
          await pumpApp(
            tester,
            size: size,
            savedGame: busy(players)
                .copyWith(finalRound: true, phase: Phase.gameOver),
          );
          await tester.pumpAndSettle();
          // The notice is in the middle of the screen, with buttons that can
          // be hit.
          expect(find.text('Game over'), findsOneWidget);
          final exit = tester.getRect(labelled('Exit'));
          final back = tester.getRect(labelled('Back to game'));
          expect(back.size.width, closeTo(exit.size.width, 0.01));
          expect(back.height, greaterThan(32));
          expect(back.width, greaterThan(back.height * 2));
          expect((exit.left + back.right) / 2, closeTo(size.width / 2, 1));
          expect(tester.takeException(), isNull);
          await tapLabel(tester, 'Back to game');
          expect(
            labelled(RegExp(r'^\w+, \d(st|nd|rd|th): ')),
            findsNWidgets(players),
          );
          expect(tester.takeException(), isNull);
          await tapLabel(tester, 'Scores');
          expect(tester.takeException(), isNull);
          await tapLabel(tester, 'Put the scores away');
          // A deck laid out, and somebody's reserved cards.
          await tapLabel(tester, RegExp('^Tier 1 deck'));
          expect(labelled(RegExp('^In the deck: ')), findsWidgets);
          expect(tester.takeException(), isNull);
          await tester.tapAt(panelOf(tester, 0).center);
          await tester.pumpAndSettle();
          await tester.tapAt(panelOf(tester, players - 1).center);
          await tester.pumpAndSettle();
          expect(labelled(RegExp('^Reserved: ')), findsWidgets);
          expect(tester.takeException(), isNull);
          await tester.tapAt(panelOf(tester, 0).center);
          await tester.pumpAndSettle();
          await tapLabel(tester, 'Menu');
          expect(tester.takeException(), isNull);
          await tapLabel(tester, 'Exit');
          expect(labelled('Start game'), findsOneWidget);
          handle.dispose();
        });
      }
    }
  });
}
