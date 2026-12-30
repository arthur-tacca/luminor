import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../game/game.dart';
import '../clusters.dart';
import '../shade.dart';
import '../shapes.dart';
import '../solids.dart';
import 'brushes.dart';
import 'look.dart';
import 'pictures.dart';

/// What [Plunder] and [Bazaar] have in common. Their tokens are no chips. Each
/// is a vessel that stands on the table, beside the others of its kind: it has
/// the shape of its resource, and is full of what the players are after.
///
/// All the pictures are made by the scripts in tool/art. What is drawn here is
/// what has to fit whatever size it gets: the edge of the table, the panels, the
/// buttons to press, and the symbols that count things. A look says what colours
/// all of that has, and which pictures there are.
abstract class VesselLook extends Look {
  VesselLook(this.pictures);

  final Pictures pictures;

  /// What is on the cards, by tier. There is a picture of each in the light of
  /// every resource.
  List<List<String>> get scenes;

  /// Who the players can be, each with the colour behind them. What a player has
  /// is a place in this list, so new ones go to the end.
  List<(String, Color)> get faces;

  /// Those of them who have something that goes over the ring they are in, and a
  /// little beyond that. There is a picture of it alone.
  Set<String> get overRing => const {};

  /// The colours of a resource, or of the wild token.
  Ware wareOf(Resource? resource);

  /// The colours of everything else.
  Finish get finish;

  /// The plain colour nearest to the back of a card, by its tier.
  List<Color> get backs;

  /// The names of the pictures that only this one has.
  List<String> get ownPictures => const [];

  /// The cards that give the same bonus follow one another in each tier, so
  /// this shares the pictures out evenly.
  String _pictureOf(GameCard card) {
    final these = scenes[card.tier - 1];
    return 'card-${these[card.id % these.length]}-${card.bonus.name}';
  }

  /// From where there are pictures of a kind of token, each by its [Camera.leanAt].
  /// (These are the places in tool/art that they are made for, SEEN.) They are named
  /// by their number, but for the first.
  List<Offset> seenFrom(Resource? resource);

  /// How many pictures there are of each, from open to shut.
  int lidsOf(Resource? resource) => 1;

  static String _tokenOf(Resource? resource, int view, int lid) =>
      'token-${resource?.name ?? 'wild'}'
      '${view == 0 ? '' : '-$view'}${lid == 0 ? '' : '-lid$lid'}';

  /// The one that is made for a place nearest to where the token is seen from.
  int _viewFor(Resource? resource, Offset lean) {
    var best = 0;
    final views = seenFrom(resource);
    for (final (i, view) in views.indexed) {
      if ((view - lean).distance < (views[best] - lean).distance) best = i;
    }
    return best;
  }

  @override
  Future<void> load() => pictures.fetch([
    'far-wide',
    'far-tall',
    'table',
    'sheet',
    'title',
    'pile',
    'frame-marked',
    ...ownPictures,
    for (final (face, _) in faces) 'avatar-$face',
    for (final face in overRing) 'over-$face',
    for (final kind in [...Resource.values, null])
      for (var view = 0; view < seenFrom(kind).length; view++)
        for (var lid = 0; lid < lidsOf(kind); lid++) _tokenOf(kind, view, lid),
    for (final resource in Resource.values) ...[
      'emblem-${resource.name}',
      for (final scene in scenes.expand((tier) => tier))
        'card-$scene-${resource.name}',
    ],
    for (var tier = 1; tier <= tierCount; tier++) 'back-$tier',
    for (var patron = 1; patron <= 10; patron++) 'patron-$patron',
  ]);

  // ---- words

  @override
  Color get words => finish.words;

  @override
  Color get lesserWords => finish.lesserWords;

  @override
  Color get caret => finish.markPale;

  @override
  Color get seed => finish.mark;

  // ---- what is behind everything

