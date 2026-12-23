import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../game/game.dart';
import '../arrangement.dart';
import '../board_layout.dart';
import '../shapes.dart';
import '../solids.dart';
import 'brushes.dart';
import 'look.dart';
import 'pictures.dart';

/// A game that somebody has sewn. It is day here and everything is soft, where
/// in Starlight it is night and everything shines.
///
/// The resources are buttons, each in its shape and colour, and the wild
/// token is a ball of golden wool. The cards are of felt. They show what
/// buttons are sewn on with, then clothes that have one on them, and then
/// whole toys, and their backs are knitted. The players are soft toys, and so
/// are the patrons. The table is a mat of linen, on hills of patchwork.
///
/// All the pictures are made by the scripts in tool/art. What is drawn here
/// is what has to fit whatever size it gets: the mat, the panels, the buttons
/// to press, and the symbols that count things.
class Homespun extends Look {
  final Pictures _pictures = Pictures('assets/looks/homespun');

  @override
  String get id => 'homespun';

  @override
  String get name => 'Homespun';

  /// It is the one look that is light.
  @override
  Brightness get brightness => Brightness.light;

  /// What is on the cards, by tier. There is a picture of each in the colour
  /// of every resource.
  static const List<List<String>> _scenes = [
    ['needle', 'spool', 'scissors', 'cushion'],
    ['mitten', 'hat', 'cardigan', 'boot'],
    ['teddy', 'whale', 'balloon', 'horse'],
  ];

  /// The cards that give the same bonus follow one another in each tier, so
  /// this shares the pictures out evenly.
  static String _pictureOf(GameCard card) {
    final scenes = _scenes[card.tier - 1];
    return 'card-${scenes[card.id % scenes.length]}-${card.bonus.name}';
  }

  /// The toys, each with the colour of the cotton behind it. What a player has
  /// is a place in this list, so new ones go to the end.
  static const List<(String, Color)> _toys = [
    ('bear', Color(0xFFA9C4B4)),
    ('monster', Color(0xFFE6D79A)),
    ('frog', Color(0xFFE3B9B0)),
    ('sock', Color(0xFF7F9F9C)),
    ('fox', Color(0xFF8FB3B8)),
    ('bunny', Color(0xFF9DB28A)),
    ('elephant', Color(0xFFE9C9A0)),
    ('lion', Color(0xFF9AA9C0)),
    ('pig', Color(0xFFC9CFA6)),
    ('sheep', Color(0xFFB9A5C4)),
    ('cat', Color(0xFFC99A80)),
    ('dino', Color(0xFFD9A9B0)),
  ];

  @override
  Future<void> load() => _pictures.fetch([
    'sky',
    'hills',
    'linen',
    'cotton',
    'twill',
    'title',
    'hoop-plain',
    'hoop-marked',
    for (final (toy, _) in _toys) 'avatar-$toy',
    for (final resource in Resource.values) ...[
      'token-${resource.name}',
      'button-${resource.name}',
      for (final scene in _scenes.expand((tier) => tier))
        'card-$scene-${resource.name}',
    ],
    'token-wild',
    for (var tier = 1; tier <= tierCount; tier++) 'back-$tier',
    for (var patron = 1; patron <= 10; patron++) 'patron-$patron',
  ]);

  // ---- colours

  /// What everything is written in, on cloth that is always light.
  static const Color _ink = Color(0xFF3B2417);

  static const Color _cream = Color(0xFFFBF3E1);
  static const Color _white = Color(0xFFFFFAF0);

  /// The thread that whatever is of no colour in particular is sewn with.
  static const Color _thread = Color(0xFFC09A6B);

  /// Pink marks the player to move, the button to press and whatever is
  /// chosen: none of the resources is anything like it.
  static const Color _pink = Color(0xFFD63F86);
  static const Color _pinkPale = Color(0xFFF58FBC);
  static const Color _pinkDeep = Color(0xFF9C2059);

  /// What the players use is of denim, sewn with orange thread.
  static const Color _denim = Color(0xFF4E6A88);
  static const Color _denimDeep = Color(0xFF334A64);
  static const Color _orange = Color(0xFFF0AC5A);

  /// The points in a hand are on leather, as on the back of a pair of jeans.
  static const Color _leather = Color(0xFF84502F);
  static const Color _leatherDeep = Color(0xFF693C22);

  /// What is sewn round the edge of the mat and of the sheets.
  static const Color _binding = Color(0xFF6FA39B);
  static const Color _bindingDeep = Color(0xFF47756F);

