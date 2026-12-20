import 'game_lock_stub.dart'
    if (dart.library.js_interop) 'game_lock_web.dart'
    as platform;

/// The game is open in one tab of a browser at a time, its set-up screen
/// included. Two would each go their own way, with one place between them to
/// keep a game in.
///
/// The browser has locks for this. The tab that has this one is the tab the
/// game is open in, and it has it until it is closed. A tab that asks while
/// another has it waits its turn: as tabs are closed, the browser hands the
/// lock on, to one tab at a time.
///
/// Where the game cannot be open twice, or the browser has no such locks,
/// there is nothing to wait for.
abstract class GameLock {
  factory GameLock() => platform.createGameLock();

  /// Takes the lock if no other tab has it. Whether this tab has it now.
  Future<bool> takeIfFree();

  /// Waits for the lock, for as long as it takes. Completes when this tab
  /// has it.
  Future<void> take();
}

/// For platforms where the game cannot be open twice, and for tests.
class NoGameLock implements GameLock {
  const NoGameLock();

  @override
  Future<bool> takeIfFree() async => true;

  @override
  Future<void> take() async {}
}
