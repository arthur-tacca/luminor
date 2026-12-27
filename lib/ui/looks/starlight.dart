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

/// A board of lights, high over a planet at night.
///
/// The resources are lamps of the future, each its own shape and colour, and
/// the wild token is a light bulb of the past. The black lamp shines black: it
/// takes the light from what is round it. The cards show how the lamps are
/// made, then what they are built into, and then whole robots and machines
/// that run on them. The players are robots, and so are the patrons.
///
/// All the pictures are made by the scripts in tool/art. What is drawn here
/// is what has to fit whatever size it gets: the board, the panels, the
/// buttons and the symbols that count things.
///
/// Another look can be the same but for some of its lights and pictures, as
/// Ultraviolet is.
class Starlight extends Look {
  Starlight() : this.withPictures(Pictures('assets/looks/starlight'));

  @protected
  Starlight.withPictures(this.pictures);

  @override
  String get id => 'starlight';

  @override
  String get name => 'Starlight';

  @protected
  final Pictures pictures;

  /// What is on the cards, by tier: the lamps being made, what they become a
  /// part of, and what that becomes a part of. There is a picture of each in
  /// the colour of every resource.
  static const List<List<String>> _scenes = [
    ['claw', 'weld', 'pour', 'wafer'],
    ['hand', 'core', 'board', 'lens'],
    ['walker', 'rocket', 'rover', 'station'],
  ];

  /// The cards that give the same bonus follow one another in each tier, so
  /// this shares the pictures out evenly.
  static String _pictureOf(GameCard card) {
    final scenes = _scenes[card.tier - 1];
    return 'card-${scenes[card.id % scenes.length]}-${card.bonus.name}';
  }

  /// The robots, each with the colour of the ground it is on. What a player
  /// has is a place in this list, so new ones go to the end.
  static const List<(String, Color)> _robots = [
    ('pip', Color(0xFF0B4A4F)),
    ('tin', Color(0xFF55213F)),
    ('telly', Color(0xFF372A63)),
    ('kit', Color(0xFF4B2458)),
    ('cosmo', Color(0xFF17345C)),
    ('brick', Color(0xFF24424A)),
    ('lumi', Color(0xFF0F4259)),
    ('buzz', Color(0xFF55202C)),
    ('hoot', Color(0xFF38333F)),
    ('pup', Color(0xFF55301A)),
    ('regina', Color(0xFF3F431B)),
    ('octo', Color(0xFF49371A)),
  ];

  @override
  Future<void> load() => pictures.fetch([
    'sky',
    'planet',
    'table',
    'title',
    for (final (robot, _) in _robots) 'avatar-$robot',
    for (final resource in Resource.values) ...[
      'token-${resource.name}',
      'calm-${resource.name}',
      'light-${resource.name}',
      'bright-${resource.name}',
      'gleam-${resource.name}',
      if (!lampOf(resource).shinesBlack) 'glow-${resource.name}',
      for (final scene in _scenes.expand((tier) => tier))
        'card-$scene-${resource.name}',
    ],
    'token-wild',
    'calm-wild',
    'glow-wild',
    for (var tier = 1; tier <= tierCount; tier++) 'back-$tier',
    for (var patron = 1; patron <= 10; patron++) 'patron-$patron',
  ]);

  // ---- colours

  /// The darkest there is: the space between the stars. Lines round figures
  /// and symbols are in it too.
  static const Color _night = Color(0xFF070916);

  static const Color _white = Color(0xFFFFFFFF);

  static const Color _line = Color(0xFF8D93C9);

  /// The light of the board itself, which is none of the colours of the
  /// resources. It marks the player to move and the button to press.
  @protected
  BoardLight get board => _violet;

  static const BoardLight _violet = BoardLight(
    glow: Color(0xFFB48CFF),
    strip: Color(0xFFD9C2FF),
    side: (Color(0xFF3B3470), Color(0xFF171433)),
    panel: (Color(0xFF40357F), Color(0xFF1E1C48)),
    ring: (Color(0xFFE6D6FF), Color(0xFF8A55F0)),
    button: (Color(0xFF8A5CFF), Color(0xFFC94BDB)),
    buttonPlain: Color(0xFFA854EE),
    buttonSide: Color(0xFF47208F),
    ink: _white,
    sheetLine: Color(0xFF8A7AD6),
  );

  /// The lamp of a resource, or of a wild token.
  @protected
  Lamp lampOf(Resource? resource) => _lamps[resource]!;

