import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../game/game.dart';
import '../board_layout.dart';
import '../controls.dart';
import '../solids.dart';
import 'brushes.dart' show slot;
import 'look.dart';
import 'pictures.dart';

/// Two sets of printed pieces. Each uses one sheet of portraits for the
/// discs and tiles, and two sheets with three illustrations per tier each.
abstract class IllustratedLook extends Look {
  @override
  late final Pictures pictures = Pictures('assets/looks/$id');
  String get scene;
  String get illustrations;
  List<String> get extraPictures => const [];

  List<String> get pictureNames => [
    'portraits',
    'title',
    scene,
    '$scene-tall',
    illustrations,
    '$illustrations-2',
    ...extraPictures,
  ];

  @override
  Future<void> load() => pictures.fetch(pictureNames);

  Color get accent;
  Color get trim;
  Color get paper;
  Color get ink;
  Color get score;
  List<Color> get backs;
  Color pigment(Resource? resource);

  @override
  Color get seed => accent;
  @override
  Color get caret => accent;
  @override
  Color get words => paper;
  @override
  Color get dimming => const Color(0xBC050611);
  @override
  Color get tooHigh => const Color(0xFFFF785F);

  @override
  Widget title(double size, {Alignment alignment = Alignment.center}) {
    final image = pictures['title'];
    if (image == null) {
      return FitText(gameName, size: size, alignment: alignment, bold: true);
    }
    return Semantics(
      label: gameName,
      child: FittedBox(
        alignment: alignment,
        fit: BoxFit.scaleDown,
        child: RawImage(
          image: image,
          height: size * 1.38,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }

  @override
  void backdrop(Canvas canvas, Size size, {required bool inGame}) {
    final area = Offset.zero & size;
    final tall = '$scene-tall';
    final name = size.height > size.width && pictures[tall] != null
        ? tall
        : scene;
    final image = pictures[name];
    if (image == null) {
      canvas.drawRect(area, Paint()..color = ground);
      return;
    }
    final scale = max(size.width / image.width, size.height / image.height);
    // Keep the horizon near the top on wider phones.
    final panorama =
        (name == tall ? const Alignment(0, -0.68) : Alignment.center).inscribe(
          Size(image.width * scale, image.height * scale),
          area,
        );
    canvas.drawRect(area, pictures.on(name, panorama)!);
    if (inGame) {
      canvas.drawRect(
        area,
        vertical(area, [
          ground.withValues(alpha: 0.15),
          ground.withValues(alpha: 0.45),
          ground.withValues(alpha: 0.85),
        ]),
      );
    }
  }

  static Paint line(Color colour, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = colour;

  static Paint vertical(Rect box, List<Color> colours) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colours,
    ).createShader(box);

  static RRect rounded(Rect rect, double corner) =>
      RRect.fromRectAndRadius(rect, Radius.circular(corner));

  static RRect cardOutline(Size size) =>
      rounded(Offset.zero & size, size.width * CardPiece.roundness);

  @override
  RRect tableShape(BoardLayout layout) =>
      rounded(layout.table, layout.card.width * 0.24);

  /// Where a card, a patron or a token was before it left the table, and the slots
  /// that the draw piles stand in.
  void places(Canvas canvas, BoardLayout layout, Color colour) {
    final w = layout.card.width;
    final mark = line(colour, w * 0.013);
    for (var tier = 0; tier < tierCount; tier++) {
      slot(
        canvas,
        layout.deckSlot(tier + 1),
        w,
        inside: Color.lerp(ink, const Color(0xFF000000), 0.45)!,
        line: Color.lerp(backs[tier], paper, 0.3)!,
      );
    }
    for (final r in layout.cards.expand((row) => row)) {
      canvas.drawRRect(rounded(r, w * CardPiece.roundness), mark);
    }
    for (final r in layout.patrons) {
      canvas.drawRRect(rounded(r, r.width * TilePiece.roundness), mark);
    }
    for (final r in layout.piles) {
      canvas.drawCircle(r.center, layout.token * 0.51, mark);
    }
  }

  // Map just one cell onto the printed surface. Leave a little bleed at
  // the edges so texture filtering never picks up the next illustration.
  Paint? _cell(String sheet, int columns, int index, Rect box) {
    final cell = box.inflate(box.shortestSide * 0.018);
    return pictures.on(
      sheet,
      Rect.fromLTWH(
        cell.left - (index % columns) * cell.width,
        cell.top - (index ~/ columns) * cell.height,
        cell.width * columns,
        cell.height * 3,
      ),
    );
  }

  /// Map the darks and lights of the monochrome print onto two inks.
  static ColorFilter duotone(Color dark, Color light) {
    final from = dark.toARGB32();
    final to = light.toARGB32();
    return ColorFilter.matrix([
      for (final shift in [16, 8, 0]) ...[
        (((to >> shift) & 255) - ((from >> shift) & 255)) / 255,
        0,
        0,
        0,
        ((from >> shift) & 255).toDouble(),
      ],
      0,
      0,
      0,
      1,
      0,
    ]);
  }

  Paint printOf(GameCard card, Rect box, Color dark, Color light) {
    // The print stays with the card through shuffling and reserving.
    final block = (card.id - 1 + card.bonus.index) % 6;
    final index = (card.tier - 1) * 3 + block % 3;
    final second = '$illustrations-2';
    final sheet = block >= 3 && pictures[second] != null
        ? second
        : illustrations;
    final paint = _cell(sheet, 3, index, box);
    if (paint == null) return vertical(box, [light, dark]);
    return paint..colorFilter = duotone(dark, light);
  }

  @override
  Widget avatar(
    int avatar, {
    required double across,
    required double fill,
    required bool marked,
  }) => Drawn(
    (_, canvas, size) {
      final box = Offset.zero & size;
      final frame = marked ? accent : trim;
      canvas.drawOval(box, vertical(box, [marked ? paper : frame, frame, ink]));
      final face = box.deflate(across * (marked ? 0.062 : 0.037));
      canvas.drawOval(
        face,
        _cell('portraits', 4, avatar, face) ?? (Paint()..color = ground),
      );
      canvas.drawOval(face, line(ink, across * 0.016));
      if (marked) {
        canvas.drawOval(
          box.deflate(across * 0.024),
          line(accent, across * 0.048),
        );
      }
    },
    size: Size.square(across),
    of: (avatar, marked),
    child: pictures['portraits'] == null
        ? Center(
            child: FitText('${avatar + 1}', size: across * fill, bold: true),
          )
        : null,
  );

  // Indexed by patron id, independent of the player portraits in use.
  static const _visitors = [7, 2, 9, 0, 11, 5, 3, 8, 1, 6];

  @override
  void patronTile(
    Canvas canvas,
    Size size,
    Patron patron, {
    required bool chosen,
  }) {
    final w = size.width;
    final box = Offset.zero & size;
    final tile = rounded(box, w * TilePiece.roundness);
    canvas.drawRRect(tile, vertical(box, [trim, ink, ground]));
    final portrait = Rect.fromLTWH(w * 0.19, w * 0.02, w * 0.79, w * 0.86);
    final visitor = _visitors[patron.id - 1];
    final paint = _cell('portraits', 4, visitor, portrait);
    if (paint != null) {
      canvas.drawRRect(rounded(portrait, w * 0.1), paint);
    }
    canvas.drawRRect(
      tile,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ink.withValues(alpha: 0), ink],
          stops: const [0.5, 1],
        ).createShader(box),
    );
    final rim = w * (chosen ? 0.065 : 0.022);
    canvas.drawRRect(tile.deflate(rim / 2), line(chosen ? accent : trim, rim));
  }

  @override
  Lettering get tilePoints => (colour: score, line: ink);
  @override
  Lettering get cardPoints => (colour: score, line: null);
  @override
  Lettering get handPoints => (colour: score, line: null);

  @override
  void heldCardBack(Canvas canvas, Size size, int tier) {
    final box = cardOutline(size);
    final w = size.width;
    canvas.drawRRect(box, vertical(box.outerRect, [backs[tier - 1], ink]));
    canvas.drawRRect(box.deflate(w * 0.025), line(trim, w * 0.05));
    pips(canvas, size, tier, held: true);
  }

  /// How far the dots on the back of a card are to the left of its middle, as a share of its
  /// width. They are in the half of it that is seen in a draw pile.
  static const double pipsAside = 0.228;

  void pips(Canvas canvas, Size size, int tier, {bool held = false}) {
    final w = size.width;
    final r = w * (held ? 0.103 : 0.079);
    for (var i = 0; i < tier; i++) {
      final d = (i - (tier - 1) / 2) * 2.65 * r;
      final pos = size.center(Offset(-w * (held ? 0.29 : pipsAside), d));
      canvas.drawCircle(pos, r * 1.23, Paint()..color = ink);
      canvas.drawCircle(pos, r, Paint()..color = paper);
    }
  }

  @override
  Lettering count(Resource? resource, {required bool lit}) => (
    colour: pigment(resource).computeLuminance() > 0.32 ? ink : paper,
    line: null,
  );
  @override
  double get unlit => 0.42;

  void counter(Canvas canvas, RRect face, Resource? resource, bool lit);

  @override
  void dot(Canvas canvas, Size size, Resource? resource, {required bool lit}) =>
      counter(
        canvas,
        rounded(Offset.zero & size, size.width / 2),
        resource,
        lit,
      );

  @override
  void chip(Canvas canvas, Size size, Resource resource, {required bool lit}) =>
      counter(
        canvas,
        rounded(Offset.zero & size, size.shortestSide * 0.18),
        resource,
        lit,
      );

  @override
  void anyTokens(Canvas canvas, Size size) {
    final h = size.height;
    for (var i = 0; i < 3; i++) {
      final centre = Offset(h * (0.5 + 0.35 * i), h / 2);
      canvas.drawCircle(centre, h * 0.5, Paint()..color = ink);
      canvas.drawCircle(centre, h * 0.44, Paint()..color = trim);
      canvas.drawCircle(centre, h * 0.31, line(ink, h * 0.05));
    }
  }

  @override
  void label(Canvas canvas, RRect shape, Resource? resource) {
    final wide = shape.width;
    canvas.drawRRect(shape, Paint()..color = ink);
    canvas.drawRRect(shape.deflate(wide * 0.035), line(trim, wide * 0.07));
  }

  @override
  Lettering labelInk(Resource? resource) => (colour: paper, line: null);

  @override
  void sign(Canvas canvas, Size size) {
    final box = rounded(Offset.zero & size, size.height * 0.26);
    canvas.drawRRect(box, Paint()..color = ink);
    canvas.drawRRect(box.deflate(0.5), line(trim, 1));
  }

  @override
  Color buttonInk({required bool strong}) => strong ? ink : paper;
  @override
  Color buttonGround({required bool strong}) => strong ? accent : ground;

  @override
  void cornerButton(Canvas canvas, Size size) =>
      button(canvas, size, strong: false);
  @override
  Color get cornerInk => paper;

  @override
  InputDecoration nameBox(String label) {
    final edge = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: trim),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: lesserWords),
      floatingLabelStyle: TextStyle(color: paper),
      fillColor: ground,
      border: edge,
      enabledBorder: edge,
      focusedBorder: edge.copyWith(
        borderSide: BorderSide(color: accent, width: 2),
      ),
    );
  }
}
