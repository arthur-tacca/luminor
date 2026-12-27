import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../game/game.dart';
import '../arrangement.dart';
import '../board_layout.dart';
import '../controls.dart';
import '../shapes.dart';
import '../solids.dart';
import 'brushes.dart';
import 'look.dart';

/// The look the game had while it was being made: flat and dark, with each
/// resource as a plain colour and a plain shape. Nothing has a picture, and
/// everything but the resources and the backs of the cards is without
/// colour.
class Prototype extends Look {
  @override
  String get id => 'prototype';

  @override
  String get name => 'Prototype';

  // ---- colours

  static const Map<Resource, Color> _resourceColours = {
    Resource.white: Color(0xFFF3F1EA),
    Resource.blue: Color(0xFF1F5FC4),
    Resource.green: Color(0xFF1F7D3A),
    Resource.red: Color(0xFFBE272B),
    Resource.black: Color(0xFF0C0D0F),
  };

  /// Wild tokens are gold.
  static const Color _wild = Color(0xFFDDAA1C);

  static Color _colourOf(Resource? resource) =>
      resource == null ? _wild : _resourceColours[resource]!;

  /// The cloth the game is laid out on, lighter in the middle than at its
  /// edges, the table beyond it, and the marks on it.
  static const Color _cloth = Color(0xFF2A2D35);
  static const Color _clothEdge = Color(0xFF1F2127);
  static const Color _beyond = Color(0xFF111215);
  static const Color _mark = Color(0x1FFFFFFF);

  static const Color _panel = Color(0xFF25282F);
  static const Color _panelLine = Color(0xFF4A4E59);
  static const Color _markedPanel = Color(0xFF383C47);
  static const Color _card = Color(0xFF2D3038);
  static const Color _line = Color(0xFF6A6F7C);

  /// Marks the player whose turn it is and the button to press. It is plain
  /// white, as every strong colour already stands for a resource.
  static const Color _accent = Color(0xFFFFFFFF);

  /// What is written or drawn on top of white.
  static const Color _onAccent = Color(0xFF14161A);

  /// The back of a card of each tier: a green a little towards yellow, a
  /// yellow a little towards orange and a blue a little towards green. They
  /// have nothing to do with the resources, and are duller.
  static const List<Color> _backs = [
    Color(0xFF3A592D),
    Color(0xFF7F6023),
    Color(0xFF275268),
  ];
  static const Color _heldLine = Color(0xFFB9BEC9);

  static const Color _white = Color(0xFFFFFFFF);
  static const Color _black = Color(0xFF000000);

  /// Whether a colour is so dark that it needs a line round it to stand out
  /// from what is behind it, which is dark everywhere. Only black is.
  static bool _isDark(Color colour) => colour.computeLuminance() < 0.05;
  static const Color _darkRim = Color(0xFF8A8F9C);

  /// The line round a symbol [size] large, or null for a colour that needs
  /// none.
  static Border? _rimOf(Color colour, double size) => _isDark(colour)
      ? Border.all(color: _darkRim, width: max(1, size * 0.05))
      : null;

  /// The face of a card has a little of the colour it gives. It is stronger
  /// than the backs, which are not to be seen first.
  static Color _faceOf(Resource resource) =>
      Color.lerp(_card, _colourOf(resource), switch (resource) {
        Resource.white => 0.42,
        Resource.black => 0.3,
        _ => 0.55,
      })!;

  static void _box(Canvas canvas, Size size, BoxDecoration decoration) {
    final painter = decoration.createBoxPainter();
    painter.paint(canvas, Offset.zero, ImageConfiguration(size: size));
    painter.dispose();
  }

  // ---- words

  @override
  Color get words => const Color(0xFFE8E8EE);

  @override
  Color get lesserWords => const Color(0xFFA9ADB8);

  @override
  Color get caret => _accent;

  @override
  Color get seed => lesserWords;

  // ---- what is behind everything

  @override
  Color get ground => const Color(0xFF1B1D22);

  @override
  Color get dimming => const Color(0xC0000000);

