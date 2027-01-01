import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../game/game.dart';
import '../board_layout.dart';
import '../clusters.dart';
import '../pictured.dart';
import '../shade.dart';
import 'looks.dart';
import 'pictures.dart';

/// How letters and figures are drawn: their colour, and the colour of a line
/// round each, or null for none.
typedef Lettering = ({Color colour, Color? line});

/// A theme: how everything looks. (It has another name here because Flutter
/// has a [Theme] of its own.)
///
/// Where things are, how large they are and what can be done with them is the
/// same whatever the theme, and is none of its business: the widgets see to
/// that. They ask the look to draw whatever is under the words and figures,
/// each thing in the space it has been given, and what colour to write in.
///
/// To add a theme, write another of these and put it in the list in
/// looks.dart. That is all there is to it: it can then be chosen, and the
/// choice of it is kept.
abstract class Look {
  /// What the choice of this look is kept under between visits, so it is
  /// never to change.
  String get id;

  /// What it is called where it is chosen.
  String get name;

  /// What the game is called at the head of a screen, and wherever else it is
  /// named there. That was its name at first, and is its name in most of them.
  String get gameName => 'Luminor';

  // ---- getting ready

  static final ValueNotifier<int> _arrivals = ValueNotifier<int>(0);

  /// Says when any look has been answered: given what it asked for, or as much
  /// of that as came, which may be nothing. For one that was left short of
  /// something that is more than once: see [again].
  static Listenable get arrivals => _arrivals;

  Future<void>? _loading;
  Future<void>? _asking;
  int _fetched = 0;

  /// The pictures it draws with, where it has any.
  Pictures? get pictures => null;

  /// Whether it has been given what it draws with, or as much of that as came.
  bool get isReady => _fetched > 0;

  /// How often it has been given something. Whatever is drawn with it is drawn
  /// again each time.
  int get fetched => _fetched;

  /// Whether some of what it asked for did not come.
  bool get isShort => pictures?.isShort ?? false;

  /// How much of what it draws with is there. That only tells whether more
  /// has come.
  @protected
  int get held => pictures?.held ?? 0;

  /// Fetches whatever it draws with, once however often it is asked for.
  Future<void> get ready => _loading ??= load().then((_) {
    _fetched++;
    _arrivals.value++;
  });

  /// Asks again for whatever did not come. Nothing is asked for before it has
  /// been asked at all, while it is being asked, or when it is short of nothing.
  Future<void> again() {
    if (!isReady || !isShort) return Future<void>.value();
    return _asking ??= _askAgain();
  }

  Future<void> _askAgain() async {
    final had = held;
    try {
      await load();
    } finally {
      _asking = null;
    }
    // Where nothing has come there is nothing to draw again.
    if (held != had) _fetched++;
    _arrivals.value++;
  }

  /// Waits for all that, but not for ever: a network that is stuck is not to
  /// keep anyone from playing.
  Future<void> get readyOrLate =>
      ready.timeout(const Duration(seconds: 8), onTimeout: () {});

  /// Fetches the pictures it draws with. It must be able to do without them:
  /// it may be asked to draw before they are there, and any of them may
  /// never come.
  @protected
  Future<void> load() async {}

  // ---- words

  /// The family of letters that everything is written in. Roboto comes with
  /// Flutter; any other has to be named in pubspec.yaml.
  String get font => 'Roboto';

  /// How high a line of figures alone is, as a share of the size of the
  /// letters: as high as the figures and a little more.
  double get figureHeight => 0.76;

  /// What a resource is called wherever it is spoken of. That is its colour, so
  /// a look that gives it another has to say so here.
  String wordFor(Resource resource) => resource.name;

  /// What a patron is called wherever a player meets the word, with an s for more
  /// than one. In the code and the data it is a patron whatever the look.
  String get patronWord => 'patron';

  /// What the sheet says on which a player chooses between several of them: what
  /// they are to do, which is after their name, and the button that does it.
  ({String asked, String button}) get patronChoice =>
      (asked: 'choose one $patronWord', button: 'Take $patronWord');

  /// The colour of words, and of the pictures on buttons.
  Color get words;

  /// Of words that matter less.
  Color get lesserWords;

  /// Of a number that is higher than it may stay.
  Color get tooHigh => words;

  /// Of the caret in the box for a name.
  Color get caret;

  /// What the parts that come with Flutter take their colours from.
  Color get seed;

