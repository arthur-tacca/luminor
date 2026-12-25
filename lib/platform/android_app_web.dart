import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'android_app.dart';

AndroidApp createAndroidApp() => _ReleasedApp();

class _ReleasedApp implements AndroidApp {
  web.HTMLIFrameElement? _frame;

  @override
  bool get isOffered => defaultTargetPlatform == TargetPlatform.android;

  @override
  void download() {
    // In a frame that is not seen, so that the page itself goes nowhere, and a
    // phone that has the app of GitHub on it does not open that instead.
    _frame?.remove();
    _frame = web.HTMLIFrameElement()
      ..style.display = 'none'
      ..src = AndroidApp.address;
    web.document.body!.append(_frame!);
  }
}