  @override
  void backdrop(Canvas canvas, Size size, {required bool inGame}) => canvas
      .drawRect(Offset.zero & size, Paint()..color = inGame ? _beyond : ground);

  @override
  void table(Canvas canvas, BoardLayout layout, Rect screen) {
    canvas.save();
    canvas.transform(layout.camera.matrix.storage);

    // The cloth, lit from above the middle.
    final cloth = layout.table;
    final edge = RRect.fromRectAndRadius(
      cloth,
      Radius.circular(layout.card.width * 0.3),
    );
    canvas.drawRRect(
      edge,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.2),
          radius: 0.85,
          colors: [_cloth, _clothEdge],
        ).createShader(cloth),
    );

    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _mark;
    canvas.drawRRect(edge.deflate(0.5), mark);
    RRect cardShaped(Rect place) => RRect.fromRectAndRadius(
      place.deflate(1.5),
      Radius.circular(place.width * CardPiece.roundness),
    );
    for (var tier = 0; tier < tierCount; tier++) {
      slot(
        canvas,
        layout.decks[tier],
        layout.card.width,
        inside: const Color(0xFF101114),
        line: _mark,
      );
      for (final place in layout.cards[tier]) {
        canvas.drawRRect(cardShaped(place), mark);
      }
    }
    for (var kind = 0; kind < tokenKinds; kind++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: layout.piles[kind].center,
          width: layout.token,
          height: layout.token,
        ).deflate(1.5),
        mark,
      );
    }
    for (final patron in layout.patrons) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          patron.deflate(1.5),
          Radius.circular(patron.shortestSide * TilePiece.roundness),
        ),
        mark,
      );
    }
    canvas.restore();
  }

  // ---- the pieces

  @override
  void cardFace(Canvas canvas, Size size, GameCard card, double strip) {
    final face = _faceOf(card.bonus);
    final line = max(1.0, size.width * 0.015);
    final corner = BorderRadius.circular(size.width * CardPiece.roundness);
    _box(
      canvas,
      size,
      BoxDecoration(
        color: face,
        borderRadius: corner,
        border: Border.all(color: _line, width: line),
      ),
    );
    canvas.save();
    canvas.clipRRect(corner.toRRect(Offset.zero & size));
    canvas.drawRect(
      Rect.fromLTWH(line, line, size.width - 2 * line, strip),
      Paint()..color = Color.lerp(face, _white, 0.16)!,
    );
    canvas.restore();
  }

  @override
  void cardBack(Canvas canvas, Size size, int tier) {
    _box(
      canvas,
      size,
      BoxDecoration(
        color: _backs[tier - 1],
        borderRadius: BorderRadius.circular(size.width * CardPiece.roundness),
        border: Border.all(
          color: Color.lerp(_backs[tier - 1], _white, 0.35)!,
          width: max(1, size.width * 0.02),
        ),
      ),
    );
    final dot = size.width * 0.16;
    for (var i = 0; i < tier; i++) {
      canvas.drawCircle(
        size.center(Offset((i - (tier - 1) / 2) * dot * 1.3, 0)),
        dot / 2,
        Paint()..color = _white,
      );
    }
  }

  @override
  void deckDot(Canvas canvas, Rect place, int tier) =>
      canvas.drawOval(place, Paint()..color = _white);

  @override
  void heldCardBack(Canvas canvas, Size size, int tier) {
    final line = max(1.0, size.width * 0.05);
    _box(
      canvas,
      size,
      BoxDecoration(
        color: _backs[tier - 1],
        borderRadius: BorderRadius.circular(size.width * 0.12),
        border: Border.all(color: _heldLine, width: line),
      ),
    );
    final dot = size.width * 0.2;
    for (var i = 0; i < tier; i++) {
      canvas.drawCircle(
        Offset(
          line + size.width * 0.1 + dot * 0.65,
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
  }) => _box(
    canvas,
    size,
    BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(size.width * TilePiece.roundness),
      border: Border.all(
        color: chosen ? _accent : _line,
        width: chosen ? max(2.5, size.width * 0.03) : max(1, size.width * 0.02),
      ),
    ),
  );

  /// How wide the border of a token is, and how much room its shape has, as
  /// shares of the width of the token.
  static const double _tokenBorder = 0.087;
  static const double _tokenShape = 0.64;

  /// What the shape on a token lies on, the same for every kind, and the
  /// line round the shape and round that.
  static const Color _tokenFace = Color(0xFFADB1BA);
  static const Color _tokenLine = Color(0xB3000000);

  @override
  void token(Canvas canvas, Size size, Resource? resource) {
    final face = Offset.zero & size;
    canvas.drawOval(face, Paint()..color = _colourOf(resource));
    final middle = face.deflate(size.width * _tokenBorder);
    canvas.drawOval(middle, Paint()..color = _tokenFace);
    canvas.drawOval(
      middle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(0.75, size.width * 0.025)
        ..color = _tokenLine,
    );
    _shape(
      canvas,
      resource,
      Rect.fromCenter(
        center: face.center,
        width: size.width * _tokenShape,
        height: size.height * _tokenShape,
      ),
      line: _tokenLine,
    );
  }

  /// The shapes are those that every look has, but for the white one, which is
  /// what it was at first: a triangle standing on its point, with the other two
  /// corners cut off.
  static Path _shapeOf(Resource? resource, Rect box) {
    if (resource != Resource.white) return shapeOf(resource, box);
    const corners = [
      (-0.52, -0.7),
      (0.52, -0.7),
      (0.95, -0.27),
      (0.0, 0.95),
      (-0.95, -0.27),
    ];
    final radius = box.shortestSide / 2;
    return tilted(
      Path()..addPolygon([
        for (final (x, y) in corners) box.center + Offset(x, y) * radius,
      ], true),
      resource,
      box.center,
    );
  }

  /// The shape of a resource in its colour, with a thin line round it.
  static void _shape(
    Canvas canvas,
    Resource? resource,
    Rect box, {
    required Color line,
  }) {
    final shape = _shapeOf(resource, box);
    canvas.drawPath(shape, Paint()..color = _colourOf(resource));
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.miter
        ..strokeWidth = max(0.75, box.shortestSide * 0.05)
        ..color = line,
    );
  }

  @override
  Color get cardSide => const Color(0xFFA4A9B5);

  @override
  Color get deckLine => const Color(0xFF6F7480);

  @override
  Color get tileSide => const Color(0xFF7B808C);

  /// Darker than the token, or lighter where it could be no darker.
  @override
  Paint tokenSide(Resource? resource, Rect face) {
    final colour = _colourOf(resource);
    return Paint()
      ..color = _isDark(colour)
          ? const Color(0xFF50545F)
          : Color.lerp(colour, _black, 0.42)!;
  }

  @override
  Lettering get cardPoints => (colour: const Color(0xFFFFF0A0), line: _black);

  @override
  Lettering get tilePoints => (colour: words, line: null);

  // ---- the symbols

  @override
  void emblem(Canvas canvas, Size size, Resource resource) {
    final colour = _colourOf(resource);
    _shape(
      canvas,
      resource,
      Offset.zero & size,
      line: _isDark(colour) ? _darkRim : Color.lerp(colour, _white, 0.4)!,
    );
  }

  @override
  void dot(Canvas canvas, Size size, Resource? resource, {required bool lit}) {
    final colour = _colourOf(resource);
    _box(
      canvas,
      size,
      BoxDecoration(
        shape: BoxShape.circle,
        color: colour,
        border: _rimOf(colour, size.width),
      ),
    );
  }

  @override
  void chip(Canvas canvas, Size size, Resource resource, {required bool lit}) {
    final colour = _colourOf(resource);
    _box(
      canvas,
      size,
      BoxDecoration(
        color: colour,
        borderRadius: BorderRadius.circular(size.shortestSide * 0.14),
        border: _rimOf(colour, size.shortestSide),
      ),
    );
  }

  /// White, with a line round it where that could not be read: on white and
  /// on gold.
  @override
  Lettering count(Resource? resource, {required bool lit}) => (
    colour: _white,
    line: _colourOf(resource).computeLuminance() > 0.3 ? _black : null,
  );

  @override
  double get unlit => 0.28;

  @override
  void anyTokens(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      canvas.save();
      canvas.translate(size.height * 0.35 * i, 0);
      _box(
        canvas,
        Size.square(size.height),
        BoxDecoration(
          color: lesserWords,
          shape: BoxShape.circle,
          border: Border.all(color: _beyond, width: size.height * 0.09),
        ),
      );
      canvas.restore();
    }
  }

  @override
  void label(Canvas canvas, Size size) =>
      _box(canvas, size, BoxDecoration(color: ground, shape: BoxShape.circle));

  @override
  Lettering get labelInk => (colour: _white, line: null);

  // ---- the hands

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) => _box(
    canvas,
    size,
    BoxDecoration(
      color: marked ? _markedPanel : _panel,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: marked ? _accent : _panelLine,
        width: marked ? 2.5 : 1.5,
      ),
    ),
  );

  @override
  void points(
    Canvas canvas,
    Size size, {
    required double corner,
    required bool marked,
  }) => _box(
    canvas,
    size,
    BoxDecoration(
      color: _beyond,
      borderRadius: BorderRadius.circular(corner),
      border: Border.all(color: _line, width: 1.5),
    ),
  );

  @override
  Lettering get handPoints => (colour: words, line: null);

  @override
  void sign(Canvas canvas, Size size) => _box(
    canvas,
    size,
    BoxDecoration(
      color: _beyond,
      borderRadius: BorderRadius.circular(size.height * 0.3),
      border: Border.all(color: _line),
    ),
  );

  /// Stand-ins, all of them pictures that come with Flutter.
  static const List<IconData> _avatars = [
    Icons.face,
    Icons.face_2,
    Icons.face_3,
    Icons.face_4,
    Icons.face_5,
    Icons.face_6,
    Icons.pets,
    Icons.cruelty_free,
    Icons.flutter_dash,
    Icons.anchor,
    Icons.castle,
    Icons.local_florist,
  ];

  @override
  Widget avatar(
    int avatar, {
    required double across,
    required double fill,
    required bool marked,
  }) => Container(
    width: across,
    height: across,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: marked ? _accent : _panel,
      border: Border.all(color: marked ? _accent : _line, width: 1.5),
    ),
    child: Icon(
      _avatars[avatar],
      size: across * fill,
      color: marked ? _onAccent : words,
    ),
  );

  // ---- what the players use

  @override
  void button(Canvas canvas, Size size, {required bool strong}) => _box(
    canvas,
    size,
    BoxDecoration(
      color: buttonGround(strong: strong),
      borderRadius: BorderRadius.circular(size.height * 0.2),
      border: Border.all(color: strong ? _accent : _line, width: 1.5),
    ),
  );

  @override
  Color buttonInk({required bool strong}) => strong ? _onAccent : words;

  @override
  Color buttonGround({required bool strong}) => strong ? _accent : ground;

  @override
  void cornerButton(Canvas canvas, Size size) => _box(
    canvas,
    size,
    BoxDecoration(
      color: _beyond,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _line, width: 1.5),
    ),
  );

  @override
  Color get cornerInk => lesserWords;

  @override
  void sheet(Canvas canvas, Size size, {required double corner}) => _box(
    canvas,
    size,
    BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(corner),
      border: Border.all(color: _line, width: 1.5),
    ),
  );

  /// The box being typed in is marked in white, like everything else that is
  /// marked: colour is kept for the resources.
  @override
  InputDecoration nameBox(String label) => InputDecoration(
    labelText: label,
    floatingLabelStyle: TextStyle(color: words),
    fillColor: _panel,
    border: const OutlineInputBorder(),
    focusedBorder: const OutlineInputBorder(
      borderSide: BorderSide(color: _accent, width: 2),
    ),
  );

  @override
  Widget title(double size, {Alignment alignment = Alignment.center}) =>
      FitText(gameName, size: size, bold: true, alignment: alignment);
}