  /// The shade under whatever lies on something else.
  static const Color _shade = Color(0xFF4A3218);

  static _Felt _feltOf(Resource? resource) => _felts[resource]!;

  static const Map<Resource?, _Felt> _felts = {
    Resource.white: _Felt(
      main: Color(0xFFFFFCF4),
      edge: Color(0xFF8395B5),
      deep: Color(0xFFFFFFFF),
      thread: Color(0xFFA9B7CF),
      card: Color(0xFFEFE8DA),
      strip: Color(0xFF98A5BD),
      token: (Color(0xFFE6DFD0), Color(0xFF7F93B8)),
      ink: _ink,
    ),
    Resource.blue: _Felt(
      main: Color(0xFF2559C6),
      edge: _cream,
      deep: Color(0xFF123379),
      thread: Color(0xFF8FB1F5),
      card: Color(0xFF2C5FC0),
      token: (Color(0xFF1C48A0), Color(0xFFD2E1FF)),
    ),
    Resource.green: _Felt(
      main: Color(0xFF2A9A4E),
      edge: _cream,
      deep: Color(0xFF0B4A21),
      thread: Color(0xFFA3E0B3),
      card: Color(0xFF2F9553),
      token: (Color(0xFF166533), Color(0xFFD3EFC9)),
    ),
    Resource.red: _Felt(
      main: Color(0xFFBE1E2D),
      edge: _cream,
      deep: Color(0xFF751019),
      thread: Color(0xFFF59A94),
      card: Color(0xFFBB2C32),
      token: (Color(0xFFA01F28), Color(0xFFFFDBCB)),
    ),
    Resource.black: _Felt(
      main: Color(0xFF26272D),
      edge: Color(0xFFD9D2C4),
      deep: Color(0xFF0B0B0E),
      thread: Color(0xFF8B8A8E),
      card: Color(0xFF35363D),
      token: (Color(0xFF1D1E23), Color(0xFFE6E0D3)),
    ),
    null: _Felt(
      main: Color(0xFFF2AE32),
      edge: Color(0xFFFFF1CC),
      deep: Color(0xFFFFDB92),
      thread: Color(0xFFC07C10),
      token: (Color(0xFFC98312), Color(0xFFFFF0C6)),
      ink: _ink,
    ),
  };

  /// The wool that the back of a card is knitted of, by its tier, and a paler
  /// one. They have nothing to do with the resources.
  static const List<(Color, Color)> _wools = [
    (Color(0xFF5F9A92), Color(0xFFB9DAD3)),
    (Color(0xFFA96F48), Color(0xFFE6C3A2)),
    (Color(0xFF75507F), Color(0xFFCBB0D2)),
  ];

  // ---- drawing

  /// Lays the threads of a cloth over [shape], each of its pictures [across]
  /// wide.
  void _weave(Canvas canvas, String cloth, RRect shape, double across) {
    final threads = _pictures.repeated(cloth, shape.outerRect.topLeft, across);
    if (threads != null) canvas.drawRRect(shape, threads);
  }

  /// Where one is after going [far] round the edge of [shape], clockwise from
  /// its top left corner, and which way one is going there.
  static (Offset, double) _round(RRect shape, double far) {
    final r = shape.blRadiusX;
    final middle = shape.outerRect.deflate(r);
    final sides = [
      (middle.topLeft, middle.width, middle.topRight),
      (middle.topRight, middle.height, middle.bottomRight),
      (middle.bottomRight, middle.width, middle.bottomLeft),
      (middle.bottomLeft, middle.height, middle.topLeft),
    ];
    final corner = r * pi / 2;
    for (final (i, (from, long, to)) in sides.indexed) {
      final way = i * pi / 2;
      final out = Offset.fromDirection(way - pi / 2, r);
      if (far <= long) {
        return (from + out + Offset.fromDirection(way, far), way);
      }
      far -= long;
      if (far <= corner || i == sides.length - 1) {
        final turned = r == 0 ? 0.0 : min(far, corner) / r;
        return (
          to + Offset.fromDirection(way - pi / 2 + turned, r),
          way + turned,
        );
      }
      far -= corner;
    }
    throw StateError('A shape has four sides');
  }

  /// How far it is round the edge of [shape].
  static double _around(RRect shape) {
    final r = shape.blRadiusX;
    return 2 * (shape.width + shape.height) - 8 * r + 2 * pi * r;
  }

