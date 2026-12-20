import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'game_lock.dart';

GameLock createGameLock() => _BrowserGameLock();

class _BrowserGameLock implements GameLock {
  /// What the lock is called. Every tab on this site asks for the same one.
  static const String _name = 'luminor';

  /// Whether the browser has locks to give. An old one has not, and neither
  /// has a page that was not fetched securely.
  bool get _hasLocks => web.window.navigator.has('locks');

  /// What the browser is told to wait for before it takes the lock back:
  /// something that never comes. The lock goes when the tab does.
  JSPromise<JSAny?> _forGood() => Completer<JSAny?>().future.toJS;

  @override
  Future<bool> takeIfFree() {
    if (!_hasLocks) return Future.value(true);
    final answer = Completer<bool>();
    // If the browser will not say, the game is opened as it always was.
    void unknown([Object? _]) {
      if (!answer.isCompleted) answer.complete(true);
    }

    try {
      web.window.navigator.locks
          .request(
            _name,
            web.LockOptions(ifAvailable: true),
            ((web.Lock? lock) {
              if (!answer.isCompleted) answer.complete(lock != null);
              return lock == null ? null : _forGood();
            }).toJS,
          )
          .toDart
          .then((_) {}, onError: unknown);
    } on Object {
      unknown();
    }
    return answer.future;
  }

  @override
  Future<void> take() {
    if (!_hasLocks) return Future.value();
    final mine = Completer<void>();
    web.window.navigator.locks
        .request(
          _name,
          ((web.Lock? lock) {
            if (!mine.isCompleted) mine.complete();
            return _forGood();
          }).toJS,
        )
        .toDart
        // A request that fails leaves the tab waiting: a reload asks again.
        .then((_) {}, onError: (Object _) {});
    return mine.future;
  }
}