  /// Which part of the distance is seen where the screen has another shape than
  /// the picture.
  Alignment get farFrom => Alignment.center;

  @override
  void backdrop(Canvas canvas, Size size, {required bool inGame}) {
    final place = Offset.zero & size;
    if (inGame) {
      beyond(canvas, place);
      return;
    }
    final name = size.width >= size.height ? 'far-wide' : 'far-tall';
    final far = pictures[name];
    if (far == null) {
      canvas.drawRect(place, downward(place, finish.farTop, finish.farFoot));
      return;
    }
    final scale = max(size.width / far.width, size.height / far.height);
    final whole = Size(far.width * scale, far.height * scale);
    canvas.drawRect(
      place,
      pictures.on(name, farFrom.inscribe(whole, place)) ?? Paint(),
    );
  }

  /// What is seen beyond the edge of the table, from right above, if that has one.
  void beyond(Canvas canvas, Rect place) =>
      canvas.drawRect(place, Paint()..color = ground);

  // ---- the tokens

  /// How high a vessel is, and one for the wild tokens.
  Stature get stature;
  Stature get wildStature;

  @override
  Stature statureOf(Resource? resource) =>
      resource == null ? wildStature : stature;

  /// The outline of the wild token.
  Path wildOutline(Rect face);

  /// The picture that is taken for a place is made for one near by.
  @override
  Offset vesselLean(Resource? resource, Offset lean) =>
      seenFrom(resource)[_viewFor(resource, lean)];

  final Map<(Resource?, double), Shade> _shades = {};

  @override
  Shade tokenShade(Resource? resource, {double open = 1}) =>
      _shades[(resource, open)] ??= Shade(solid(resource, open: open));

  /// What a vessel is like as a solid thing, by its corners: how far they are from the
  /// middle of its foot, and how high up, in widths of a token. If it has hollows, that
  /// is in several parts that have none.
  List<List<Corner>> solid(Resource? resource, {required double open});

  /// Corners all round a vessel at some height, where it is as wide as at its rim but for
  /// so much [less] on every side.
  List<Corner> ring(Resource? resource, double high, {double less = 0}) {
    final outline = vesselOutline(const Size.square(1), resource);
    final across = 1 - 2 * less;
    return Shade.ring(
      outline.transform(
        (Matrix4.diagonal3Values(
          across,
          across,
          1,
        )..translateByDouble(-0.5, -0.5, 0, 1)).storage,
      ),
      high,
    );
  }

  /// How much larger the shape of a vessel is than it is on a flat token
  /// (SIZE in tool/art/vessels.py).
  static const Map<Resource, double> _sizes = {
    Resource.white: 1.16,
    Resource.blue: 1.12,
    Resource.green: 1.14,
    Resource.red: 1.16,
    Resource.black: 1.13,
  };

  @override
  Path vesselOutline(Size size, Resource? resource) {
    final face = Offset.zero & size;
    if (resource == null) return wildOutline(face);
    final r = face.width / 2 * _sizes[resource]!;
    if (resource != Resource.white) {
      return shapeOf(resource, Rect.fromCircle(center: face.center, radius: r));
    }
    // It is rounder at its corners than the flat one, for as much to go in.
    final path = Path();
    for (final corner in const [-90, 30, 150]) {
      path.arcTo(
        Rect.fromCircle(
          center:
              face.center + Offset.fromDirection(corner * pi / 180, r * 0.69),
          radius: r * 0.3,
        ),
        (corner - 60) * pi / 180,
        120 * pi / 180,
        false,
      );
    }
    return tilted(path..close(), resource, face.center);
  }

