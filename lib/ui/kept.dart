import 'dart:convert';

import '../game/game.dart';
import '../platform/storage.dart';
import 'pulse.dart';

/// What the last visit left behind.
class LastVisit {
  const LastVisit({
    this.names = const [],
    this.avatars = const [],
    this.otherNames = const [],
    this.otherAvatars = const [],
    this.game,
    this.look,
    this.pulse,
    this.reach,
    this.flicker,
    this.cardLights = false,
  });

  /// The names used last time, in turn order, and the avatars those players
  /// had.
  final List<String> names;
  final List<int> avatars;

  /// What those had typed for a name who sat that game out, row by row from
  /// the first of them, and the avatars that they had. One who had typed
  /// nothing is here with no name.
  final List<String> otherNames;
  final List<int> otherAvatars;

  /// The game as it was left, if there was one: unfinished, or over. With
  /// it is how it stood before its last turn, if that can be taken back.
  final SavedGame? game;

  /// Which look was chosen, by its id, or null while none has been.
  final String? look;

  /// How the lights in the tokens are to go up and down, by the name of the
  /// [Pulse], or null while nothing has been chosen.
  final String? pulse;

  /// How far down and up they are to go, or null while that has not been set.
  final Reach? reach;

  /// How quickly they are to flicker, in tenths of a hertz, or null while that
  /// has not been set.
  final int? flicker;

  /// Whether the lights on the cards are to go with them.
  final bool cardLights;
}

/// What is kept between visits: the players' names and avatars, the game
/// being played, and how everything is to look. This is the one place that
/// says what each is kept under and how it is written down.
///
/// None of it is precious. Whatever cannot be read is forgotten, and nobody
/// waits to hear that something was kept.
class Kept {
  const Kept(this._storage, this._rules);

  final Storage _storage;

  /// The game is written down for these rules and their cards, and one
  /// written for others is not read back.
  final Rules _rules;

  /// Every name begins with the name of the game. A browser keeps these for
  /// the whole site the page is on, and the other pages of that site may
  /// keep things of their own there.
  static const String _namesKey = 'luminor.names';
  static const String _avatarsKey = 'luminor.avatars';
  static const String _otherNamesKey = 'luminor.otherNames';
  static const String _otherAvatarsKey = 'luminor.otherAvatars';
  static const String _gameKey = 'luminor.game';
  static const String _lookKey = 'luminor.look';
  static const String _pulseKey = 'luminor.pulse';
  static const String _reachKey = 'luminor.reach';
  static const String _flickerKey = 'luminor.flicker';
  static const String _cardLightsKey = 'luminor.cardLights';

  /// Reads all of it. Each thing is read by itself: one that cannot be read
  /// is forgotten, and the others are read all the same.
  Future<LastVisit> read() async {
    final names = await _list(_namesKey, (name) => name as String);
    final avatars = await _list(
      _avatarsKey,
      (avatar) => (avatar as num).toInt(),
    );
    return LastVisit(
      names: names,
      avatars: avatars,
      otherNames: await _list(_otherNamesKey, (name) => name as String),
      otherAvatars: await _list(
        _otherAvatarsKey,
        (avatar) => (avatar as num).toInt(),
      ),
      game: restoreGame(_rules, await _storage.read(_gameKey)),
      look: await _storage.read(_lookKey),
      pulse: await _storage.read(_pulseKey),
      reach: switch (await _list(_reachKey, (part) => (part as num).toInt())) {
        [final least, final most]
            when 0 <= least && least <= most && most <= 100 =>
          (least: least, most: most),
        _ => null,
      },
      flicker: switch (int.tryParse(await _storage.read(_flickerKey) ?? '')) {
        final flicker?
            when slowestFlicker <= flicker && flicker <= quickestFlicker =>
          flicker,
        _ => null,
      },
      cardLights: await _storage.read(_cardLightsKey) == 'true',
    );
  }

  /// The list kept under [key], each thing in it as [read] makes of what was
  /// written. If any of it cannot be read, there is no list.
  Future<List<T>> _list<T>(String key, T Function(Object? written) read) async {
    try {
      final text = await _storage.read(key);
      if (text == null) return [];
      // Read here and now, so that what cannot be read is found out here.
      return [for (final written in jsonDecode(text) as List) read(written)];
    } on Object {
      return [];
    }
  }

  /// Keeps the names of those playing, in turn order.
  Future<void> keepNames(List<String> names) =>
      _storage.write(_namesKey, jsonEncode(names));

  /// Keeps the avatars of those playing, in the same order as their names.
  Future<void> keepAvatars(List<int> avatars) =>
      _storage.write(_avatarsKey, jsonEncode(avatars));

  /// Keeps what those have who sit the game out, for when they join again:
  /// the [names] that they have typed, row by row from the first of them, and
  /// their [avatars].
  Future<void> keepOthers(List<String> names, List<int> avatars) => [
    _storage.write(_otherNamesKey, jsonEncode(names)),
    _storage.write(_otherAvatarsKey, jsonEncode(avatars)),
  ].wait;

  /// Keeps the game as it now is, in place of how it was, and with it how
  /// it stood [before] the last turn, while that can be taken back. Both
  /// are kept under the one name, so that neither is ever kept without the
  /// other.
  Future<void> keepGame(GameState state, {GameState? before}) =>
      _storage.write(_gameKey, saveGame(_rules, state, before: before));

  /// Keeps which look was chosen, by its id.
  Future<void> keepLook(String look) => _storage.write(_lookKey, look);

  /// Keeps how the lights in the tokens are to go up and down, by the name of
  /// the [Pulse].
  Future<void> keepPulse(String pulse) => _storage.write(_pulseKey, pulse);

  /// Keeps how far down and up they are to go.
  Future<void> keepReach(Reach reach) =>
      _storage.write(_reachKey, jsonEncode([reach.least, reach.most]));

  /// Keeps how quickly they are to flicker, in tenths of a hertz.
  Future<void> keepFlicker(int flicker) =>
      _storage.write(_flickerKey, '$flicker');

  /// Keeps whether the lights on the cards are to go with them.
  Future<void> keepCardLights(bool cardLights) =>
      _storage.write(_cardLightsKey, '$cardLights');

  /// Keeps no game any more.
  Future<void> forgetGame() => _storage.write(_gameKey, null);
}
