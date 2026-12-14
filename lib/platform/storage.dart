import 'package:shared_preferences/shared_preferences.dart';

/// A few small pieces of text kept on the device between visits: the players'
/// names and the game in progress. Nothing here is precious: if it is lost,
/// the app simply starts fresh.
abstract class Storage {
  Future<String?> read(String key);

  /// Stores [value], or removes the entry when it is null.
  Future<void> write(String key, String? value);
}

/// Keeps the entries in the platform's preferences (the browser's local
/// storage on the web).
class DeviceStorage implements Storage {
  final _preferences = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) async {
    try {
      return await _preferences.getString(key);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> write(String key, String? value) async {
    try {
      if (value == null) {
        await _preferences.remove(key);
      } else {
        await _preferences.setString(key, value);
      }
    } on Object {
      // Storage may be full or switched off. The game goes on without it.
    }
  }
}

/// Keeps the entries in memory only. Used in tests.
class MemoryStorage implements Storage {
  MemoryStorage([Map<String, String>? entries]) : entries = entries ?? {};

  final Map<String, String> entries;

  @override
  Future<String?> read(String key) async => entries[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      entries.remove(key);
    } else {
      entries[key] = value;
    }
  }
}
