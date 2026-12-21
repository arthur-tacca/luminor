import 'dart:convert';

import 'rules.dart';
import 'state.dart';

/// Changes whenever the layout of a saved game changes, so that an old save
/// is dropped instead of being misread. A part that may be missing, as
/// [SavedGame.before] may, is added without a change: a save from before it
/// was added is read as one without it.
const int _saveVersion = 2;

/// A game in progress as it is saved: how it stands now, and how it stood
/// before the last turn, for that turn to be taken back.
class SavedGame {
  const SavedGame(this.state, {this.before});

  final GameState state;

  /// How the game stood when the last turn began, or null when there is no
  /// turn to take back.
  final GameState? before;
}

/// Turns a game in progress into text that [restoreGame] can read back.
String saveGame(Rules rules, GameState state, {GameState? before}) =>
    jsonEncode({
      'version': _saveVersion,
      'data': rules.data.fingerprint,
      'state': state.toJson(),
      'before': ?before?.toJson(),
    });

/// Reads a game written by [saveGame].
///
/// Returns null when there is nothing usable: the text is damaged, it was
/// written by another version, the cards have changed since, or the game it
/// describes does not hold together. How the game stood before its last
/// turn is read by itself: if that cannot be used, the game is read all the
/// same, with no turn to take back.
SavedGame? restoreGame(Rules rules, String? text) {
  if (text == null) return null;
  try {
    final map = jsonDecode(text) as Map<String, dynamic>;
    if (map['version'] != _saveVersion) return null;
    if (map['data'] != rules.data.fingerprint) return null;
    final state = GameState.fromJson(map['state']);
    if (rules.inconsistency(state) != null) return null;
    return SavedGame(state, before: _before(rules, map['before'], state));
  } on Object {
    // Whatever went wrong, the save cannot be used.
    return null;
  }
}

/// How the game stood before the turn that led to [state], if [json] says
/// so in a way that can be used: a game that holds together, between the
/// same players, waiting for one of them to act.
GameState? _before(Rules rules, Object? json, GameState state) {
  if (json == null) return null;
  try {
    final before = GameState.fromJson(json);
    if (before.firstPlayer != state.firstPlayer ||
        before.players.length != state.players.length ||
        before.phase != Phase.action ||
        rules.inconsistency(before) != null) {
      return null;
    }
    for (var i = 0; i < state.players.length; i++) {
      if (before.players[i].name != state.players[i].name) return null;
    }
    return before;
  } on Object {
    return null;
  }
}
