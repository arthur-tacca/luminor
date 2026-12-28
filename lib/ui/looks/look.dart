import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../game/game.dart';
import '../board_layout.dart';
import '../clusters.dart';
import '../pictured.dart';
import '../shade.dart';
import 'looks.dart';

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

  Future<void>? _loading;
  bool _ready = false;

  /// Whether everything it draws with is there.
  bool get isReady => _ready;

  /// Fetches whatever it draws with, once however often it is asked for.
  Future<void> get ready => _loading ??= load().then((_) => _ready = true);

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

  /// Whether what is seen beyond the table is hardly any lower than that, so that the
  /// shadows of pieces in the air fall there as well.
  bool get grounded => endless;

  /// The table with nothing on it, the marks where things go, and the slots for the
  /// draw piles if that is what those stand in. The camera of the [layout] says how it
  /// is seen. One that is [endless] fills the [screen].
  void table(Canvas canvas, BoardLayout layout, Rect screen);

  /// How the draw piles stand on their long edge. Where it is not in slots, there is
  /// a [holder] for each.
  Holding get holding => BoardLayout.inSlot;

  /// What holds the draw pile of a tier: whatever is seen [before] the pile, or else what
  /// is behind it.
  void holder(
    Canvas canvas,
    BoardLayout layout,
    int tier, {
    required bool before,
  }) {}

  // ---- the pieces, each seen from straight above

  /// The face of a card, but for its points, the symbol of what it gives and
  /// what it costs. A strip along the top [strip] high has the first two.
  void cardFace(Canvas canvas, Size size, GameCard card, double strip);

  /// The back of a card, with the dots of its tier.
  void cardBack(Canvas canvas, Size size, int tier);

  /// The back of the first card of a draw pile, as it stands there with its left edge up.
  /// No more than a [part] of its width is above what it stands in, and it is seen much
  /// aslant. So the dots of its tier are there, one after another along it, and what is in
  /// the middle of a [cardBack] is left out.
  void deckFace(Canvas canvas, Size size, int tier, double part) {
    final Size(:width, :height) = size;
    for (final way in const [1.0, -1.0]) {
      canvas.save();
      canvas.translate(0, height / 2);
      canvas.scale(1, way);
      canvas.clipRect(Rect.fromLTRB(0, -height / 2, width, 0.2));
      canvas.translate(0, -height / 2);
      canvas.scale(1.24);
      cardBack(canvas, size, tier);
      canvas.restore();
    }
    deckLight(canvas, size, part);
    final seen = width * part;
    for (var i = 0; i < tier; i++) {
      deckDot(
        canvas,
        Rect.fromCenter(
          center: Offset(
            seen * 0.48,
            height * (0.5 + (i - (tier - 1) / 2) * 0.17),
          ),
          width: min(seen * 0.6, width * 0.38),
          height: height * 0.08,
        ),
        tier,
      );
    }
  }

  /// How the light falls on that. What it stands in keeps some of it from its foot.
  void deckLight(Canvas canvas, Size size, double part) => canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width * part * 1.05, 0),
        const [Color(0x1FFFF2D0), Color(0x0FFFF2D0), Color(0x59000000)],
        const [0, 0.48, 1],
      ),
  );

  /// One of the dots on that.
  void deckDot(Canvas canvas, Rect place, int tier);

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

  /// How much more there is between any two of the others than there has to be for them
  /// not to touch, in widths of a token.
  double get vesselSpace => 0;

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

  /// The same for those in the hands, which can be quieter there than on a card.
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
  Lettering heldCount(Resource? resource, {required bool lit}) =>
      count(resource, lit: lit);

  /// A few tokens one over another, of no kind in particular.
  void anyTokens(Canvas canvas, Size size);

  /// The label on a pile of tokens, with their number.
  void label(Canvas canvas, Size size);
  Lettering get labelInk;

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
  }) : _isReady = look.isReady;

  final Look look;

  /// Gives everything another look, from now on.
  final ValueChanged<Look>? onChoose;

  /// Whether the look had all it draws with when this was built. Everything
  /// is drawn again when that comes.
  final bool _isReady;

  static LookScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LookScope>();

  @override
  bool updateShouldNotify(LookScope old) =>
      old.look != look || old._isReady != _isReady;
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
      painter: _Drawing(look, look.isReady, draw, of, again),
      size: size,
      child: child,
    );
    return again == null ? drawing : RepaintBoundary(child: drawing);
  }
}

class _Drawing extends CustomPainter {
  _Drawing(this.look, this.isReady, this.draw, this.of, this.again)
    : super(repaint: again);

  final Look look;
  final bool isReady;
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
      old.isReady != isReady ||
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
