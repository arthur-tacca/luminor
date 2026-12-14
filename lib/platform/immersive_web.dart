import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'immersive.dart';

Immersive createImmersive() => _BrowserImmersive();

class _BrowserImmersive extends ChangeNotifier implements Immersive {
  _BrowserImmersive() {
    web.document.addEventListener(
      'fullscreenchange',
      ((web.Event _) => notifyListeners()).toJS,
    );
  }

  @override
  bool get isHandheld =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get isSupported => web.document.fullscreenEnabled;

  @override
  bool get isActive =>
      web.document.fullscreenElement != null ||
      // Opened from the home screen, the page has no browser bars to begin with.
      web.window
          .matchMedia('(display-mode: fullscreen), (display-mode: standalone)')
          .matches;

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