  static const Map<Resource?, Lamp> _lamps = {
    Resource.white: Lamp(
      bright: Color(0xFFF1F4FF),
      deep: Color(0xFF9AA8CC),
      rim: Color(0xFFFFFFFF),
      card: Color(0xFF7F8AAB),
      token: (Color(0xFFC5CBE4), Color(0xFF8D9AC8)),
    ),
    Resource.blue: Lamp(
      bright: Color(0xFF2F74FF),
      deep: Color(0xFF0D2F9E),
      rim: Color(0xFF5C95FF),
      card: Color(0xFF1B47A8),
      token: (Color(0xFF1A3FA0), Color(0xFF9FC8FF)),
    ),
    Resource.green: Lamp(
      bright: Color(0xFF1FAE4C),
      deep: Color(0xFF075A26),
      rim: Color(0xFF45D272),
      card: Color(0xFF156A33),
      token: (Color(0xFF12642F), Color(0xFF9CF0AE)),
    ),
    Resource.red: Lamp(
      bright: Color(0xFFE2303A),
      deep: Color(0xFF7D0A16),
      rim: Color(0xFFFF6467),
      card: Color(0xFF9A2229),
      token: (Color(0xFF8E1C26), Color(0xFFFFB0A6)),
    ),
    Resource.black: Lamp(
      shinesBlack: true,
      bright: Color(0xFF1F2331),
      deep: Color(0xFF05060B),
      rim: Color(0xFF9AA4C4),
      card: Color(0xFF3A3F4F),
      token: (Color(0xFF1A1C27), Color(0xFFA9B2D6)),
    ),
    null: Lamp(
      bright: Color(0xFFFFB42B),
      deep: Color(0xFFA85A04),
      rim: Color(0xFFFFD27A),
      token: (Color(0xFFB07818), Color(0xFFFFE9A6)),
    ),
  };

  /// The backs of the cards of a tier, and the lamp on them. They have nothing
  /// to do with the resources.
  @protected
  BackColours backOf(int tier) => _backs[tier - 1];

  static const List<BackColours> _backs = [
    (
      light: Color(0xFF256A70),
      dark: Color(0xFF0E3238),
      lamp: Color(0xFF7DF5E4),
    ),
    (
      light: Color(0xFF8A5140),
      dark: Color(0xFF3F1F17),
      lamp: Color(0xFFFFC49A),
    ),
    (
      light: Color(0xFF5546A6),
      dark: Color(0xFF261C5C),
      lamp: Color(0xFFD9BBFF),
    ),
  ];

  // ---- drawing

