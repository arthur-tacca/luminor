import 'dart:convert';

import 'rules.dart';
import 'state.dart';

/// Changes whenever the layout of a saved game changes, so that an old save
/// is dropped instead of being misread.
const int _saveVersion = 2;

/// Turns a game in progress into text that [restoreGame] can read back.
String saveGame(Rules rules, GameState state) => jsonEncode({
  'version': _saveVersion,
  'data': rules.data.fingerprint,
  'state': state.toJson(),
});

/// Reads a game written by [saveGame].
///
/// Returns null when there is nothing usable: the text is damaged, it was
/// written by another version, the cards have changed since, or the game it
/// describes does not hold together.
GameState? restoreGame(Rules rules, String? text) {
  if (text == null) return null;
  try {
    final map = jsonDecode(text) as Map<String, dynamic>;
    if (map['version'] != _saveVersion) return null;
    if (map['data'] != rules.data.fingerprint) return null;
    final state = GameState.fromJson(map['state']);
    return rules.inconsistency(state) == null ? state : null;
  } on Object {
    // Whatever went wrong, the save cannot be used.
    return null;
  }
}