  /// Whether what words are on is dark, as in most of the looks, or light.
  Brightness get brightness => Brightness.dark;

  // ---- what is behind everything

  /// The plain colour nearest to what is behind everything.
  Color get ground;

  /// Laid over what cannot be used while something else is in front of it.
  Color get dimming;

  /// What is behind everything, over the whole screen: in the game, where it
  /// is what is seen beyond the table, or on the other screens.
  void backdrop(Canvas canvas, Size size, {required bool inGame});

  /// Whether the table has no end, and goes on under the hands and whatever else is
  /// flat on the screen.
  bool get endless => false;

  /// Whether what is seen beyond the table is hardly any lower than that, so that shadows
  /// fall there as well. Otherwise they end where the table does ([tableShape]).
  bool get grounded => endless;

  /// The outline of the table, as on a plan.
  RRect tableShape(BoardLayout layout) => RRect.fromRectAndRadius(
    layout.table,
    Radius.circular(layout.card.width * 0.3),
  );

  /// The table with nothing on it, the marks where things go, and the slots that the draw
  /// piles stand in. The camera of the [layout] says how it is seen. One that is [endless]
  /// fills the [screen].
  void table(Canvas canvas, BoardLayout layout, Rect screen);

  /// The part of the screen in which one sees into the slot of a draw pile. What there is of
  /// the pile in there is then drawn as well. It is null where one does not: a slot is no
  /// more than a dark gap round the pile there.
  Path? slotOpening(BoardLayout layout, int tier) => null;

  // ---- the pieces, each seen from straight above

  /// The face of a card, but for its points, the symbol of what it gives and
  /// what it costs. A strip along the top [strip] high has the first two.
  void cardFace(Canvas canvas, Size size, GameCard card, double strip);

  /// The line round the face of a card, in a look where that goes by where the card is. One
  /// that is [heldUp] is over the dimmed table, or on its way there or back.
  void cardLine(Canvas canvas, Size size, {required bool heldUp}) {}

  /// The back of a card, with the dots of its tier. They are one above another in its left
  /// half, as that is all that is seen of it in a draw pile.
  void cardBack(Canvas canvas, Size size, int tier);