  /// A slab of dark glass with light along its upper edge, which is what
  /// panels, buttons and sheets are made of.
  static void _glass(
    Canvas canvas,
    RRect shape, {
    Color top = const Color(0xF2242A52),
    Color foot = const Color(0xF2131631),
    Color line = const Color(0x8C8D93C9),
    double width = 1.5,
  }) {
    final place = shape.outerRect;
    canvas.drawRRect(shape, downward(place, top, foot));
    canvas.drawRRect(
      shape.deflate(width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = ui.Gradient.linear(place.topCenter, place.bottomCenter, [
          Color.lerp(line, const Color(0xFFFFFFFF), 0.3)!,
          line,
        ]),
    );
  }

  // ---- words

  @override
  String get font => 'Exo 2';

  @override
  double get figureHeight => 0.76;

  @override
  Color get words => const Color(0xFFF1F2FF);

  @override
  Color get lesserWords => const Color(0xFFADB3DA);

  @override
  Color get tooHigh => const Color(0xFFFF9F80);

  @override
  Color get caret => board.glow;

  @override
  Color get seed => const Color(0xFF9B7BFF);

  // ---- what is behind everything

  @override
  Color get ground => const Color(0xFF0D1026);

  @override
  Color get dimming => const Color(0xC4060814);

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
      pictures.on('sky', across) ??
          downward(place, _night, const Color(0xFF1D1440)),
    );
    if (pictures['planet'] case final planet?) {
      // It rises higher where there is more room for it.
      final width = max(1.1 * size.width, size.height);
      final seen =
          0.17 * size.width +
          0.05 * size.height +
          0.16 * max(0, size.height - size.width);
      final top = size.height - min(seen, 0.4 * size.height);
      canvas.save();
      canvas.clipRect(place);
      pictures.draw(
        canvas,
        'planet',
        Rect.fromLTWH(
          (size.width - width) / 2,
          top,
          width,
          width * planet.height / planet.width,
        ),
      );
      canvas.restore();
    }
    // In the game it is only there to be somewhere.
    if (inGame) {
      canvas.drawRect(place, Paint()..color = const Color(0x59060814));
    }
  }

  @override
  void table(Canvas canvas, BoardLayout layout, Rect screen) {
    final unit = layout.card.width;
    final shape = rounded(layout.table, unit * 0.3);
    final camera = layout.camera.matrix;

    // What is under the surface: the side of the board, as far as it is seen
    // from here, with light round its foot.
    final thick = unit * 0.09;
    void below(double depth, void Function() draw) {
      canvas.save();
      canvas.transform(
        camera.multiplied(Matrix4.translationValues(0, 0, -depth)).storage,
      );
      draw();
      canvas.restore();
    }

    below(thick, () => spread(canvas, shape, unit * 0.22, board.glow));
    const layers = 4;
    for (var layer = layers; layer > 0; layer--) {
      below(
        thick * layer / layers,
        () => canvas.drawRRect(
          shape,
          Paint()
            ..color = Color.lerp(board.side.$1, board.side.$2, layer / layers)!,
        ),
      );
    }

    canvas.save();
    canvas.transform(camera.storage);
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.1),
          radius: 0.8,
          colors: [Color(0xFF262B58), Color(0xFF13152F)],
        ).createShader(layout.table),
    );
    if (pictures.repeated('table', layout.table.topLeft, unit * 0.8)
        case final cells?) {
      canvas.drawRRect(shape, cells..color = const Color(0x66FFFFFF));
    }
    // A line from each deck to the cards that come off it.
    for (var tier = 0; tier < tierCount; tier++) {
      final deck = layout.decks[tier];
      final last = layout.cards[tier].last;
      final lamp = backOf(tier + 1).lamp;
      for (final (width, alpha) in [
        (0.09, 0.10),
        (0.045, 0.16),
        (0.014, 0.75),
      ]) {
        canvas.drawLine(
          deck.centerRight,
          last.center,
          stroke(max(1, unit * width), lamp.withValues(alpha: alpha)),
        );
      }
      slot(canvas, deck, unit, inside: const Color(0xFF05060F), line: lamp);
      for (final slot in layout.cards[tier]) {
        _bay(canvas, slot, unit * CardPiece.roundness, unit, _line);
      }
    }
    for (final patron in layout.patrons) {
      _bay(
        canvas,
        patron,
        patron.shortestSide * TilePiece.roundness,
        unit,
        _line,
      );
    }
    for (var kind = 0; kind < tokenKinds; kind++) {
      _dock(
        canvas,
        layout.piles[kind].center,
        layout.token,
        kind == wildKind ? null : Resource.values[kind],
      );
    }

    // A strip of light let into the edge. Some of it falls on the bays of the nearest
    // row.
    canvas.drawRRect(
      shape.deflate(unit * 0.04),
      stroke(unit * 0.075, board.glow.withValues(alpha: 0.28)),
    );
    canvas.drawRRect(
      shape.deflate(unit * 0.04),
      stroke(max(1, unit * 0.022), board.strip),
    );
    canvas.restore();
  }

  /// Where a card or a tile goes: let into the board, a little larger than
  /// what lies in it, with a thin line of light at the bottom.
  static void _bay(
    Canvas canvas,
    Rect place,
    double corner,
    double unit,
    Color lamp,
  ) {
    final room = unit * 0.045;
    final bay = rounded(place.inflate(room), corner + room);
    // Light falls on the edge that is nearer, from beyond the far one.
    canvas.drawRRect(
      bay.shift(Offset(0, unit * 0.014)),
      stroke(unit * 0.03, const Color(0x2EFFFFFF)),
    );
    canvas.drawRRect(bay, Paint()..color = const Color(0xFF0B0D20));
    canvas.drawRRect(
      bay.deflate(unit * 0.02),
      stroke(max(0.75, unit * 0.014), lamp.withValues(alpha: 0.5)),
    );
  }

  /// Where a pile of tokens goes: a ring in their colour and in it their shape,
  /// for when there are none. The light that they throw on the table comes with
  /// them. Those that shine black lie in a pool of the dark.
  void _dock(Canvas canvas, Offset at, double token, Resource? kind) {
    final lamp = lampOf(kind);
    final shining = lamp.shinesBlack ? lamp.rim : lamp.bright;
    final r = token / 2;
    if (lamp.shinesBlack) {
      // What light there was is all round it.
      final reach = r * 2.1;
      canvas.drawCircle(
        at,
        reach,
        Paint()
          ..shader = ui.Gradient.radial(
            at,
            reach,
            [
              const Color(0xFF000000),
              const Color(0xFF000000),
              const Color(0x8C000000),
              shining.withValues(alpha: 0.3),
              shining.withValues(alpha: 0),
            ],
            const [0.0, 0.52, 0.66, 0.8, 1.0],
          ),
      );
    }
    canvas.drawCircle(at, r * 1.06, Paint()..color = const Color(0xFF0B0D20));
    canvas.drawCircle(
      at,
      r * 0.94,
      stroke(max(1, token * 0.03), Color.lerp(shining, _night, 0.5)!),
    );
    canvas.drawPath(
      shapeOf(
        kind,
        Rect.fromCenter(center: at, width: token * 0.6, height: token * 0.6),
      ),
      stroke(max(1, token * 0.025), shining.withValues(alpha: 0.45)),
    );
  }

  // ---- the pieces

  @override
  void cardFace(Canvas canvas, Size size, GameCard card, double strip) {
    final face = Offset.zero & size;
    final shape = rounded(face, size.width * CardPiece.roundness);
    final lamp = lampOf(card.bonus);
    final ground = lamp.card!;
    canvas.drawRRect(
      shape,
      pictures.on(_pictureOf(card), face) ??
          downward(face, ground, Color.lerp(ground, _night, 0.35)!),
    );
    // The strip is darker than the rest, for the lamp on it to shine. One that
    // shines black gives off the dark, so its strip is lighter.
    final veil = lamp.shinesBlack
        ? const Color(0x24FFFFFF)
        : const Color(0x76050712);
    final line = max(1.0, size.width * 0.015);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(0, 0, size.width, line + strip),
        topLeft: shape.tlRadius,
        topRight: shape.trRadius,
      ),
      Paint()..color = veil,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, line + strip, size.width, max(0.6, size.width * 0.009)),
      Paint()..color = const Color(0x78FFFFFF),
    );
    canvas.drawRRect(
      shape.deflate(line / 2),
      stroke(line, const Color(0x57FFFFFF)),
    );
  }

  @override
  void cardBack(Canvas canvas, Size size, int tier) {
    final face = Offset.zero & size;
    final shape = rounded(face, size.width * CardPiece.roundness);
    final back = backOf(tier);
    final picture = pictures.on('back-$tier', face);
    canvas.drawRRect(shape, picture ?? downward(face, back.light, back.dark));
    final line = max(1.0, size.width * 0.015);
    canvas.drawRRect(
      shape.deflate(line / 2),
      stroke(line, back.lamp.withValues(alpha: 0.45)),
    );
    if (picture != null) return;
    final dot = size.width * 0.13;
    for (var i = 0; i < tier; i++) {
      canvas.drawCircle(
        Offset(
          size.width / 2 + (i - (tier - 1) / 2) * dot * 1.3,
          size.height / 2,
        ),
        dot / 2,
        Paint()..color = _white,
      );
    }
  }

  @override
  void deckDot(Canvas canvas, Rect place, int tier) {
    final lamp = backOf(tier).lamp;
    canvas.drawOval(
      place.inflate(place.height * 0.3),
      Paint()..color = lamp.withValues(alpha: 0.35),
    );
    canvas.drawOval(place, Paint()..color = Color.lerp(lamp, _white, 0.45)!);
  }

  @override
  void heldCardBack(Canvas canvas, Size size, int tier) {
    final face = Offset.zero & size;
    final w = size.width;
    final shape = rounded(face, w * 0.13);
    final back = backOf(tier);
    final line = max(1.0, w * 0.05);
    canvas.drawRRect(shape, downward(face, back.light, back.dark));
    canvas.drawRRect(shape.deflate(line / 2), stroke(line, back.lamp));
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
    if (chosen) {
      spread(canvas, shape, size.width * 0.12, board.glow, strength: 1);
    }
    final picture = pictures.on('patron-${patron.id}', face);
    canvas.drawRRect(
      shape,
      picture ??
          downward(face, const Color(0xFF3B3F6B), const Color(0xFF191B36)),
    );
    final line = chosen ? max(2.5, size.width * 0.045) : size.width * 0.02;
    if (chosen || picture == null) {
      canvas.drawRRect(
        shape.deflate(line / 2),
        stroke(line, chosen ? board.glow : const Color(0xFFB9BFE3)),
      );
    }
  }

  @override
  void token(Canvas canvas, Size size, Resource? resource) {
    final face = Offset.zero & size;
    if (pictures.on('token-${resource?.name ?? 'wild'}', face)
        case final picture?) {
      canvas.drawOval(face, picture);
      return;
    }
    final lamp = lampOf(resource);
    canvas.drawOval(face, Paint()..color = lamp.deep);
    canvas.drawOval(
      face.deflate(size.width * 0.1),
      Paint()..color = lamp.shinesBlack ? lamp.rim : const Color(0xFF1B1F3C),
    );
    canvas.drawPath(
      shapeOf(resource, face.deflate(size.width * 0.18)),
      Paint()..color = lamp.bright,
    );
  }

  @override
  bool get hasLights => true;

  /// How much of what a light throws about is seen on the cards, in their
  /// pictures.
  static const double _onCards = 0.3;

  /// How strong a light is that looks as those on the cards do while they stay
  /// as they are.
  static const double _calm = 0.5;

  /// A light goes up in two steps. First it is lit. When that is done it is
  /// [_calm], and throws as little about as those on the cards. Then it grows:
  /// it throws ever more about, and burns ever brighter itself, until it is
  /// white in its middle. This is how far it is with each step.
  static ({double lit, double grown}) _stepsOf(double strength) => (
    lit: min(1, strength / _calm),
    grown: max(0, (strength - _calm) / (1 - _calm)),
  );

  /// How wide the picture is of what the light in a token throws about, beside
  /// the token.
  static const double _glowWidth = 2.2;

  @override
  void tokenLight(
    Canvas canvas,
    Size size,
    Resource? resource,
    double strength,
  ) {
    final (:lit, :grown) = _stepsOf(strength);
    pictures.draw(
      canvas,
      'glow-${resource?.name ?? 'wild'}',
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: size.width * _glowWidth,
        height: size.height * _glowWidth,
      ),
      strength: _onCards * lit + (1 - _onCards) * grown,
    );
  }

  /// The less far the light has grown, the more there is over the token of
  /// another picture of it, in which that is as it is on the cards.
  ///
  /// As the light itself goes down it takes on more of its own colour, and with
  /// it the plate that it is set into. The rim does so less, the further out the
  /// less. Where it shines black, some of the light comes back.
  @override
  void dimToken(Canvas canvas, Size size, Resource? resource, double strength) {
    if (strength == 1) return;
    final (:lit, :grown) = _stepsOf(strength);
    final face = Offset.zero & size;
    if (pictures.on('calm-${resource?.name ?? 'wild'}', face)
        case final calm?) {
      canvas.drawOval(face, calm..color = _night.withValues(alpha: 1 - grown));
    }
    if (lit == 1) return;
    final lamp = lampOf(resource);
    final (plate, edge) = lamp.shinesBlack
        ? (
            lamp.rim.withValues(alpha: (1 - lit) * 0.75),
            lamp.rim.withValues(alpha: 0),
          )
        : (_leftOf(lamp, lit), _white);
    canvas.drawOval(
      face,
      Paint()
        ..blendMode = lamp.shinesBlack ? BlendMode.srcOver : BlendMode.modulate
        ..shader = ui.Gradient.radial(
          face.center,
          size.width / 2,
          [plate, plate, edge],
          const [0, 0.76, 1],
        ),
    );
  }

  /// How much there still is of each colour in a light that is only so far
  /// [lit].
  static Color _leftOf(Lamp lamp, double lit) => Color.lerp(
    Color.lerp(_white, lamp.bright, (1 - lit) * 1.2),
    const Color(0xFF000000),
    (1 - lit) * 0.8,
  )!;

  /// The lamps on the rim go on down the side, as the stripes of a chip do.
  @override
  Paint tokenSide(Resource? resource, Rect face) {
    final (rim, lamp) = lampOf(resource).token;
    final body = Color.lerp(rim, _night, 0.3)!;
    final stripe = Color.lerp(lamp, _night, 0.18)!;
    const count = 8;
    const half = 6.4 / 360;
    return Paint()
      ..shader = SweepGradient(
        colors: [
          for (var i = 0; i < count; i++) ...[body, stripe, stripe, body],
        ],
        stops: [
          for (var i = 0; i < count; i++) ...[
            (i + 0.5) / count - half,
            (i + 0.5) / count - half,
            (i + 0.5) / count + half,
            (i + 0.5) / count + half,
          ],
        ],
      ).createShader(face);
  }

  @override
  Color get cardSide => const Color(0xFFB4B9DA);

  @override
  Color get deckLine => const Color(0xFF6C7099);

  @override
  Color get tileSide => const Color(0xFF6A7099);

  @override
  Lettering get cardPoints => (colour: const Color(0xFFFFF0A0), line: _night);

  @override
  Lettering get tilePoints => (colour: const Color(0xFFFFF0A0), line: _night);

  // ---- the symbols

  /// How much of the picture of a light the light itself takes up: the rest
  /// is left to its glow.
  static const double _lit = 0.74;

  /// With its glow, where the light itself is [size] large.
  static Rect _withGlow(Size size) => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: size.width / _lit,
    height: size.height / _lit,
  );

  @override
  void emblem(Canvas canvas, Size size, Resource resource, [Color? left]) {
    final place = _withGlow(size);
    if (pictures.draw(canvas, 'light-${resource.name}', place, tint: left)) {
      return;
    }
    final lamp = lampOf(resource);
    final shape = shapeOf(resource, Offset.zero & size);
    canvas.drawPath(shape, Paint()..color = lamp.bright);
    canvas.drawPath(shape, stroke(max(0.75, size.width * 0.05), lamp.rim));
  }

  /// How wide the picture is of what the light on a card throws about, beside
  /// the light. There is hardly any of it under the strip, so that the picture
  /// on the card stays as it is.
  static const double _gleamWidth = 3.68;

  /// What it throws about is added to what there is of that in the picture of
  /// the card, and some of that is covered up where there is to be less. One that
  /// shines black has its dark come and go instead. So one that is [_calm] is
  /// just what it is where the lights on the cards stay as they are.
  @override
  void litEmblem(Canvas canvas, Size size, Resource resource, double strength) {
    final lamp = lampOf(resource);
    final gleam = 'gleam-${resource.name}';
    final around = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * _gleamWidth,
      height: size.height * _gleamWidth,
    );
    final (:lit, :grown) = _stepsOf(strength);
    if (lamp.shinesBlack) {
      final dark = _night.withValues(alpha: grown);
      pictures.draw(canvas, gleam, around, shade: dark);
    } else if (lit == 1) {
      pictures.draw(canvas, gleam, around, strength: grown);
    } else {
      final cover = _night.withValues(alpha: 0.5 * (1 - lit));
      pictures.draw(canvas, gleam, around, shade: cover);
    }
    emblem(
      canvas,
      size,
      resource,
      lamp.shinesBlack
          ? _white.withValues(alpha: 0.25 + 0.75 * lit)
          : _leftOf(lamp, lit),
    );
    if (grown == 0) return;
    pictures.draw(
      canvas,
      'bright-${resource.name}',
      _withGlow(size),
      tint: _white.withValues(alpha: grown),
    );
  }

  /// The glass of a lamp that is off.
  static const Color _off = Color(0xFF0C0F22);

  @override
  void dot(Canvas canvas, Size size, Resource? resource, {required bool lit}) {
    final s = size.width;
    final at = size.center(Offset.zero);
    final lamp = lampOf(resource);
    if (!lit) {
      canvas.drawCircle(at, s / 2, Paint()..color = _off);
      canvas.drawCircle(
        at,
        s * 0.46,
        stroke(max(1, s * 0.06), lamp.rim.withValues(alpha: 0.34)),
      );
      return;
    }
    canvas.drawCircle(at, s / 2, Paint()..color = _night);
    canvas.drawCircle(at, s * 0.48, Paint()..color = lamp.rim);
    canvas.drawCircle(
      at,
      s * 0.415,
      Paint()
        ..shader = ui.Gradient.radial(
          at.translate(0, -s * 0.1),
          s * 0.52,
          [lamp.bright, lamp.bright, lamp.deep],
          [0, 0.5, 1],
        ),
    );
  }

  @override
  void chip(Canvas canvas, Size size, Resource resource, {required bool lit}) {
    final place = Offset.zero & size;
    final s = size.shortestSide;
    final lamp = lampOf(resource);
    final shape = rounded(place, s * 0.2);
    if (!lit) {
      canvas.drawRRect(shape, Paint()..color = _off);
      final line = max(1.0, s * 0.06);
      canvas.drawRRect(
        shape.deflate(line / 2 + s * 0.02),
        stroke(line, lamp.rim.withValues(alpha: 0.34)),
      );
      return;
    }
    canvas.drawRRect(shape, Paint()..color = _night);
    canvas.drawRRect(shape.deflate(s * 0.02), Paint()..color = lamp.rim);
    final glass = shape.deflate(s * 0.085);
    canvas.drawRRect(
      glass,
      Paint()
        ..shader = ui.Gradient.linear(
          place.topCenter,
          place.bottomCenter,
          [lamp.bright, lamp.bright, lamp.deep],
          [0, 0.45, 1],
        ),
    );
  }

  @override
  Lettering count(Resource? resource, {required bool lit}) => lit
      ? (colour: _white, line: _night)
      : (colour: const Color(0xFF6D74A2), line: null);

  @override
  void anyTokens(Canvas canvas, Size size) {
    final r = size.height / 2;
    final lamps = stroke(r * 0.3, const Color(0xFFF1F2FF));
    for (var i = 0; i < 3; i++) {
      final at = Offset(r + size.height * 0.35 * i, r);
      canvas.drawCircle(at, r, Paint()..color = _night);
      canvas.drawCircle(at, r * 0.9, Paint()..color = const Color(0xFF8D93C9));
      // The lamps on the rim, as they are on a real one.
      final rim = Rect.fromCircle(center: at, radius: r * 0.75);
      for (var lamp = 0; lamp < 6; lamp++) {
        canvas.drawArc(rim, lamp * pi / 3 - 0.22, 0.44, false, lamps);
      }
      canvas.drawCircle(at, r * 0.6, Paint()..color = const Color(0xFF14172F));
    }
  }

  @override
  void label(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(at, r, Paint()..color = const Color(0xFF11142C));
    canvas.drawCircle(at, r * 0.92, stroke(r * 0.13, _line));
  }

  @override
  Lettering get labelInk => (colour: _white, line: null);

  // ---- the hands

  @override
  void panel(Canvas canvas, Size size, {required bool marked}) {
    final shape = rounded(Offset.zero & size, 9);
    if (!marked) {
      _glass(canvas, shape);
      return;
    }
    spread(canvas, shape, 8, board.glow, strength: 0.9);
    _glass(
      canvas,
      shape,
      top: board.panel.$1,
      foot: board.panel.$2,
      line: board.glow,
      width: 2.5,
    );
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
    canvas.drawRRect(shape, Paint()..color = const Color(0xFF05060F));
    // What the figures throw on the glass they are behind.
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = ui.Gradient.radial(place.center, size.longestSide * 0.62, [
          const Color(0x38FFCF5A),
          const Color(0x00FFCF5A),
        ]),
    );
    canvas.drawRRect(shape.deflate(0.75), stroke(1.5, const Color(0x808D93C9)));
  }

  @override
  Lettering get handPoints => (colour: const Color(0xFFFFE9A0), line: null);

  @override
  void sign(Canvas canvas, Size size) {
    final shape = rounded(Offset.zero & size, size.height * 0.3);
    canvas.drawRRect(shape, Paint()..color = const Color(0xF20B0D20));
    canvas.drawRRect(shape.deflate(0.5), stroke(1, _line));
  }

  @override
  Widget avatar(
    int avatar, {
    required double across,
    required double fill,
    required bool marked,
  }) => Drawn(
    (_, canvas, size) => _robot(canvas, size, avatar, marked: marked),
    of: (avatar, marked),
  );

  /// One of the robots, in a port of its own with a ring of metal round it.
  /// The ring shines when it is marked.
  void _robot(Canvas canvas, Size size, int avatar, {required bool marked}) {
    final at = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final place = Rect.fromCircle(center: at, radius: r);
    if (marked) {
      spread(canvas, rounded(place, r), r * 0.22, board.glow, strength: 1);
    }
    canvas.drawCircle(
      at,
      r,
      marked
          ? downward(place, board.ring.$1, board.ring.$2)
          : downward(place, const Color(0xFF9CA2D2), const Color(0xFF3B4072)),
    );
    final ring = max(marked ? 2.5 : 1.5, r * (marked ? 0.09 : 0.06));
    canvas.drawCircle(at, r - ring, Paint()..color = _night);
    final (name, ground) = _robots[avatar];
    final port = r - ring - max(0.5, r * 0.025);
    if (pictures.on('avatar-$name', Rect.fromCircle(center: at, radius: port))
        case final picture?) {
      canvas.drawCircle(at, port, picture);
      return;
    }
    // Some robot, if not this one.
    canvas.drawCircle(at, port, Paint()..color = ground);
    final head = Rect.fromCenter(center: at, width: r * 0.95, height: r * 0.8);
    canvas.drawRRect(
      rounded(head, r * 0.18),
      Paint()..color = const Color(0xFFC3C8EA),
    );
    for (final side in const [-1, 1]) {
      canvas.drawCircle(
        at.translate(side * r * 0.22, 0),
        r * 0.12,
        Paint()..color = _night,
      );
    }
  }

  // ---- what the players use

  @override
  void button(Canvas canvas, Size size, {required bool strong}) {
    final place = Offset.zero & size;
    final shape = rounded(place, size.height * 0.24);
    if (!strong) {
      _glass(canvas, shape);
      return;
    }
    // One that is lit from inside, and stands out from what it is on.
    spread(canvas, shape, size.height * 0.16, board.glow);
    canvas.drawRRect(shape, Paint()..color = board.buttonSide);
    final top = rounded(
      Rect.fromLTRB(0, 0, size.width, size.height * 0.94),
      size.height * 0.24,
    );
    canvas.drawRRect(
      top,
      Paint()
        ..shader = ui.Gradient.linear(place.topLeft, place.bottomRight, [
          board.button.$1,
          board.button.$2,
        ]),
    );
    canvas.drawRRect(
      top.deflate(0.75),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = ui.Gradient.linear(
          place.topCenter,
          place.bottomCenter,
          [const Color(0xB3FFFFFF), const Color(0x26FFFFFF)],
          [0, 0.6],
        ),
    );
  }

  @override
  Color buttonInk({required bool strong}) => strong ? board.ink : words;

  @override
  Color buttonGround({required bool strong}) =>
      strong ? board.buttonPlain : const Color(0xFF1B1F41);

  @override
  void cornerButton(Canvas canvas, Size size) =>
      _glass(canvas, rounded(Offset.zero & size, 9));

  @override
  Color get cornerInk => const Color(0xFFD3D7F5);

  @override
  void sheet(Canvas canvas, Size size, {required double corner}) {
    final shape = rounded(Offset.zero & size, corner);
    spread(canvas, shape, 14, board.glow, strength: 0.35);
    _glass(
      canvas,
      shape,
      top: const Color(0xFF2A2C5C),
      foot: const Color(0xFF14163A),
      line: board.sheetLine,
    );
  }

  @override
  InputDecoration nameBox(String label) => InputDecoration(
    labelText: label,
    labelStyle: TextStyle(color: lesserWords),
    floatingLabelStyle: TextStyle(color: lesserWords),
    fillColor: const Color(0xE6111430),
    border: _nameFrame(1.5, const Color(0x8C8D93C9)),
    enabledBorder: _nameFrame(1.5, const Color(0x8C8D93C9)),
    disabledBorder: _nameFrame(1.5, const Color(0x8C8D93C9)),
    focusedBorder: _nameFrame(2.5, board.glow),
  );

  static InputBorder _nameFrame(double width, Color colour) =>
      OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(10)),
        borderSide: BorderSide(color: colour, width: width),
      );

  /// Where the letters are in the picture of the name, but for the bulb over
  /// one of them, and how large they would be as letters of the font. The glow
  /// goes on beyond them.
  static const Rect _letters = Rect.fromLTRB(66, 44, 845, 274);
  static const double _lettersSize = 190;

  @override
  Widget title(double size, {Alignment alignment = Alignment.center}) =>
      PictureOfName(
        gameName,
        pictures['title'],
        letters: _letters,
        scale: size / _lettersSize,
        size: size,
        alignment: alignment,
      );
}

