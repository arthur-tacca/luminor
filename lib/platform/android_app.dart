import 'android_app_stub.dart'
    if (dart.library.js_interop) 'android_app_web.dart'
    as platform;

/// The Android app of the game, for whoever has the page open on a device
/// that could have that instead.
abstract class AndroidApp {
  factory AndroidApp() => platform.createAndroidApp();

  /// Where the newest release of it always is.
  static const String address =
      'https://github.com/arthur-tacca/luminor/releases/latest/download/luminor.apk';

  /// Whether to offer it here: this is a page in a browser on Android.
  bool get isOffered;

  /// Has the browser download it. That asks whatever it has to ask, and the
  /// page stays as it is. Must be called from a tap.
  void download();
}

/// For devices that cannot have it, for the app itself, and for tests.
class NoAndroidApp implements AndroidApp {
  const NoAndroidApp();

  @override
  bool get isOffered => false;

  @override
  void download() {}
}
