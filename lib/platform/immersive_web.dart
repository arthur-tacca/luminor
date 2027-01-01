import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'immersive.dart';

Immersive createImmersive() => _BrowserImmersive();

class _BrowserImmersive extends ChangeNotifier implements Immersive {
  _BrowserImmersive() {
    // Both of what [isActive] goes by, as the browser changes one after the
    // other. When full screen is left on a phone, [_display] may still say
    // that it is on at the time of the first of these events.
    final changed = ((web.Event _) => notifyListeners()).toJS;
    web.document.addEventListener('fullscreenchange', changed);
    _display.addEventListener('change', changed);
  }

  /// Whether the page is shown without the bars of the browser. That is so
  /// when it was opened from the home screen, and in most browsers also while
  /// it is full screen because it asked for that.
  final web.MediaQueryList _display = web.window.matchMedia(
    '(display-mode: fullscreen), (display-mode: standalone)',
  );

  @override
  bool get isHandheld =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get isSupported => web.document.fullscreenEnabled;

  @override
  bool get isActive =>
      web.document.fullscreenElement != null || _display.matches;

  @override
  Future<void> enter() async {
    try {
      await web.document.documentElement!.requestFullscreen().toDart;
    } on Object {
      // Refused or not available: carry on in the browser window.
      return;
    }
    try {
      // Browsers only allow this while full screen, and not all of them do.
      await web.window.screen.orientation.lock('landscape').toDart;
    } on Object {
      // The player can still turn the device themselves.
    }
  }
}
