import 'dart:async';

import 'package:cupertino_native_better/cupertino_native_better.dart'
    show PlatformVersion, PlatformViewGuard;
import 'package:fake_async/fake_async.dart';

/// Makes native-glass widget tests deterministic on Linux, macOS and CI.
///
/// The package's debug hot-restart guard schedules a 500 ms timer on the first
/// LiquidGlassContainer. If that timer is first created inside a widget test,
/// Flutter's test binding reports it as a leaked timer during teardown.
/// Force the package's supported Flutter fallback for host tests and let the
/// guard's one-time timer expire before the individual tests start. Production
/// iOS builds continue to use the native Liquid Glass implementation.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // This package intentionally exposes the fallback switch for test setup.
  // ignore: invalid_use_of_visible_for_testing_member
  PlatformVersion.debugForceFallbacks = true;
  fakeAsync((async) {
    PlatformViewGuard.ensureScheduled();
    async.elapse(const Duration(seconds: 1));
  });
  assert(
    PlatformViewGuard.isReady,
    'cupertino_native_better platform-view guard did not become ready.',
  );
  await testMain();
}