  /// The back of the first card of a draw pile, as it stands there with its left edge up
  /// and no more than such a share of its width [out] of the table. It is the back that a
  /// card has anywhere else. But it is seen so much aslant that a thin line on it would
  /// come out as a row of dots. So it is laid on three times, a hair apart and each as
  /// strong as the others.
  void deckFace(Canvas canvas, Size size, int tier, double out) {
    cardBack(canvas, size, tier);
    for (final (i, by) in const [-0.0055, 0.0055].indexed) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(0, 0, 0, 1 / (i + 2)),
      );
      canvas.translate(size.width * by, 0);
      cardBack(canvas, size, tier);
      canvas.restore();
    }
    deckLight(canvas, size, out);
  }

  /// How the light falls on that. There is least of it where the card goes into the table.
  void deckLight(Canvas canvas, Size size, double out) => canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width * out * 1.05, 0),
        const [Color(0x1FFFF2D0), Color(0x0FFFF2D0), Color(0x59000000)],
        const [0, 0.48, 1],
      ),
  );

  /// The back of a card in a hand. The dots are down its left edge, as the
  /// rest of it may be under another card.
  void heldCardBack(Canvas canvas, Size size, int tier);

  /// A patron's tile, but for what the patron asks for, up the left side,
  /// and the points in the bottom right corner. It is [chosen] when it has
  /// been picked out of several.
  void patronTile(
    Canvas canvas,
    Size size,
    Patron patron, {
    required bool chosen,
  });

  /// The face of a token, or of a wild one where there is no [resource].
  void token(Canvas canvas, Size size, Resource? resource);

  /// How high a token is, in a look where it is no chip but a vessel. Those of a kind
  /// do not lie on one another in a pile then, but stand in a cluster ([Clusters]).
  /// Clusters take more room, so this is the one thing in which a look has a say in
  /// where things are. All of such a token is drawn by [vessel], and nothing of it by
  /// [token].
  Stature? statureOf(Resource? resource) => null;

  /// How the wild ones stand beside one another then, if they are not round. The
  /// others have the shapes of their resources, and stand alike in every look.
  Footing get wildFooting => Footing.round;

  /// A token that is a vessel, sides and all, the way it is seen from in front of the
  /// table. It is drawn as if it were painted on something flat at the level of its
  /// rim, where [size] is the room for the token. It may go on beyond that as far as
  /// [vesselReach] says.
  ///
  /// How far a point of it is seen from what is one unit under it is the [lean]
  /// ([Camera.leanAt]). How far it is [open], if it can be shut, goes from 0 to 1.
  void vessel(
    Canvas canvas,
    Size size,
    Resource? resource, {
    required Offset lean,
    required double open,
  }) {}

  /// How far that may go, in widths of a token.
  static const Rect vesselReach = Rect.fromLTRB(-0.475, -0.35, 1.475, 1.825);

  /// The outline of such a token, from straight above.
  Path vesselOutline(Size size, Resource? resource) =>
      Path()..addOval(Offset.zero & size);

  /// The shadow of a token, whatever it is, in widths of one from the middle of its foot.
  /// A wild one has its lid so far [open].
  Shade tokenShade(Resource? resource, {double open = 1}) =>
      Shade.round(Clusters.chip);

  /// Where it is drawn as if seen from, when it is seen with that [lean]. The two are not
  /// the same if there are pictures of it only from some places: its foot is a little beside
  /// where it stands then.
  Offset vesselLean(Resource? resource, Offset lean) => lean;

  /// Whether there are lights in the tokens. They can go up and down (see
  /// pulse.dart), and are at their strongest where nothing else is said.
  bool get hasLights => false;

  /// What the light in a token throws on the table. The token is [size] large
  /// and is drawn over this, which goes on beyond it. The [strength] of the
  /// light is 1 at the most.
  void tokenLight(
    Canvas canvas,
    Size size,
    Resource? resource,
    double strength,
  ) {}

  /// Laid over the face of a token for its light to have only that [strength].
  void dimToken(
    Canvas canvas,
    Size size,
    Resource? resource,
    double strength,
  ) {}

  /// The sides of a card, of every other card in a deck, and what goes round a deck.
  Color get cardSide;
  Color get deckLine;
  Color get deckOutline => const Color(0xA6000000);
  Color get tileSide;

  /// The side of a token whose face is [face].
  Paint tokenSide(Resource? resource, Rect face);

  /// The points on a card and on a patron's tile.
  Lettering get cardPoints;
  Lettering get tilePoints;

  // ---- the symbols

  /// What stands on a card for the resource that it gives.
  void emblem(Canvas canvas, Size size, Resource resource);

  /// The same with its light only so strong, where the lights on the cards go up
  /// and down with those in the tokens. What it throws about may go on beyond
  /// the card, but everything else on that is to stay as it is.
  void litEmblem(
    Canvas canvas,
    Size size,
    Resource resource,
    double strength,
  ) => emblem(canvas, size, resource);

  /// What stands for tokens of a kind where they are counted, wild ones where
  /// there is no [resource], and for bonuses. It is not [lit] when there are
  /// none.
  void dot(Canvas canvas, Size size, Resource? resource, {required bool lit});
  void chip(Canvas canvas, Size size, Resource resource, {required bool lit});

  /// The number on either of those.
  Lettering count(Resource? resource, {required bool lit});

  /// How strongly one of those is seen, number and all, when it is not lit.
  double get unlit => 1;

  /// The same for those in the hands, which can look otherwise there than on a card.
  /// When one is not lit there is no number on it.
  void heldDot(
    Canvas canvas,
    Size size,
    Resource? resource, {
    required bool lit,
  }) => dot(canvas, size, resource, lit: lit);
  void heldChip(
    Canvas canvas,
    Size size,
    Resource resource, {
    required bool lit,
  }) => chip(canvas, size, resource, lit: lit);
  Lettering heldCount(Resource? resource) => count(resource, lit: true);

  /// A few tokens one over another, of no kind in particular.
  void anyTokens(Canvas canvas, Size size);

  /// The label with the number of tokens of a resource that there are in the supply, or of
  /// the wild ones. It is on their pile, or by their stack, and its [shape] is round.
  void label(Canvas canvas, RRect shape, Resource? resource);
  Lettering labelInk(Resource? resource);

  /// The label with the number of cards that there are in the draw pile of a tier, by that
  /// pile. Its [shape] is that of a card. Otherwise it is like those of the tokens, unless
  /// there each kind has another colour.
  void deckLabel(Canvas canvas, RRect shape, int tier) =>
      label(canvas, shape, null);
  Lettering deckLabelInk(int tier) => labelInk(null);

  // ---- the hands

  /// The panel a hand is in. It is [marked] for the player to move.
  void panel(Canvas canvas, Size size, {required bool marked});

  /// What the points in a hand are on, with corners that round.
  void points(
    Canvas canvas,
    Size size, {
    required double corner,
    required bool marked,
  });
  Lettering get handPoints;

  /// What a word or two over an avatar is on: "1st", or "Finished".
  void sign(Canvas canvas, Size size);

  /// One of the avatars, [across] wide, on a disc. It is [marked] when it is
  /// the one chosen, or is that of the player to move. How much of the disc a
  /// picture that does not fill it should take is [fill].
  Widget avatar(
    int avatar, {
    required double across,
    required double fill,
    required bool marked,
  });

  // ---- what the players use

  /// A button. The one to press next is [strong].
  void button(Canvas canvas, Size size, {required bool strong});

  /// What is on it is written in this, and the plain colour nearest to what
  /// it is written on.
  Color buttonInk({required bool strong});
  Color buttonGround({required bool strong});

  /// One of the small buttons in the corner of the game.
  void cornerButton(Canvas canvas, Size size);
  Color get cornerInk;

  /// What the number of tokens that the player to move has is written on, among the
  /// buttons. It is in the colours that [words] have.
  void tally(Canvas canvas, Size size) => cornerButton(canvas, size);

  /// What anything that comes up over the game is on, with corners that
  /// round.
  void sheet(Canvas canvas, Size size, {required double corner});

  /// The box for a name.
  InputDecoration nameBox(String label);

  /// The [gameName], at the head of a screen, in letters [size] large.
  /// It is made smaller where there is no room for it, at that side of the
  /// room it is given.
  Widget title(double size, {Alignment alignment = Alignment.center});
}

