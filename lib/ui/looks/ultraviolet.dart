import 'package:material_ui/material_ui.dart';

import '../../game/game.dart';
import 'pictures.dart';
import 'starlight.dart';

/// Starlight with a deep purple light in the place of the black one. It is what
/// a first visit gets, so the icon of the game and what is shown while the page
/// loads (web/index.html) go with it.
///
/// It is the same in everything else, but for what was violet there and could
/// be taken for a thing of the purple resource: the light of the board is aqua,
/// the backs of the third tier are like graphite, and two of the robots are on
/// another ground.
class Ultraviolet extends Starlight {
  /// It has the pictures of [starlight], but for some of its own.
  Ultraviolet(Starlight starlight)
    : super.withPictures(
        Pictures.over(starlight.pictures, 'assets/looks/ultraviolet', _isOwn),
      );

  /// Each of its own pictures has the name of the one that it is there instead
  /// of. Only the black light throws none about, so there is no such picture of
  /// that one.
  static bool _isOwn(String picture) =>
      picture.endsWith('-${Resource.black.name}') ||
      const {
        'planet',
        'back-3',
        'avatar-telly',
        'avatar-kit',
        'patron-5',
        'patron-6',
      }.contains(picture);

  @override
  String get id => 'ultraviolet';

  @override
  String get name => 'Ultraviolet';

  @override
  String wordFor(Resource resource) =>
      resource == Resource.black ? 'purple' : super.wordFor(resource);

  @override
  Lamp lampOf(Resource? resource) =>
      resource == Resource.black ? _purple : super.lampOf(resource);

  static const Lamp _purple = Lamp(
    bright: Color(0xFF6E22D4),
    deep: Color(0xFF2E0B6B),
    rim: Color(0xFFAE72FF),
    card: Color(0xFF57239C),
    token: (Color(0xFF4A168C), Color(0xFFD3A8FF)),
  );

  @override
  BoardLight get board => _aqua;

  static const BoardLight _aqua = BoardLight(
    glow: Color(0xFF4DF0E0),
    strip: Color(0xFFC9FFF8),
    side: (Color(0xFF1F5560), Color(0xFF0E2230)),
    panel: (Color(0xFF1C4F5E), Color(0xFF10283A)),
    ring: (Color(0xFFD6FFF9), Color(0xFF1FC3BE)),
    button: (Color(0xFF6CF7DC), Color(0xFF35C6E8)),
    buttonPlain: Color(0xFF50DEE2),
    buttonSide: Color(0xFF0E6470),
    ink: Color(0xFF062028),
    sheetLine: Color(0xFF3FAFB5),
  );

  @override
  Color get seed => const Color(0xFF2FC4C0);

  @override
  BackColours backOf(int tier) => tier == 3 ? _graphite : super.backOf(tier);

  static const BackColours _graphite = (
    light: Color(0xFF6F6961),
    dark: Color(0xFF2C2927),
    lamp: Color(0xFFEFE8DA),
  );
}
