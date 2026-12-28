import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../game/game.dart';
import '../board_layout.dart';
import '../clusters.dart';
import '../shade.dart';
import '../shapes.dart';
import '../solids.dart';
import 'brushes.dart';
import 'look.dart';
import 'pictures.dart';
import 'rack.dart';
import 'vessels.dart';

/// A game of pirates, on the deck of a ship.
///
/// The resources are barrels, each in the shape of its resource and full of what
/// is worth stealing: coconuts, rum, limes, silk and cannonballs. The wild
/// token is a chest of doubloons, which buy anything in any port. The cards show
/// what a pirate needs, lying on a chart, then what a ship needs, and then what
/// there is out at sea. The players are captains of every kind, each in a
/// porthole, and the patrons are harbours that would let them in.
///
/// It is what a first visit gets, so the icon of the game and what is shown while
/// the page loads (web/index.html) go with it.
class Plunder extends VesselLook {
  Plunder() : super(Pictures('assets/looks/plunder'));

  @override
  String get id => 'plunder';

  @override
  String get name => 'Plunder';

  /// The game goes by the name of this look wherever there is only one: in the tab
  /// of a browser and on the screen of a phone.
  @override
  String get gameName => name;

  @override
  List<List<String>> get scenes => const [
    ['spyglass', 'cutlass', 'compass', 'hourglass'],
    ['cannon', 'wheel', 'flag', 'anchor'],
    ['galleon', 'kraken', 'island', 'fort'],
  ];

  @override
  List<(String, Color)> get faces => const [
    ('dog', Color(0xFF8FC3C0)),
    ('cat', Color(0xFFE2B374)),
    ('crab', Color(0xFFA9CFD0)),
    ('parrot', Color(0xFFECC9A0)),
    ('octopus', Color(0xFFA8CDB8)),
    ('monkey', Color(0xFFE9D9B4)),
    ('bones', Color(0xFF8A6259)),
    ('walrus', Color(0xFF9CC0C8)),
    ('shark', Color(0xFFEFC78A)),
    ('turtle', Color(0xFFE6B79A)),
    ('rat', Color(0xFFC4D0A4)),
    ('puffin', Color(0xFFEAB183)),
  ];

  // ---- colours

  /// What marks the player to move, the button to press and whatever is chosen is made
  /// like a doubloon, with a rim of a lighter yellow that stands out. The wild tokens are
  /// chests of those, but never a frame or a button. This gold is a bright one and the
  /// metal is a duller one, so that the one stands out from the other.
  static const Finish _finish = Finish(
    words: Color(0xFFF9ECD2),
    lesserWords: Color(0xFFD9C49C),
    points: Color(0xFFFFE6A6),
    mark: Color(0xFFFFDC1C),
    markTop: Color(0xFFFFBC0A),
    markPale: Color(0xFFFFF594),
    markDeep: Color(0xFFE88E00),
    markInk: Color(0xFF3B1B06),
    metal: Color(0xFFC98F35),
    metalPale: Color(0xFFF6CF7C),
    metalDeep: Color(0xFF7E5218),
    board: Color(0xFF2B1C12),
    boardDeep: Color(0xFF24150D),
    table: Color(0xFFC9AE84),
    edge: Color(0xFF6B4427),
    edgeDeep: Color(0xFF3A2212),
    vessel: Color(0xFF8A5E37),
    stud: Color(0xFFF2BE55),
    farTop: Color(0xFF1F8FB4),
    farFoot: Color(0xFF0F8F9C),
  );

  @override
  Finish get finish => _finish;

  @override
  Color get ground => const Color(0xFF123F4B);

  @override
  Color get dimming => const Color(0xB3041A20);

  @override
  Color get tooHigh => const Color(0xFFFF9E80);

  @override
  List<Color> get backs => const [
    Color(0xFF2D6F70),
    Color(0xFF8F5A34),
    Color(0xFF573560),
  ];

  @override
  Ware wareOf(Resource? resource) => _wares[resource]!;

  static const Color _white = Color(0xFFFFFBF2);
  static const Color _dark = Color(0xFF2A1A10);

