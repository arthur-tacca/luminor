import 'dart:convert';

import '../game/game.dart';
import '../platform/storage.dart';
import 'board_layout.dart';

/// What the last visit left behind.
class LastVisit {
  const LastVisit({
    this.names = const [],
    this.avatars = const [],
    this.game,
    this.staging = StagingStyle.beside,
  });

  /// The names used last time, in turn order, and the avatars those players
  /// had.
  final List<String> names;
  final List<int> avatars;

  /// The game as it was left, if there was one: unfinished, or over.
  final GameState? game;

  /// Where a move is put together: the way chosen last time, of those being
  /// tried out.
  final StagingStyle staging;
}

/// What is kept between visits: the players' names and avatars, the game
/// being played, and the way of staging a move that was chosen. This is the
/// one place that says what each is kept under and how it is written down.
///
/// None of it is precious. Whatever cannot be read is forgotten, and nobody
/// waits to hear that something was kept.
class Kept {
  const Kept(this._storage, this._rules);

  final Storage _storage;

  /// The game is written down for these rules and their cards, and one
  /// written for others is not read back.
  final Rules _rules;

  static const String _namesKey = 'names';
  static const String _avatarsKey = 'avatars';
  static const String _gameKey = 'game';
  static const String _stagingKey = 'staging';

  /// Reads all of it.
  Future<LastVisit> read() async {
    var names = const <String>[];
    var avatars = const <int>[];
    try {
      final stored = await _storage.read(_namesKey);
      if (stored != null) names = (jsonDecode(stored) as List).cast<String>();
      final pictures = await _storage.read(_avatarsKey);
      if (pictures != null) {
        avatars = [
          for (final avatar in jsonDecode(pictures) as List)
            (avatar as num).toInt(),
        ];
      }
    } on Object {
      // Unreadable names and avatars are simply forgotten.
    }
    final staging = await _storage.read(_stagingKey);
    return LastVisit(
      names: names,
      avatars: avatars,
      game: restoreGame(_rules, await _storage.read(_gameKey)),
      staging: StagingStyle.values.asNameMap()[staging] ?? StagingStyle.beside,
    );
  }

  /// Keeps the names of those playing, in turn order.
  Future<void> keepNames(List<String> names) =>
      _storage.write(_namesKey, jsonEncode(names));

  /// Keeps the avatars of those playing, in the same order as their names.
  Future<void> keepAvatars(List<int> avatars) =>
      _storage.write(_avatarsKey, jsonEncode(avatars));

  /// Keeps the game as it now is, in place of how it was.
  Future<void> keepGame(GameState state) =>
      _storage.write(_gameKey, saveGame(_rules, state));

  /// Keeps no game any more.
  Future<void> forgetGame() => _storage.write(_gameKey, null);

  /// Keeps the way of staging a move that was chosen.
  Future<void> keepStaging(StagingStyle style) =>
      _storage.write(_stagingKey, style.name);
}