  @override
  void vessel(
    Canvas canvas,
    Size size,
    Resource? resource, {
    required Offset lean,
    required double open,
  }) {
    final w = size.width;
    final lid = ((1 - open) * (lidsOf(resource) - 1)).round();
    // How far the pictures go (ROOM in tool/art/vessels.py).
    final place = Rect.fromLTRB(
      Look.vesselReach.left * w,
      Look.vesselReach.top * w,
      Look.vesselReach.right * w,
      Look.vesselReach.bottom * w,
    );
    final name = _tokenOf(resource, _viewFor(resource, lean), lid);
    if (pictures.draw(canvas, name, place)) return;
    final ware = wareOf(resource);
    final outline = vesselOutline(size, resource);
    canvas.drawPath(outline, Paint()..color = finish.vessel);
    canvas.drawPath(outline, stroke(w * 0.03, finish.edgeDeep));
    canvas.save();
    canvas.translate(w * 0.12, w * 0.12);
    canvas.scale(0.76);
    canvas.drawPath(outline, Paint()..color = ware.main);
    canvas.restore();
  }

  /// Only for whoever asks for the face of a token: none of these has one.
  @override
  void token(Canvas canvas, Size size, Resource? resource) => canvas.drawOval(
    Offset.zero & size,
    tokenSide(resource, Offset.zero & size),
  );

  @override
  Paint tokenSide(Resource? resource, Rect face) =>
      Paint()..color = wareOf(resource).main;

  // ---- the cards and the tiles

  @override
  void cardFace(Canvas canvas, Size size, GameCard card, double strip) {
    final face = Offset.zero & size;
    final w = size.width;
    final shape = rounded(face, w * CardPiece.roundness);
    final ware = wareOf(card.bonus);
    canvas.drawRRect(
      shape,
      pictures.on(_pictureOf(card), face) ?? (Paint()..color = ware.card),
    );
    final foot = max(1.0, w * 0.015) + strip;
    canvas.drawRect(
      Rect.fromLTWH(0, foot, w, w * 0.05),
      downward(
        Rect.fromLTWH(0, foot, w, w * 0.05),
        finish.shade.withValues(alpha: 0.5),
        finish.shade.withValues(alpha: 0),
      ),
    );
    final top = RRect.fromRectAndCorners(
      Rect.fromLTRB(0, 0, w, foot),
      topLeft: shape.tlRadius,
      topRight: shape.trRadius,
    );
    canvas.drawRRect(top, downward(top.outerRect, ware.strip, ware.stripFoot));
    final line = max(1.0, w * 0.022);
    canvas.drawRect(
      Rect.fromLTWH(0, foot - line, w, line),
      Paint()..color = finish.metal,
    );
    final edge = max(0.75, w * 0.012);
    canvas.drawRRect(shape.deflate(edge / 2), stroke(edge, ware.edge));
  }

  @override
  void cardBack(Canvas canvas, Size size, int tier) {
    final face = Offset.zero & size;
    final w = size.width;
    final shape = rounded(face, w * CardPiece.roundness);
    final picture = pictures.on('back-$tier', face);
    canvas.drawRRect(shape, picture ?? (Paint()..color = backs[tier - 1]));
    final line = max(0.75, w * 0.015);
    canvas.drawRRect(
      shape.deflate(line / 2),
      stroke(line, finish.shade.withValues(alpha: 0.45)),
    );
    if (picture != null) return;
    _dots(canvas, size.center(Offset.zero), const Offset(1, 0), w * 0.2, tier);
  }

