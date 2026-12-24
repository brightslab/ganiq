// Checks the real exchange-rate and metal and fund price services. Needs internet, so it is not in test/.
// Run: flutter test tool/live_fx_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/data/repositories/fund_repository.dart';
import 'package:omnicalc/data/repositories/fx_repository.dart';
import 'package:omnicalc/data/repositories/metal_repository.dart';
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

  test('downloads live gold and silver prices', () async {
    HttpOverrides.global = null;
    final m = MetalRepository(MemoryStore());
    expect(await m.refresh(), isTrue, reason: m.error);
    expect(m.isStale, isFalse);
    // ignore: avoid_print
    print(
      'gold ${m.snapshot.gold}, silver ${m.snapshot.silver} '
      'as of ${m.snapshot.asOf}',
    );
  });

  test('downloads live fund prices', () async {
    HttpOverrides.global = null;
    final r = FundRepository(
      MemoryStore(),
      () => File('assets/data/funds.json').readAsString(),
    );
    await r.load();
    final count = r.funds.length;
    expect(await r.refresh(), isTrue, reason: r.error);
    // ignore: avoid_print
    print('${r.funds.length} of $count funds as of ${r.asOf}');
  });
}
