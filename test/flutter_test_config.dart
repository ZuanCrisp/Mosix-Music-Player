import 'dart:async';

import 'package:mosix/models/theme_settings.dart';

/// Runs before every test file. Mosix defaults to its own theme on Android,
/// which is the platform tests run as; most tests were written against
/// Material, so they get it unless a test clears the override on purpose.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  debugDefaultThemeStyleOverride = AppThemeStyle.material;
  await testMain();
}
