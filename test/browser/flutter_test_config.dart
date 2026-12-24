import 'dart:async';

/// The shared setup in test/ reads fonts from disk, which browsers cannot do.
Future<void> testExecutable(FutureOr<void> Function() testMain) async =>
    testMain();