  /// Stitches one after another along the edge of [shape], in a thread
  /// [thick]. They are as [long] as so many of its thicknesses, and nearly as
  /// far apart.
  static void _sew(
    Canvas canvas,
    RRect shape,
    Color thread,
    double thick, {
    double long = 3.6,
    bool raised = true,
  }) {
    final whole = _around(shape);
    if (whole <= 0) return;
    final count = max(4, (whole / (thick * (long + 2.6))).round());
    final step = whole / count;
    final stitch = step * long / (long + 2.6) - thick / 2;
    final path = Path();
    for (var i = 0; i < count; i++) {
      final from = i * step + (step - stitch) / 2;
      final (a, _) = _round(shape, from);
      final (b, _) = _round(shape, from + stitch / 2);
      final (c, _) = _round(shape, from + stitch);
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy);
    }
    _threaded(canvas, path, thread, thick, raised: raised);
  }

  /// Stitches in a line from [from] to [to].
  static void _sewAcross(
    Canvas canvas,
    Offset from,
    Offset to,
    Color thread,
    double thick, {
    double long = 3.6,
    bool raised = true,
  }) {
    final whole = (to - from).distance;
    final count = (whole / (thick * (long + 2.6))).round();
    if (count < 1) return;
    final step = (to - from) / count.toDouble();
    final share = long / (long + 2.6);
    final path = Path();
    for (var i = 0; i < count; i++) {
      final a = from + step * (i + (1 - share) / 2);
      final b = a + step * share;
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    }
    _threaded(canvas, path, thread, thick, raised: raised);
  }

  static void _threaded(
    Canvas canvas,
    Path path,
    Color thread,
    double thick, {
    required bool raised,
  }) {
    final line = stroke(thick, _shade.withValues(alpha: 0.32))
      ..strokeCap = StrokeCap.round;
    // Thread lies on the cloth, and throws a little shade.
    if (raised) canvas.drawPath(path.shift(Offset(0, thick * 0.5)), line);
    canvas.drawPath(path, line..color = thread);
  }

  /// A cord of pink wool round the edge of [shape], twisted out of two.
  static void _cord(Canvas canvas, RRect shape, double thick) {
    canvas.drawRRect(
      shape.shift(Offset(0, thick * 0.25)),
      stroke(thick, _shade.withValues(alpha: 0.28)),
    );
    canvas.drawRRect(shape, stroke(thick, _pinkDeep));
    final count = (_around(shape) / (thick * 0.74)).round();
    final path = Path();
    for (var i = 0; i < count; i++) {
      final (at, way) = _round(shape, _around(shape) * i / count);
      final along = Offset.fromDirection(way, thick * 0.3);
      final across = Offset.fromDirection(way + pi / 2, thick * 0.27);
      final (a, b) = (at - along + across, at + along - across);
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    }
    canvas.drawPath(
      path,
      stroke(thick * 0.42, _pinkPale)..strokeCap = StrokeCap.round,
    );
  }

  // ---- words

  @override
  String get font => 'Grandstander';

  @override
  double get figureHeight => 0.72;

  @override
  Color get words => _ink;

  @override
  Color get lesserWords => const Color(0xFF75563E);

  @override
  Color get tooHigh => const Color(0xFFB3261E);

  @override
  Color get caret => _pink;

  @override
  Color get seed => _pink;

  // ---- what is behind everything

  @override
  Color get ground => const Color(0xFFD5E7E2);

  /// As if tissue paper were laid over it.
  @override
  Color get dimming => const Color(0xC7F7EFDF);

  @override
  void backdrop(Canvas canvas, Size size, {required bool inGame}) {
    final place = Offset.zero & size;
    // The sky is square, and fills the screen whichever way it is held.
    final across = Rect.fromCenter(
      center: place.center,
      width: size.longestSide,
      height: size.longestSide,
    );
    canvas.drawRect(
      place,
      _pictures.on('sky', across) ??
          downward(place, const Color(0xFF9CCBD8), const Color(0xFFE2EFE6)),
    );
    if (_pictures['hills'] case final hills?) {
      final width = max(size.width, 0.85 * size.height);
      final high = width * hills.height / hills.width;
      // Where there is little room, only the upper part of them is seen.
      final seen = min(high, 0.6 * size.height);
      canvas.save();
      canvas.clipRect(place);
      _pictures.draw(
        canvas,
        'hills',
        // On a narrow screen it is the part with the sun that is seen.
        Rect.fromLTWH(
          (size.width - width) * 0.92,
          size.height - seen,
          width,
          high,
        ),
      );
      canvas.restore();
    }
    // In the game it is only there to be somewhere.
    if (inGame) {
      canvas.drawRect(place, Paint()..color = const Color(0x80F7F0E2));
    }
  }

  @override
  void table(Canvas canvas, BoardLayout layout) {
    final unit = layout.card.width;
    final shape = rounded(layout.table, unit * 0.3);
    final camera = layout.camera.matrix;

    // What is under the surface: the binding, that goes round the edge of the
    // mat, as far as its side is seen from here.
    final thick = unit * 0.1;
    void below(double depth, void Function() draw) {
      canvas.save();
      canvas.transform(
        camera.multiplied(Matrix4.translationValues(0, 0, -depth)).storage,
      );
      draw();
      canvas.restore();
    }

    below(thick, () => spread(canvas, shape, unit * 0.22, _shade));
    const layers = 4;
    for (var layer = layers; layer > 0; layer--) {
      below(
        thick * layer / layers,
        () => canvas.drawRRect(
          shape,
          Paint()
            ..color = Color.lerp(
              _bindingDeep,
              const Color(0xFF335752),
              layer / layers,
            )!,
        ),
      );
    }

    canvas.save();
    canvas.transform(camera.storage);
    canvas.drawRRect(shape, Paint()..color = _binding);
    _weave(canvas, 'cotton', shape, unit * 0.4);
    final linen = shape.deflate(unit * 0.095);
    canvas.drawRRect(
      linen.shift(Offset(0, -unit * 0.006)),
      stroke(unit * 0.03, _shade.withValues(alpha: 0.35)),
    );
    canvas.drawRRect(
      linen,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.2),
          radius: 0.9,
          colors: [Color(0xFFDCC9A3), Color(0xFFC5AD80)],
        ).createShader(layout.table),
    );
    _weave(canvas, 'linen', linen, unit * 1.1);
    _sew(canvas, shape.deflate(unit * 0.05), _cream, max(0.9, unit * 0.02));

    // A line from each deck to the cards that come off it.
    for (var tier = 0; tier < tierCount; tier++) {
      final deck = layout.decks[tier];
      final cards = layout.cards[tier];
      final (wool, _) = _wools[tier];
      _sewAcross(
        canvas,
        deck.center,
        cards.last.center,
        wool,
        max(1.0, unit * 0.028),
      );
      _bay(canvas, deck, unit * CardPiece.roundness, unit, wool);
      for (final slot in cards) {
        _bay(canvas, slot, unit * CardPiece.roundness, unit, _white);
      }
    }
    for (final patron in layout.patrons) {
      _bay(
        canvas,
        patron,
        patron.shortestSide * TilePiece.roundness,
        unit,
        _white,
      );
    }
    for (var kind = 0; kind < tokenKinds; kind++) {
      _doily(
        canvas,
        layout.piles[kind].center,
        layout.token,
        kind == wildKind ? null : Resource.values[kind],
      );
    }
    canvas.restore();
  }

  /// Where a card or a tile goes: a pocket, a little larger than what goes
  /// into it, with stitches round it.
  static void _bay(
    Canvas canvas,
    Rect place,
    double corner,
    double unit,
    Color thread,
  ) {
    final room = unit * 0.05;
    final bay = rounded(place.inflate(room), corner + room);
    canvas.drawRRect(bay, Paint()..color = const Color(0xFFB79D70));
    // The far edge of it is in the shade.
    canvas.save();
    canvas.clipRRect(bay);
    canvas.drawRRect(
      bay.shift(Offset(0, unit * 0.02)).inflate(unit * 0.02),
      stroke(unit * 0.06, _shade.withValues(alpha: 0.22)),
    );
    canvas.restore();
    _sew(canvas, bay, thread, max(0.9, unit * 0.02));
  }

  /// Where a pile of tokens goes: a crocheted mat with stitches in their
  /// colour, and their shape in the middle for when there are none.
  static void _doily(Canvas canvas, Offset at, double token, Resource? kind) {
    final felt = _feltOf(kind);
    final colour = kind == Resource.white ? felt.edge : felt.main;
    final r = token / 2;
    const loops = 20;
    final lace = Path();
    final holes = Path();
    for (var i = 0; i < loops; i++) {
      final way = Offset.fromDirection(2 * pi * i / loops);
      lace.addOval(
        Rect.fromCircle(center: at + way * r * 1.13, radius: r * 0.2),
      );
      holes.addOval(
        Rect.fromCircle(center: at + way * r * 1.18, radius: r * 0.07),
      );
    }
    lace.addOval(Rect.fromCircle(center: at, radius: r * 1.16));
    canvas.drawPath(
      lace.shift(Offset(0, r * 0.06)),
      Paint()..color = _shade.withValues(alpha: 0.25),
    );
    canvas.drawPath(lace, Paint()..color = _cream);
    canvas.drawPath(holes, Paint()..color = const Color(0xFFBFA67A));
    final line = max(0.9, token * 0.04);
    _sew(
      canvas,
      rounded(Rect.fromCircle(center: at, radius: r), r),
      colour,
      line,
    );
    canvas.drawPath(
      shapeOf(
        kind,
        Rect.fromCenter(center: at, width: token * 0.62, height: token * 0.62),
      ),
      stroke(line, colour.withValues(alpha: 0.6)),
    );
  }

  // ---- the pieces

  @override
  void cardFace(Canvas canvas, Size size, GameCard card, double strip) {
    final face = Offset.zero & size;
    final w = size.width;
    final shape = rounded(face, w * CardPiece.roundness);
    final felt = _feltOf(card.bonus);
    canvas.drawRRect(
      shape,
      _pictures.on(_pictureOf(card), face) ?? (Paint()..color = felt.card!),
    );
    // A label is sewn over the top of it. The button on it is of the colour of
    // the card, so the label is of another.
    final foot = max(1.0, w * 0.015) + strip;
    final label = RRect.fromRectAndCorners(
      Rect.fromLTRB(0, 0, w, foot),
      topLeft: shape.tlRadius,
      topRight: shape.trRadius,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, foot, w, w * 0.02),
      Paint()..color = _shade.withValues(alpha: 0.3),
    );
    canvas.drawRRect(label, Paint()..color = felt.strip);
    _weave(canvas, 'cotton', label, w * 0.42);
    final thread = card.bonus == Resource.white ? _white : felt.main;
    for (final y in [w * 0.032, foot - w * 0.032]) {
      _sewAcross(
        canvas,
        Offset(w * 0.045, y),
        Offset(w * 0.955, y),
        thread,
        w * 0.016,
        raised: false,
      );
    }
    final line = max(0.75, w * 0.01);
    canvas.drawRRect(
      shape.deflate(line / 2),
      stroke(line, _shade.withValues(alpha: 0.3)),
    );
  }

  @override
  void cardBack(Canvas canvas, Size size, int tier) {
    final face = Offset.zero & size;
    final shape = rounded(face, size.width * CardPiece.roundness);
    final (wool, _) = _wools[tier - 1];
    final picture = _pictures.on('back-$tier', face);
    canvas.drawRRect(shape, picture ?? (Paint()..color = wool));
    final line = max(1.0, size.width * 0.02);
    canvas.drawRRect(
      shape.deflate(line / 2),
      stroke(line, _shade.withValues(alpha: 0.35)),
    );
    if (picture != null) return;
    final dot = size.width * 0.2;
    for (var i = 0; i < tier; i++) {
      canvas.drawCircle(
        Offset(
          size.width / 2 + (i - (tier - 1) / 2) * dot * 1.3,
          size.height / 2,
        ),
        dot / 2,
        Paint()..color = _cream,
      );
    }
  }

  @override
  void heldCardBack(Canvas canvas, Size size, int tier) {
    final face = Offset.zero & size;
    final w = size.width;
    final shape = rounded(face, w * 0.13);
    final (wool, pale) = _wools[tier - 1];
    final line = max(1.0, w * 0.06);
    canvas.drawRRect(shape, Paint()..color = wool);
    canvas.drawRRect(shape.deflate(line / 2), stroke(line, pale));
    final dot = w * 0.2;
    for (var i = 0; i < tier; i++) {
      canvas.drawCircle(
        Offset(
          line + w * 0.1 + dot * 0.65,
          size.height / 2 + (i - (tier - 1) / 2) * dot * 1.3,
        ),
        dot / 2,
        Paint()..color = _white,
      );
    }
  }

  @override
  void patronTile(
    Canvas canvas,
    Size size,
    Patron patron, {
    required bool chosen,
  }) {
    final face = Offset.zero & size;
    final shape = rounded(face, size.width * TilePiece.roundness);
    canvas.drawRRect(
      shape,
      _pictures.on('patron-${patron.id}', face) ??
          (Paint()..color = const Color(0xFFC9CFA6)),
    );
    final line = max(0.75, size.width * 0.01);
    canvas.drawRRect(
      shape.deflate(line / 2),
      stroke(line, _shade.withValues(alpha: 0.35)),
    );
    if (chosen) _cord(canvas, shape, max(3, size.width * 0.05));
  }

  @override
  void token(Canvas canvas, Size size, Resource? resource) {
    final face = Offset.zero & size;
    if (_pictures.on('token-${resource?.name ?? 'wild'}', face)
        case final picture?) {
      canvas.drawOval(face, picture);
      return;
    }
    final felt = _feltOf(resource);
    canvas.drawOval(face, Paint()..color = felt.token.$1);
    canvas.drawOval(
      face.deflate(size.width * 0.13),
      Paint()
        ..color = resource == Resource.white
            ? felt.strip
            : const Color(0xFFEFE4CD),
    );
    canvas.drawPath(
      shapeOf(resource, face.deflate(size.width * 0.18)),
      Paint()..color = felt.main,
    );
  }

  /// The stitches round the edge go on down the side, which is in the shade.
  /// There are as many of them as on the picture of the face.
  @override
  Paint tokenSide(Resource? resource, Rect face) {
    final (felt, bright) = _feltOf(resource).token;
    final thread = Color.lerp(bright, felt, 0.5)!;
    const stitches = 24;
    return Paint()
      ..shader = ui.Gradient.sweep(
        face.center,
        [felt, felt, thread, thread, felt, felt],
        const [0, 0.4, 0.4, 0.6, 0.6, 1],
        TileMode.repeated,
        0,
        2 * pi / stitches,
      );
  }

  @override
  Color get cardSide => const Color(0xFFE2D3B4);

  @override
  Color get deckLine => const Color(0xFFA88C64);

  @override
  Color get tileSide => const Color(0xFFDCCBA8);

  @override
  Lettering get cardPoints => (colour: _ink, line: _cream);

  @override
  Lettering get tilePoints => (colour: _ink, line: _white);

  // ---- the symbols

  /// How much of the picture of a button the button itself takes up: the rest
  /// is left to its shadow.
  static const double _sewnOn = 0.84;

  @override
  void emblem(Canvas canvas, Size size, Resource resource) {
    final place = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width / _sewnOn,
      height: size.height / _sewnOn,
    );
    if (_pictures.draw(canvas, 'button-${resource.name}', place)) return;
    final felt = _feltOf(resource);
    final shape = shapeOf(resource, Offset.zero & size);
    canvas.drawPath(shape, Paint()..color = felt.main);
    canvas.drawPath(shape, stroke(max(0.75, size.width * 0.05), felt.thread));
  }

  @override
  void dot(Canvas canvas, Size size, Resource? resource, {required bool lit}) =>
      _counter(canvas, size, size.shortestSide / 2, resource, lit: lit);

  @override
  void chip(Canvas canvas, Size size, Resource resource, {required bool lit}) =>
      _counter(canvas, size, size.shortestSide * 0.2, resource, lit: lit);

  /// A piece of felt that something is counted on. Where there is nothing to
  /// count only the stitches are there, that it would be sewn on with.
  static void _counter(
    Canvas canvas,
    Size size,
    double corner,
    Resource? resource, {
    required bool lit,
  }) {
    final s = size.shortestSide;
    final felt = _feltOf(resource);
    final shape = rounded(Offset.zero & size, corner);
    if (!lit) {
      final thread = resource == Resource.white ? felt.edge : felt.main;
      final line = max(1.0, s * 0.06);
      canvas.drawRRect(
        shape.deflate(line),
        Paint()..color = thread.withValues(alpha: 0.08),
      );
      _sew(
        canvas,
        shape.deflate(line),
        thread.withValues(alpha: 0.55),
        line,
        long: 2.2,
        raised: false,
      );
      return;
    }
    canvas.drawRRect(shape, Paint()..color = felt.edge);
    final cloth = shape.deflate(max(0.75, s * 0.045));
    canvas.drawRRect(cloth, Paint()..color = felt.main);
    _sew(
      canvas,
      cloth.deflate(s * 0.065),
      felt.thread,
      max(0.7, s * 0.04),
      raised: false,
    );
  }

  @override
  Lettering count(Resource? resource, {required bool lit}) {
    if (!lit) return (colour: const Color(0xFF9A8068), line: null);
    final felt = _feltOf(resource);
    return (colour: felt.ink, line: felt.deep);
  }

  @override
  void anyTokens(Canvas canvas, Size size) {
    final r = size.height / 2;
    for (var i = 0; i < 3; i++) {
      final at = Offset(r + size.height * 0.35 * i, r);
      final whole = rounded(Rect.fromCircle(center: at, radius: r), r);
      canvas.drawRRect(whole, Paint()..color = _cream);
      final cloth = whole.deflate(r * 0.1);
      canvas.drawRRect(cloth, Paint()..color = const Color(0xFF9B7A58));
      _sew(canvas, cloth.deflate(r * 0.15), _cream, r * 0.1, raised: false);
      canvas.drawCircle(at, r * 0.52, Paint()..color = _cream);
    }
  }

  @override
  void label(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(at, r, Paint()..color = _thread);
    canvas.drawCircle(at, r * 0.88, Paint()..color = _white);
  }

  @override
  Lettering get labelInk => (colour: _ink, line: null);

  // ---- the hands

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) {
    final shape = rounded(Offset.zero & size, 9);
    spread(
      canvas,
      shape.shift(const Offset(0, 1.5)),
      5,
      _shade,
      strength: 0.35,
    );
    canvas.drawRRect(
      shape,
      Paint()..color = marked ? const Color(0xFFFFEFF0) : _cream,
    );
    _weave(canvas, 'cotton', shape, 42);
    if (marked) {
      _cord(canvas, shape.deflate(1), 4.5);
    } else {
      _sew(canvas, shape.deflate(3), _thread, 1.1);
    }
  }

  @override
  void points(
    Canvas canvas,
    Size size, {
    required double corner,
    required bool marked,
  }) {
    final place = Offset.zero & size;
    final shape = rounded(place, corner);
    canvas.drawRRect(
      shape.shift(const Offset(0, 1)),
      Paint()..color = _shade.withValues(alpha: 0.35),
    );
    canvas.drawRRect(shape, downward(place, _leather, _leatherDeep));
    final s = size.shortestSide;
    _sew(
      canvas,
      shape.deflate(s * 0.075),
      const Color(0xFFE3B988),
      max(0.8, s * 0.035),
      raised: false,
    );
  }

  @override
  Lettering get handPoints => (colour: const Color(0xFFFFF3DC), line: null);

  @override
  void sign(Canvas canvas, Size size) {
    final shape = rounded(Offset.zero & size, size.height * 0.16);
    canvas.drawRRect(
      shape.shift(const Offset(0, 1)),
      Paint()..color = _shade.withValues(alpha: 0.35),
    );
    canvas.drawRRect(shape, Paint()..color = _white);
    canvas.drawRRect(shape.deflate(0.5), stroke(1, _thread));
  }

  @override
  Widget avatar(
    int avatar, {
    required double across,
    required double fill,
    required bool marked,
  }) => Drawn(
    (_, canvas, size) => _toy(canvas, size, avatar, marked: marked),
    of: (avatar, marked),
  );

  /// How far the picture of a hoop goes, from its middle, when the wood goes
  /// as far as one.
  static const double _hoop = 1.16;

  /// One of the toys before its cotton, which is held in a hoop. That has pink
  /// wool wound round it when it is marked.
  void _toy(Canvas canvas, Size size, int avatar, {required bool marked}) {
    final at = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final (name, ground) = _toys[avatar];
    final cloth = Rect.fromCircle(center: at, radius: r * 0.92);
    if (_pictures.on('avatar-$name', cloth) case final picture?) {
      canvas.drawOval(cloth, picture);
    } else {
      // Some toy, if not this one.
      canvas.drawOval(cloth, Paint()..color = ground);
      final fur = Paint()..color = const Color(0xFFB98A5E);
      for (final side in const [-1, 1]) {
        canvas.drawCircle(at.translate(side * r * 0.4, -r * 0.4), r * 0.2, fur);
      }
      canvas.drawCircle(at, r * 0.55, fur);
      for (final side in const [-1, 1]) {
        canvas.drawCircle(
          at.translate(side * r * 0.2, -r * 0.05),
          r * 0.09,
          Paint()..color = _ink,
        );
      }
    }
    if (_pictures.draw(
      canvas,
      marked ? 'hoop-marked' : 'hoop-plain',
      Rect.fromCircle(center: at, radius: r * _hoop),
    )) {
      return;
    }
    canvas.drawCircle(
      at,
      r * 0.94,
      stroke(r * 0.12, marked ? _pink : const Color(0xFFD9AB6C)),
    );
  }

  // ---- what the players use

  @override
  void button(Canvas canvas, Size size, {required bool strong}) {
    final place = Offset.zero & size;
    final high = size.height;
    final shape = rounded(place, high * 0.24);
    final top = rounded(
      Rect.fromLTRB(0, 0, size.width, high * 0.94),
      high * 0.24,
    );
    spread(canvas, shape.shift(const Offset(0, 1.5)), 4, _shade, strength: 0.4);
    canvas.drawRRect(shape, Paint()..color = strong ? _pinkDeep : _denimDeep);
    if (strong) {
      // Of felt, and stuffed.
      canvas.drawRRect(
        top,
        downward(place, const Color(0xFFE05391), const Color(0xFFCF3B80)),
      );
    } else {
      canvas.drawRRect(top, Paint()..color = _denim);
      _weave(canvas, 'twill', top, 36);
    }
    final line = max(1.0, high * 0.032);
    _sew(
      canvas,
      top.deflate(max(2.5, high * 0.075)),
      strong ? const Color(0xFFFFD3E6) : _orange,
      line,
    );
  }

  @override
  Color buttonInk({required bool strong}) => _white;

  @override
  Color buttonGround({required bool strong}) =>
      strong ? const Color(0xFFD8458A) : _denim;

  @override
  void cornerButton(Canvas canvas, Size size) {
    final shape = rounded(Offset.zero & size, 9);
    spread(canvas, shape.shift(const Offset(0, 1.5)), 4, _shade, strength: 0.4);
    canvas.drawRRect(shape, Paint()..color = _denim);
    _weave(canvas, 'twill', shape, 36);
    _sew(canvas, shape.deflate(3), _orange, 1.1);
  }

  @override
  Color get cornerInk => _white;

  @override
  void sheet(Canvas canvas, Size size, {required double corner}) {
    final shape = rounded(Offset.zero & size, corner);
    spread(canvas, shape.shift(const Offset(0, 3)), 14, _shade, strength: 0.35);
    canvas.drawRRect(shape, Paint()..color = _binding);
    _weave(canvas, 'cotton', shape, 42);
    final wide = min(6.0, size.shortestSide * 0.06);
    final cloth = shape.deflate(wide);
    canvas.drawRRect(cloth, stroke(1.5, _shade.withValues(alpha: 0.25)));
    canvas.drawRRect(cloth, Paint()..color = _cream);
    _weave(canvas, 'cotton', cloth, 42);
    _sew(canvas, shape.deflate(wide / 2), _cream, max(0.8, wide * 0.22));
  }

  @override
  InputDecoration nameBox(String label) => InputDecoration(
    labelText: label,
    labelStyle: TextStyle(color: lesserWords),
    // Half of it is over the edge of the box, before whatever there is to be
    // seen there.
    floatingLabelStyle: TextStyle(
      color: lesserWords,
      shadows: [
        for (var i = 0; i < 4; i++) const Shadow(color: _white, blurRadius: 5),
      ],
    ),
    fillColor: _white,
    border: _nameFrame(1.5, _thread),
    enabledBorder: _nameFrame(1.5, _thread),
    disabledBorder: _nameFrame(1.5, _thread),
    focusedBorder: _nameFrame(2.5, _pink),
  );

  static InputBorder _nameFrame(double width, Color colour) =>
      OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide(color: colour, width: width),
      );

  /// Where the letters are in the picture of the name, but for the ball of
  /// wool over one of them and the thread under them all, and how large they
  /// would be as letters of the font.
  static const Rect _letters = Rect.fromLTRB(38, 96, 867, 248);
  static const double _lettersSize = 204;

  @override
  Widget title(double size, {Alignment alignment = Alignment.center}) =>
      PictureOfName(
        _pictures['title'],
        letters: _letters,
        scale: size / _lettersSize,
        size: size,
        alignment: alignment,
      );
}

/// The colours of what is made of the felt of one resource.
@immutable
class _Felt {
  const _Felt({
    required this.main,
    required this.edge,
    required this.deep,
    required this.thread,
    required this.token,
    this.card,
    this.strip = const Color(0xFFF7ECD6),
    this.ink = const Color(0xFFFFFAF0),
  });

  /// Its own colour, the line round a symbol, and the thread on that.
  final Color main, edge, thread;

  /// The line round a figure on it, which is written in [ink].
  final Color deep, ink;

  /// The rim of a token and the thread round that, as they are on the picture.
  final (Color, Color) token;

  /// The ground of the cards that give it, if there are any, and the label
  /// over the top of those.
  final Color? card;
  final Color strip;
}