  static const Map<Resource?, Ware> _wares = {
    Resource.white: Ware(
      main: Color(0xFFF1E9DA),
      pale: Color(0xFFF1E9DA),
      edge: Color(0xFF7C6C52),
      ink: _dark,
      line: Color(0xFFFFFFFF),
      painted: Color(0xFFFFFDF6),
      card: Color(0xFFD9D0BC),
      strip: Color(0xFF7A6D58),
      stripFoot: Color(0xFF5E5342),
    ),
    Resource.blue: Ware(
      main: Color(0xFF2450E6),
      pale: Color(0xFF7F9FFF),
      edge: Color(0xFF0B1F63),
      ink: _white,
      line: Color(0xFF0C226E),
      painted: Color(0xFF2450E6),
      card: Color(0xFF2A59C4),
      strip: Color(0xFF10286E),
      stripFoot: Color(0xFF0A1A4C),
    ),
    Resource.green: Ware(
      main: Color(0xFF26923A),
      pale: Color(0xFF6FD07C),
      edge: Color(0xFF07371A),
      ink: _white,
      line: Color(0xFF0A3F1C),
      painted: Color(0xFF26923A),
      card: Color(0xFF2C8A49),
      strip: Color(0xFF0C4826),
      stripFoot: Color(0xFF062F18),
    ),
    Resource.red: Ware(
      main: Color(0xFFCC1520),
      pale: Color(0xFFFF7D74),
      edge: Color(0xFF4C060C),
      ink: _white,
      line: Color(0xFF5E0810),
      painted: Color(0xFFCC1520),
      card: Color(0xFFB8242C),
      strip: Color(0xFF620E18),
      stripFoot: Color(0xFF43070E),
    ),
    Resource.black: Ware(
      main: Color(0xFF1E1E24),
      pale: Color(0xFFA6A8B4),
      edge: Color(0xFFB4B6C2),
      ink: _white,
      line: Color(0xFF000000),
      painted: Color(0xFF1B1B20),
      card: Color(0xFF33343C),
      strip: Color(0xFF484A56),
      stripFoot: Color(0xFF363742),
    ),
    null: Ware(
      main: Color(0xFFFFB90A),
      pale: Color(0xFFFFD446),
      edge: Color(0xFF6E3E00),
      ink: _dark,
      line: Color(0xFFFFE68A),
      painted: Color(0xFFF0A000),
    ),
  };

  // ---- words

  /// Skranji, by another name, as its own is not to be used for what has been
  /// changed (tool/art/font.py).
  @override
  String get font => 'Cutlass';

  @override
  double get figureHeight => 0.78;

  @override
  Rect get titleLetters => const Rect.fromLTRB(29, 90, 871, 260);

  @override
  double get titleSize => 189;

  // ---- what is behind everything

  /// Rather more of the sea than of the sky.
  @override
  Alignment get farFrom => const Alignment(0, 0.35);

  /// The deck of a ship. It is all that there is to be seen: the planks go on under the
  /// hands, and nothing on them but what lies there catches the eye.
  @override
  bool get endless => true;

  @override
  void beyond(Canvas canvas, Rect place) =>
      canvas.drawRect(place, Paint()..color = finish.table);

  @override
  void table(Canvas canvas, BoardLayout layout, Rect screen) {
    final unit = layout.card.width;
    final camera = layout.camera;
    final all = screen.inflate(2);
    final planks = Path()
      ..addPolygon([
        for (final corner in [
          all.topLeft,
          all.topRight,
          all.bottomRight,
          all.bottomLeft,
        ])
          camera.unproject(corner),
      ], true);
    canvas.save();
    canvas.transform(camera.matrix.storage);
    canvas.drawPath(planks, Paint()..color = finish.table);
    // They are as wide on every screen, however large the cards are.
    if (pictures.repeated(
          'table',
          layout.table.topLeft,
          screen.shortestSide * 0.574,
        )
        case final wood?) {
      canvas.drawPath(planks, wood);
    }

    // The wood is a little darker where something always lies.
    final worn = Paint()..color = finish.shade.withValues(alpha: 0.14);
    void place(Rect at, double corner) =>
        canvas.drawRRect(rounded(at, corner).inflate(unit * 0.03), worn);
    for (final row in layout.cards) {
      for (final at in row) {
        place(at, unit * CardPiece.roundness);
      }
    }
    for (final at in layout.patrons) {
      place(at, at.width * TilePiece.roundness);
    }
    marks(canvas, layout);
    canvas.restore();
    Rack(layout).paint(canvas);
  }

  @override
  Path? slotOpening(BoardLayout layout, int tier) => Rack(layout).opening(tier);

