import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// A tap that does not reach what the test names fails the test, in all of
/// them. At first that is only a warning.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  WidgetController.hitTestWarningShouldBeFatal = true;
  await testMain();
}
