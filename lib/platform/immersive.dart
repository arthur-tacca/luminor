import 'package:flutter/foundation.dart';

import 'immersive_stub.dart'
    if (dart.library.js_interop) 'immersive_web.dart'
    as platform;

/// Full screen and landscape, where the platform offers them.
///
/// In a browser on a phone or tablet the page starts with the browser's bars
/// taking up room, and may be held upright. Going full screen has to be asked
/// for by the user tapping something, which is why the app opens with an
/// invitation to do so.
abstract class Immersive implements Listenable {
  factory Immersive() => platform.createImmersive();

  /// Whether this is a phone or tablet.
  bool get isHandheld;

  /// Whether full screen can be asked for here at all.
  bool get isSupported;

  /// Whether the app already fills the screen.
  bool get isActive;

  /// Goes full screen and asks for the screen to be kept in landscape.
  /// Does nothing where that is not possible. Must be called from a tap.
  Future<void> enter();
}

/// For platforms with nothing to do, and for tests.
class NoImmersive extends ChangeNotifier implements Immersive {
  NoImmersive({this.isHandheld = false});

  @override
  final bool isHandheld;

  @override
  bool get isSupported => false;

  @override
  bool get isActive => false;

  @override
  Future<void> enter() async {}
}