  /// It soon gets dark in there.
  @override
  void deckLight(Canvas canvas, Size size, double out) {
    final deep = out + 0.22;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width * deep, 0),
          const [
            Color(0x1FFFF2D0),
            Color(0x0AFFF2D0),
            Color(0x5C100600),
            Color(0xF5100600),
          ],
          [0, (out - 0.18) / deep, (out - 0.03) / deep, 1],
        ),
    );
  }

  /// The shape of what belongs there, in paint.
  @override
  void mark(Canvas canvas, Offset at, double token, Resource? kind) {
    final face = Rect.fromCircle(center: at, radius: token * 0.42);
    canvas.drawPath(
      kind == null ? wildOutline(face) : shapeOf(kind, face),
      Paint()..color = wareOf(kind).painted.withValues(alpha: 0.6),
    );
  }

  /// Next to the planks black would be too much.
  @override
  Color get deckOutline => const Color(0xBF4A3420);

  // ---- the tokens

  /// A barrel is 2.7 high for a radius of 1. A chest is 1.24 without its lid and 1.74
  /// with it, and higher still when it is open (tool/art/barrels.py).
  @override
  Stature get stature => (rim: 1.35, step: 1.35, top: 1.35);
  @override
  Stature get wildStature => (rim: 0.62, step: 0.875, top: 1.45);

  @override
  int lidsOf(Resource? resource) => resource == null ? 6 : 1;

  @override
  List<Offset> seenFrom(Resource? resource) => switch (resource) {
    Resource.white => const [
      Offset(0.18, -0.43),
      Offset(-0.06, -0.315),
      Offset(-0.145, -0.23),
    ],
    Resource.blue => const [
      Offset(0.255, -0.43),
      Offset(0.0, -0.315),
      Offset(-0.085, -0.23),
    ],
    Resource.green => const [
      Offset(0.18, -0.33),
      Offset(0.065, -0.315),
      Offset(-0.025, -0.23),
    ],
    Resource.red => const [
      Offset(0.255, -0.33),
      Offset(0.03, -0.23),
      Offset(-0.065, -0.235),
    ],
    Resource.black => const [
      Offset(0.18, -0.245),
      Offset(0.09, -0.23),
      Offset(0.0, -0.235),
    ],
    null => const [Offset(0.255, -0.245), Offset(0.105, -0.23)],
  };

  @override
  List<List<Corner>> solid(Resource? resource, {required double open}) {
    if (resource != null) {
      // A barrel has straight sides, and its rim and hoops stand out from them a little.
      return [
        [
          for (final high in [0.0, stature.rim])
            ...ring(resource, high, less: -0.02),
        ],
      ];
    }
    // A chest, and its lid, which turns about the edge at the back of it.
    final (:rim, :step, top: _) = wildStature;
    final angle = open * 97 * pi / 180;
    const hinge = -0.31;
    return [
      [...ring(null, 0), ...ring(null, rim)],
      [
        for (final (deep, high) in [
          (0.0, 0.0),
          (0.82, 0.0),
          (0.735, step - rim),
          (0.085, step - rim),
        ])
          for (final x in const [-0.41, 0.41])
            (
              Offset(x, hinge + deep * cos(angle) - high * sin(angle)),
              rim + deep * sin(angle) + high * cos(angle),
            ),
      ],
    ];
  }

  /// A chest is square. A little of the deck is seen between any two of them, and there
  /// is just enough room behind each for its lid to open.
  @override
  Footing get wildFooting => const Footing(
    reach: Rect.fromLTRB(-0.42, -0.32, 0.42, 0.52),
    three: [Offset.zero, Offset(1.13, 0), Offset(0.565, 1.11)],
    four: [Offset.zero, Offset(1.13, 0), Offset(0, 1.11), Offset(1.13, 1.11)],
    lid: 0.63,
  );

  @override
  Path wildOutline(Rect face) {
    final r = face.width / 2;
    return Path()..addRRect(
      rounded(
        Rect.fromCenter(
          center: face.center.translate(0, r * 0.2),
          width: r * 1.64,
          height: r * 1.64,
        ),
        r * 0.06,
      ),
    );
  }

  // ---- the hands

  // What is on the cards and the tokens is what there is to be looked at. So the hands,
  // the buttons and all that is in them are quieter: a dark stain on the planks with no
  // edge to it, and in there colours that have some grey and some brown in them.

  Color get _stain => finish.board.withValues(alpha: 0.8);

  static Color _quiet(Color colour) {
    final light = pow(colour.computeLuminance(), 1 / 2.2).toDouble();
    final grey = Color.from(alpha: 1, red: light, green: light, blue: light);
    return Color.lerp(
      Color.lerp(colour, grey, 0.42),
      const Color(0xFF3A2A1E),
      0.16,
    )!;
  }

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) {
    final shape = rounded(Offset.zero & size, 9);
    if (marked) {
      spread(canvas, shape, 8, const Color(0xFFFFDF3A), strength: 1);
    }
    canvas.drawRRect(shape, Paint()..color = _stain);
    if (!marked) return;
    // The wood in the frame is in that light as well. It is more orange there, as the brown
    // of it would be green otherwise.
    canvas.drawRRect(shape, Paint()..color = const Color(0x48FF9A1C));
    marking(canvas, shape, 3.1);
  }

  /// The rim of a doubloon. There is a thin dark line on either side of it, as the planks
  /// that it lies on are of much the same colour.
  @override
  void marking(Canvas canvas, RRect shape, double thick) {
    canvas.drawRRect(
      shape.inflate(0.35),
      stroke(0.7, finish.shade.withValues(alpha: 0.75)),
    );
    canvas.drawRRect(
      shape.deflate(thick + 0.45),
      stroke(0.9, const Color(0xE6944E00)),
    );
    canvas.drawDRRect(
      shape,
      shape.deflate(thick),
      Paint()
        ..shader = ui.Gradient.linear(
          shape.outerRect.topRight,
          shape.outerRect.bottomLeft,
          [
            finish.markPale,
            const Color(0xFFFFE32C),
            const Color(0xFFFFD006),
            const Color(0xFFFFDF22),
            const Color(0xFFE29804),
          ],
          const [0, 0.18, 0.5, 0.75, 1],
        ),
    );
  }

  @override
  void points(
    Canvas canvas,
    Size size, {
    required double corner,
    required bool marked,
  }) => canvas.drawRRect(
    rounded(Offset.zero & size, corner),
    Paint()..color = const Color(0x4D000000),
  );

  @override
  void sign(Canvas canvas, Size size) => canvas.drawRRect(
    rounded(Offset.zero & size, size.height * 0.2),
    Paint()..color = const Color(0xFF1B100A),
  );

  @override
  void frame(Canvas canvas, Offset at, double r, {required bool marked}) {
    if (marked) {
      super.frame(canvas, at, r, marked: marked);
    } else {
      canvas.drawCircle(
        at,
        r * 0.95,
        stroke(r * 0.09, const Color(0xFF8A6A44)),
      );
    }
  }

  @override
  void heldDot(
    Canvas canvas,
    Size size,
    Resource? resource, {
    required bool lit,
  }) => _held(canvas, size, size.shortestSide / 2, resource, lit: lit);

  @override
  void heldChip(
    Canvas canvas,
    Size size,
    Resource resource, {
    required bool lit,
  }) => _held(canvas, size, size.shortestSide * 0.2, resource, lit: lit);

  void _held(
    Canvas canvas,
    Size size,
    double corner,
    Resource? resource, {
    required bool lit,
  }) {
    final shape = rounded(Offset.zero & size, corner);
    final Ware(:main, :edge) = wareOf(resource);
    if (!lit) {
      canvas.drawRRect(
        shape.deflate(size.shortestSide * 0.08),
        Paint()..color = _quiet(main).withValues(alpha: 0.32),
      );
      return;
    }
    canvas.drawRRect(shape, Paint()..color = main);
    if (resource != Resource.black) return;
    // It is nearly as dark as what it is on.
    final line = max(0.75, size.shortestSide * 0.055);
    canvas.drawRRect(
      shape.deflate(line / 2),
      stroke(line, _quiet(edge).withValues(alpha: 0.6)),
    );
  }

  /// There is no line round it. The number fills nearly all of the symbol, and with a
  /// dark line round that as well there was not enough of the colour left to be told at a
  /// glance.
  @override
  Lettering heldCount(Resource? resource) =>
      (colour: wareOf(resource).ink, line: null);

  // ---- what the players use

  @override
  void button(Canvas canvas, Size size, {required bool strong}) {
    final shape = rounded(Offset.zero & size, size.height * 0.24);
    if (!strong) {
      canvas.drawRRect(shape, Paint()..color = _stain);
      return;
    }
    spread(canvas, shape, 3, finish.shade, strength: 0.4, down: 1);
    canvas.drawRRect(
      shape,
      downward(shape.outerRect, finish.markTop, finish.markDeep),
    );
    marking(canvas, shape, size.height * 0.075);
  }

  /// What is in the middle of it, half way down.
  @override
  Color buttonGround({required bool strong}) => strong
      ? Color.lerp(finish.markTop, finish.markDeep, 0.5)!
      : super.buttonGround(strong: strong);

  @override
  void cornerButton(Canvas canvas, Size size) =>
      canvas.drawRRect(rounded(Offset.zero & size, 9), Paint()..color = _stain);

  /// A rope goes round whatever comes up over the game.
  @override
  void trimming(Canvas canvas, RRect shape, double wide) => cord(
    canvas,
    shape.deflate(wide * 0.4),
    wide * 0.8,
    const Color(0xFF9A7644),
    const Color(0xFFEBD6A6),
    finish.shade,
  );
}
