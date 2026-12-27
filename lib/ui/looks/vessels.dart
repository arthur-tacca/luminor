import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../game/game.dart';
import '../arrangement.dart';
import '../board_layout.dart';
import '../clusters.dart';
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

  /// The colours of a resource, or of the wild token.
  Ware wareOf(Resource? resource);

  /// The colours of everything else.
  Finish get finish;

  /// The plain colour nearest to the back of a card, by its tier.
  List<Color> get backs;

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
    'near',
    'table',
    'board',
    'sheet',
    'title',
    'pile',
    'frame-plain',
    'frame-marked',
    for (final (face, _) in faces) 'avatar-$face',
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

  /// How wide the picture is that what is near is made of, over and over, as a
  /// share of the longer side of the screen.
  double get nearAcross => 0.62;

  /// Which part of the distance is seen where the screen has another shape than
  /// the picture.
  Alignment get farFrom => Alignment.center;

  @override
  void backdrop(Canvas canvas, Size size, {required bool inGame}) {
    final place = Offset.zero & size;
    if (inGame) {
      // Only seen beyond the edge of the table, from right above.
      final near = pictures.repeated(
        'near',
        Offset.zero,
        max(420, size.longestSide * nearAcross),
      );
      canvas.drawRect(place, near ?? (Paint()..color = ground));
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

  /// How wide the picture of the table is, in cards. It goes on for ever.
  double get tableAcross;

  @override
  void table(Canvas canvas, BoardLayout layout) {
    final unit = layout.card.width;
    final shape = rounded(layout.table, unit * 0.2);
    final camera = layout.camera.matrix;

    // What is under the surface: the edge of it, as far as that is seen from
    // here.
    final thick = unit * 0.16;
    void below(double depth, void Function() draw) {
      canvas.save();
      canvas.transform(
        camera.multiplied(Matrix4.translationValues(0, 0, -depth)).storage,
      );
      draw();
      canvas.restore();
    }

    below(thick, () {
      spread(canvas, shape, unit * 0.34, finish.shade, strength: 0.75);
    });
    const layers = 5;
    for (var layer = layers; layer > 0; layer--) {
      below(
        thick * layer / layers,
        () => canvas.drawRRect(
          shape,
          Paint()
            ..color = Color.lerp(finish.edge, finish.edgeDeep, layer / layers)!,
        ),
      );
    }

    canvas.save();
    canvas.transform(camera.storage);
    canvas.drawRRect(shape, Paint()..color = finish.table);
    if (pictures.repeated('table', layout.table.topLeft, unit * tableAcross)
        case final surface?) {
      canvas.drawRRect(shape, surface);
    }
    rim(canvas, shape, unit);
    for (var tier = 0; tier < tierCount; tier++) {
      final deck = layout.decks[tier];
      final cards = layout.cards[tier];
      row(canvas, deck.center, cards.last.center, backs[tier], unit);
      final round = unit * CardPiece.roundness;
      bay(canvas, deck, round, unit, backs[tier]);
      for (final slot in cards) {
        bay(canvas, slot, round, unit, null);
      }
    }
    for (final patron in layout.patrons) {
      final round = patron.shortestSide * TilePiece.roundness;
      bay(canvas, patron, round, unit, null);
    }
    for (var kind = 0; kind < tokenKinds; kind++) {
      mark(
        canvas,
        layout.pileToken(kind, 0).center,
        layout.token,
        kind == wildKind ? null : Resource.values[kind],
      );
    }
    canvas.restore();
  }

  /// What goes round the surface of the table, whose outline is [shape].
  void rim(Canvas canvas, RRect shape, double unit);

  /// What leads from a deck to the cards that come off it.
  void row(Canvas canvas, Offset from, Offset to, Color colour, double unit) {}

  /// Where a card or a tile goes. A deck has the [colour] of its tier.
  void bay(
    Canvas canvas,
    Rect place,
    double corner,
    double unit,
    Color? colour,
  );

  /// Where the last of a kind of token stands, for when there are none.
  void mark(Canvas canvas, Offset at, double token, Resource? kind);

  // ---- the tokens

  /// How high a vessel is, and one for the wild tokens.
  Stature get stature;
  Stature get wildStature;

  @override
  Stature statureOf(Resource? resource) =>
      resource == null ? wildStature : stature;

  /// The outline of the wild token.
  Path wildOutline(Rect face);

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
    final face = shape.deflate(line);
    canvas.drawRRect(face, Paint()..color = ware.main);
    // The light falls on it from above.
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

  @override
  void label(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(at, r, Paint()..color = finish.metal);
    canvas.drawCircle(at, r * 0.87, Paint()..color = finish.boardDeep);
  }

  @override
  Lettering get labelInk => (colour: finish.words, line: null);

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
      final under = shape.shift(const Offset(0, 1.5));
      spread(canvas, under, 5, finish.shade, strength: 0.6);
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
    if (pictures.on('avatar-$name', behind) case final picture?) {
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
    final under = shape.shift(const Offset(0, 1.5));
    spread(canvas, under, 4, finish.shade, strength: 0.6);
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
    final under = shape.shift(const Offset(0, 1.5));
    spread(canvas, under, 4, finish.shade, strength: 0.6);
    board(canvas, shape);
    edging(canvas, shape, 1.3);
  }

  @override
  Color get cornerInk => finish.words;

  @override
  void sheet(Canvas canvas, Size size, {required double corner}) {
    final shape = rounded(Offset.zero & size, corner);
    final under = shape.shift(const Offset(0, 3));
    spread(canvas, under, 14, finish.shade, strength: 0.6);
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
    required this.painted,
    this.card = const Color(0xFF000000),
    this.strip = const Color(0xFF000000),
    this.stripFoot = const Color(0xFF000000),
  });

  /// Its own colour, the same but light enough to be seen on something dark,
  /// and the line round a symbol or a card.
  final Color main, pale, edge;

  /// A figure on it, and the line round that.
  final Color ink, line;

  /// What is on the table where it goes.
  final Color painted;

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