/// The colours of a lamp and of what goes with it.
@immutable
class Lamp {
  const Lamp({
    required this.bright,
    required this.deep,
    required this.rim,
    required this.token,
    this.card,
    this.shinesBlack = false,
  });

  /// Where it is brightest and where it is darkest, and the rim round it.
  final Color bright, deep, rim;

  /// The rim of a token that has it, as it is on the picture, and the small
  /// lamps on that.
  final (Color, Color) token;

  /// The ground of the cards that give it, if there are any.
  final Color? card;

  /// Whether it takes the light from what is round it, instead of giving any.
  final bool shinesBlack;
}

/// The light of the board, in all the colours that it is seen in. Where there
/// are two, the first is at the top or the left.
@immutable
class BoardLight {
  const BoardLight({
    required this.glow,
    required this.strip,
    required this.side,
    required this.panel,
    required this.ring,
    required this.button,
    required this.buttonPlain,
    required this.buttonSide,
    required this.ink,
    required this.sheetLine,
  });

  /// What it throws round it, and the line round whatever is marked.
  final Color glow;

  /// The strip along the edge of the table, and the side of the table.
  final Color strip;
  final (Color, Color) side;

  /// The hand that is marked, and the ring round its avatar.
  final (Color, Color) panel, ring;

  /// The button to press, the plain colour nearest to that, its side, and what
  /// is written on it.
  final (Color, Color) button;
  final Color buttonPlain, buttonSide, ink;

  /// The line round a sheet.
  final Color sheetLine;
}

/// The back of a card, from top to bottom, and the lamp on it.
typedef BackColours = ({Color light, Color dark, Color lamp});