  void _dots(Canvas canvas, Offset middle, Offset way, double dot, int count) {
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(
        middle + way * ((i - (count - 1) / 2) * dot * 1.3),
        dot / 2,
        Paint()..color = finish.stud,
      );
    }
  }

  @override
  void heldCardBack(Canvas canvas, Size size, int tier) {
    final w = size.width;
    final shape = rounded(Offset.zero & size, w * 0.13);
    final line = max(1.0, w * 0.06);
    canvas.drawRRect(shape, Paint()..color = backs[tier - 1]);
    canvas.drawRRect(shape.deflate(line / 2), stroke(line, finish.metal));
    final dot = w * 0.2;
    _dots(
      canvas,
      Offset(line + w * 0.1 + dot * 0.65, size.height / 2),
      const Offset(0, 1),
      dot,
      tier,
    );
  }

  @override
  void patronTile(
    Canvas canvas,
    Size size,
    Patron patron, {
    required bool chosen,
  }) {
    final face = Offset.zero & size;
    final w = size.width;
    final shape = rounded(face, w * TilePiece.roundness);
    canvas.drawRRect(
      shape,
      pictures.on('patron-${patron.id}', face) ??
          (Paint()..color = finish.vessel),
    );
    final line = max(0.75, w * 0.01);
    canvas.drawRRect(
      shape.deflate(line / 2),
      stroke(line, finish.shade.withValues(alpha: 0.6)),
    );
    if (chosen) marking(canvas, shape, max(3, w * 0.05));
  }

  /// What is chosen, or whose turn it is, has a line [thick] in the one colour
  /// that marks such things round it, and shines with it.
  void marking(Canvas canvas, RRect shape, double thick) {
    canvas.drawRRect(shape.deflate(thick / 2), stroke(thick, finish.mark));
    canvas.drawRRect(
      shape.deflate(thick / 2),
      stroke(thick * 0.3, finish.markPale),
    );
  }

  @override
  Color get cardSide => const Color(0xFFE4D5B2);

  @override
  Color get deckLine => const Color(0xFFA38C62);

  @override
  Color get tileSide => finish.vessel;

  @override
  Lettering get cardPoints => (colour: finish.points, line: finish.shade);

  @override
  Lettering get tilePoints => (colour: finish.points, line: finish.shade);

  // ---- the symbols

  /// How much of the picture of a vessel the shape of it takes up that has the
  /// place of the symbol: it is a little larger (EMBLEM in tool/art).
  static const double _shown = 1.24;

  @override
  void emblem(Canvas canvas, Size size, Resource resource) {
    final place = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 * _shown,
    );
    if (pictures.draw(canvas, 'emblem-${resource.name}', place)) return;
    final ware = wareOf(resource);
    final shape = shapeOf(resource, Offset.zero & size);
    canvas.drawPath(shape, Paint()..color = ware.main);
    canvas.drawPath(shape, stroke(max(0.75, size.width * 0.05), ware.edge));
  }

  @override
  void dot(Canvas canvas, Size size, Resource? resource, {required bool lit}) =>
      _counter(canvas, size, size.shortestSide / 2, resource, lit: lit);

  @override
  void chip(Canvas canvas, Size size, Resource resource, {required bool lit}) =>
      _counter(canvas, size, size.shortestSide * 0.2, resource, lit: lit);

  /// Something small, painted in the colour of what is counted, with a line
  /// round it. Where there is nothing to count it is only an empty place.
  void _counter(
    Canvas canvas,
    Size size,
    double corner,
    Resource? resource, {
    required bool lit,
  }) {
    final s = size.shortestSide;
    final ware = wareOf(resource);
    final shape = rounded(Offset.zero & size, corner);
    final line = max(0.75, s * 0.055);
    if (!lit) {
      canvas.drawRRect(shape, Paint()..color = const Color(0x40000000));
      canvas.drawRRect(
        shape.deflate(line / 2),
        stroke(line, ware.pale.withValues(alpha: 0.42)),
      );
      return;
    }
    canvas.drawRRect(shape, Paint()..color = ware.edge);
    _face(canvas, shape.deflate(line), ware.main);
  }

  /// What the number is on. The light falls on it from above.
  static void _face(Canvas canvas, RRect face, Color colour) {
    canvas.drawRRect(face, Paint()..color = colour);
    canvas.drawRRect(
      face,
      Paint()
        ..shader = ui.Gradient.linear(
          face.outerRect.topCenter,
          face.outerRect.bottomCenter,
          const [Color(0x3DFFFFFF), Color(0x00FFFFFF), Color(0x2E000000)],
          const [0, 0.4, 1],
        ),
    );
  }

  @override
  Lettering count(Resource? resource, {required bool lit}) {
    if (!lit) {
      return (colour: finish.lesserWords.withValues(alpha: 0.75), line: null);
    }
    final ware = wareOf(resource);
    return (colour: ware.ink, line: ware.line);
  }

  @override
  void anyTokens(Canvas canvas, Size size) {
    if (pictures.draw(canvas, 'pile', Offset.zero & size)) return;
    final r = size.height / 2;
    for (var i = 0; i < 3; i++) {
      final at = Offset(r + size.height * 0.35 * i, r);
      canvas.drawCircle(at, r, Paint()..color = finish.edgeDeep);
      canvas.drawCircle(at, r * 0.88, Paint()..color = finish.vessel);
    }
  }

  /// It looks like what a card costs. As it lies over vessels of the same colour, there is
  /// a pale line round it, and a thin dark one round that.
  @override
  void label(Canvas canvas, Size size, Resource? resource) =>
      _label(canvas, size, wareOf(resource).main);

  @override
  Lettering labelInk(Resource? resource) => count(resource, lit: true);

  /// The same in the colour that the backs of those cards have. If it is not round, its
  /// corners are.
  @override
  void deckLabel(Canvas canvas, Size size, int tier) => _label(
    canvas,
    size,
    backs[tier - 1],
    corner: size.width * (deckLabelShape == 1 ? 0.5 : 0.2),
  );

  @override
  Lettering deckLabelInk(int tier) => (colour: finish.words, line: null);

  void _label(Canvas canvas, Size size, Color colour, {double? corner}) {
    final wide = size.width;
    final all = rounded(Offset.zero & size, corner ?? wide / 2);
    canvas.drawRRect(all, Paint()..color = finish.shade);
    canvas.drawRRect(all.deflate(wide * 0.03), Paint()..color = finish.words);
    _face(canvas, all.deflate(wide * 0.085), colour);
  }

  // ---- the hands

  /// How wide the picture is that boards are made of.
  static const double _boardAcross = 150;

  /// A piece of what the hands and the buttons are of.
  void board(Canvas canvas, RRect shape) {
    canvas.drawRRect(shape, Paint()..color = finish.board);
    final place = shape.outerRect;
    if (pictures.repeated('board', place.topLeft, _boardAcross)
        case final grain?) {
      canvas.drawRRect(shape, grain);
    }
    canvas.drawRRect(
      shape,
      downward(place, const Color(0x1FFFFFFF), const Color(0x33000000)),
    );
  }

  /// A line of metal along the edge of something.
  void edging(Canvas canvas, RRect shape, double thick) {
    canvas.drawRRect(
      shape.deflate(thick / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thick
        ..shader = ui.Gradient.linear(
          shape.outerRect.topLeft,
          shape.outerRect.bottomLeft,
          [finish.metalPale, finish.metal, finish.metalDeep],
          const [0, 0.35, 1],
        ),
    );
  }

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) {
    final shape = rounded(Offset.zero & size, 9);
    if (marked) {
      spread(canvas, shape, 11, finish.mark, strength: 0.95);
    } else {
      spread(canvas, shape, 5, finish.shade, strength: 0.6, down: 1.5);
    }
    board(canvas, shape);
    if (marked) {
      canvas.drawRRect(
        shape,
        Paint()..color = finish.mark.withValues(alpha: 0.2),
      );
      marking(canvas, shape, 3.5);
    } else {
      edging(canvas, shape, 1.3);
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
      shape,
      downward(place, finish.boardDeep, const Color(0xFF0B0604)),
    );
    edging(canvas, shape, max(1.0, size.shortestSide * 0.04));
  }

  @override
  Lettering get handPoints => (colour: finish.points, line: null);

  @override
  void sign(Canvas canvas, Size size) {
    final shape = rounded(Offset.zero & size, size.height * 0.2);
    canvas.drawRRect(
      shape.shift(const Offset(0, 1)),
      Paint()..color = finish.shade.withValues(alpha: 0.5),
    );
    canvas.drawRRect(shape, Paint()..color = finish.boardDeep);
    edging(canvas, shape, 1);
  }

  @override
  Widget avatar(
    int avatar, {
    required double across,
    required double fill,
    required bool marked,
  }) => Drawn(
    (_, canvas, size) => _portrait(canvas, size, avatar, marked: marked),
    of: (avatar, marked),
  );

  /// How far the picture of a frame goes, from its middle, when a player has a
  /// circle as large as one (PORT in plunder.py and bazaar.py, in tool/art).
  static const double _frame = 1.16;

  /// The same for the picture of what goes over a ring (OVER in plunder.py).
  static const double _over = 1.3;

  /// One of the players in their frame.
  void _portrait(Canvas canvas, Size size, int avatar, {required bool marked}) {
    final at = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final (name, ground) = faces[avatar];
    final behind = Rect.fromCircle(center: at, radius: r * 0.92);
    if (marked) {
      spread(
        canvas,
        rounded(Rect.fromCircle(center: at, radius: r), r),
        r * 0.3,
        finish.mark,
        strength: 0.9,
      );
    }
    final picture = pictures.on('avatar-$name', behind);
    if (picture != null) {
      canvas.drawOval(behind, picture);
    } else {
      // Somebody, if not this one.
      canvas.drawOval(behind, Paint()..color = ground);
      final someone = Paint()..color = finish.edgeDeep;
      canvas.drawCircle(at.translate(0, -r * 0.12), r * 0.36, someone);
      canvas.save();
      canvas.clipPath(Path()..addOval(behind));
      canvas.drawCircle(at.translate(0, r * 0.95), r * 0.62, someone);
      canvas.restore();
    }
    frame(canvas, at, r, marked: marked);
    if (picture != null && overRing.contains(name)) {
      final place = Rect.fromCircle(center: at, radius: r * _over);
      pictures.draw(canvas, 'over-$name', place);
    }
  }

  /// What goes round one of the players, on a disc that has the radius [r].
  void frame(Canvas canvas, Offset at, double r, {required bool marked}) {
    if (pictures.draw(
      canvas,
      marked ? 'frame-marked' : 'frame-plain',
      Rect.fromCircle(center: at, radius: r * _frame),
    )) {
      return;
    }
    canvas.drawCircle(
      at,
      r * 0.94,
      stroke(r * 0.12, marked ? finish.mark : finish.metal),
    );
  }

  // ---- what the players use

  @override
  void button(Canvas canvas, Size size, {required bool strong}) {
    final high = size.height;
    final shape = rounded(Offset.zero & size, high * 0.24);
    spread(canvas, shape, 4, finish.shade, strength: 0.6, down: 1.5);
    final line = max(1.2, high * 0.04);
    if (!strong) {
      board(canvas, shape);
      edging(canvas, shape, line);
      return;
    }
    canvas.drawRRect(
      shape,
      downward(shape.outerRect, finish.markTop, finish.markDeep),
    );
    canvas.drawRRect(
      shape.deflate(line * 1.5),
      stroke(line * 0.6, finish.markPale.withValues(alpha: 0.7)),
    );
    edging(canvas, shape, line);
  }

  @override
  Color buttonInk({required bool strong}) =>
      strong ? finish.markInk : finish.words;

  @override
  Color buttonGround({required bool strong}) =>
      strong ? finish.mark : finish.board;

  @override
  void cornerButton(Canvas canvas, Size size) {
    final shape = rounded(Offset.zero & size, 9);
    spread(canvas, shape, 4, finish.shade, strength: 0.6, down: 1.5);
    board(canvas, shape);
    edging(canvas, shape, 1.3);
  }

  @override
  Color get cornerInk => finish.words;

  @override
  void sheet(Canvas canvas, Size size, {required double corner}) {
    final shape = rounded(Offset.zero & size, corner);
    spread(canvas, shape, 14, finish.shade, strength: 0.6, down: 3);
    canvas.drawRRect(shape, Paint()..color = ground);
    if (pictures.repeated('sheet', Offset.zero, 460) case final picture?) {
      canvas.drawRRect(shape, picture);
    }
    trimming(canvas, shape, min(6.0, size.shortestSide * 0.06));
  }

  /// What goes round the edge of a sheet, [wide] at the most.
  void trimming(Canvas canvas, RRect shape, double wide);

  @override
  InputDecoration nameBox(String label) => InputDecoration(
    labelText: label,
    labelStyle: TextStyle(color: finish.lesserWords),
    // Half of it is over the edge of the box, before whatever there is to be
    // seen there.
    floatingLabelStyle: TextStyle(
      color: finish.lesserWords,
      shadows: [
        for (var i = 0; i < 4; i++)
          Shadow(color: finish.boardDeep, blurRadius: 5),
      ],
    ),
    fillColor: finish.boardDeep,
    border: _nameFrame(1.3, finish.metal),
    enabledBorder: _nameFrame(1.3, finish.metal),
    disabledBorder: _nameFrame(1.3, finish.metal),
    focusedBorder: _nameFrame(2.5, finish.mark),
  );

  static InputBorder _nameFrame(double width, Color colour) =>
      OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide(color: colour, width: width),
      );

  /// Where the letters are in the picture of the name, and how large they would
  /// be as letters of the font that everything else is written in.
  Rect get titleLetters;
  double get titleSize;

  @override
  Widget title(double size, {Alignment alignment = Alignment.center}) =>
      PictureOfName(
        gameName,
        pictures['title'],
        letters: titleLetters,
        scale: size / titleSize,
        size: size,
        alignment: alignment,
      );
}