/// Says which look everything under it has.
class LookScope extends InheritedWidget {
  LookScope({
    super.key,
    required this.look,
    this.onChoose,
    required super.child,
  }) : _fetched = look.fetched;

  final Look look;

  /// Gives everything another look, from now on.
  final ValueChanged<Look>? onChoose;

  /// How often the look had been given what it draws with when this was built.
  /// Everything is drawn again when it has been given more.
  final int _fetched;

  static LookScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LookScope>();

  @override
  bool updateShouldNotify(LookScope old) =>
      old.look != look || old._fetched != _fetched;
}

/// The look that things here have.
Look lookOf(BuildContext context) =>
    LookScope.maybeOf(context)?.look ?? defaultLook;

/// Something that the look draws, with [child] on top of it. It takes the
/// size it is given, or [size] where it is given a choice.
class Drawn extends StatelessWidget {
  const Drawn(
    this.draw, {
    super.key,
    this.of,
    this.again,
    this.size = Size.zero,
    this.child,
  });

  final void Function(Look look, Canvas canvas, Size size) draw;

  /// All that the drawing depends on, besides the look and its size: it is
  /// only done again when this is no longer the same.
  final Object? of;

  /// What says when it is to be done again all the same. As that can be often,
  /// nothing else has to be drawn again with it.
  final Listenable? again;

  final Size size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(context);
    final drawing = CustomPaint(
      painter: _Drawing(look, look.fetched, draw, of, again),
      size: size,
      child: child,
    );
    return again == null ? drawing : RepaintBoundary(child: drawing);
  }
}

class _Drawing extends CustomPainter {
  _Drawing(this.look, this.fetched, this.draw, this.of, this.again)
    : super(repaint: again);

  final Look look;
  final int fetched;
  final void Function(Look look, Canvas canvas, Size size) draw;
  final Object? of;
  final Listenable? again;

  @override
  void paint(Canvas canvas, Size size) {
    if (!size.isEmpty) draw(look, canvas, size);
  }

  @override
  bool shouldRepaint(_Drawing old) =>
      old.look != look ||
      old.fetched != fetched ||
      old.of != of ||
      old.again != again;
}

/// Something that the look draws and that then stays as it is, however much
/// moves in front of it. It fills the room it is given, or a [region] of the
/// screen that goes beyond that.
class Still extends StatelessWidget {
  const Still(this.draw, {super.key, this.of, this.region});

  final void Function(Look look, Canvas canvas, Size size) draw;

  /// All that the drawing depends on, besides the look and its size.
  final Object? of;

  final Rect? region;

  @override
  Widget build(BuildContext context) => Pictured(
    region: region,
    child: Drawn(draw, of: of, size: Size.infinite),
  );
}
