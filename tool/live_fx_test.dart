// Checks the real exchange-rate service. Needs internet, so it is not in test/.
// Run: flutter test tool/live_fx_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/data/repositories/fx_repository.dart';
import 'package:omnicalc/data/storage/key_value_store.dart';

void main() {
  test('downloads and parses live rates', () async {
    HttpOverrides.global = null; // flutter_test blocks HTTP by default
    final fx = FxRepository(MemoryStore());
    expect(await fx.refresh(), isTrue, reason: fx.error);
    expect(fx.snapshot.source, FxSource.online);
    expect(fx.codes.length, greaterThan(100));
    // ignore: avoid_print
    print('${fx.codes.length} currencies as of ${fx.snapshot.asOf}');
  });
}