/// The colours of what has to do with one resource.
@immutable
class Ware {
  const Ware({
    required this.main,
    required this.pale,
    required this.edge,
    required this.ink,
    required this.line,
    this.card = const Color(0xFF000000),
    this.strip = const Color(0xFF000000),
    this.stripFoot = const Color(0xFF000000),
  });

  /// Its own colour, the same but light enough to be seen on something dark,
  /// and the line round a symbol or a card.
  final Color main, pale, edge;

  /// A figure on it, and the line round that.
  final Color ink, line;

  /// The ground of the cards that give it, if there are any, and the strip over
  /// the top of those.
  final Color card, strip, stripFoot;
}

/// The colours of what has to do with no resource.
@immutable
class Finish {
  const Finish({
    required this.words,
    required this.lesserWords,
    required this.points,
    required this.mark,
    required this.markTop,
    required this.markPale,
    required this.markDeep,
    required this.markInk,
    required this.metal,
    required this.metalPale,
    required this.metalDeep,
    required this.board,
    required this.boardDeep,
    required this.table,
    required this.edge,
    required this.edgeDeep,
    required this.vessel,
    required this.stud,
    required this.farTop,
    required this.farFoot,
    this.shade = const Color(0xFF140904),
  });

  final Color words, lesserWords, points;

  /// What marks the player to move, the button to press and whatever is chosen,
  /// and what is written on that.
  final Color mark, markTop, markPale, markDeep, markInk;

  /// What everything is edged with.
  final Color metal, metalPale, metalDeep;

  /// What the hands and the buttons are of.
  final Color board, boardDeep;

  /// The table and the side of it.
  final Color table, edge, edgeDeep;

  /// What the tokens are made of.
  final Color vessel;

  /// The dots on the back of a card.
  final Color stud;

  /// What is far away, high up and low down.
  final Color farTop, farFoot;

  final Color shade;
}
