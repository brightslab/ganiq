import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/converters/catalog.dart';
import 'package:omnicalc/core/math_engine/dec.dart';
import 'package:omnicalc/data/repositories/custom_unit_repository.dart';
import 'package:omnicalc/data/repositories/fx_repository.dart';
import 'package:omnicalc/data/repositories/history_repository.dart';
import 'package:omnicalc/data/repositories/settings_repository.dart';
import 'package:omnicalc/data/storage/file_store.dart';
import 'package:omnicalc/data/storage/key_value_store.dart';

String reply({Object? rates, String result = 'success'}) => jsonEncode({
  'result': result,
  'base_code': 'USD',
  'time_last_update_unix': 1830000000, // Dec 2027
  'rates': rates ?? {'USD': 1, 'EUR': 0.9, 'INR': 95.5, 'GBP': 0.8, 'JPY': 150},
});

void main() {
  group('FileStore', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('omnicalc_test'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('settings follow the app to its new name, once', () async {
      final old = Directory('${dir.path}/OmniCalc');
      final now = Directory('${dir.path}/Ganiq');
      await FileStore(old).write('settings', {'theme': 'dark'});
      await adoptOldFolder(old, now);
      expect(await FileStore(now).read('settings'), {'theme': 'dark'});
      expect(old.existsSync(), isFalse);
      await FileStore(old).write('settings', {'theme': 'light'});
      await adoptOldFolder(old, now);
      expect(await FileStore(now).read('settings'), {'theme': 'dark'});
    });

    test('round-trips, survives damage, and rejects path tricks', () async {
      final s = FileStore(dir);
      await s.write('settings', {'a': 1});
      expect(await s.read('settings'), {'a': 1});
      File('${dir.path}/settings.json').writeAsStringSync('{"a": 1');
      expect(await s.read('settings'), isNull);
      expect(File('${dir.path}/settings.json.bad').existsSync(), isTrue);
      expect(() => s.read('../evil'), throwsArgumentError);
      expect(await s.read('missing'), isNull);
    });

    test('rapid writes keep the last value', () async {
      final s = FileStore(dir);
      await Future.wait([for (var i = 0; i < 50; i++) s.write('k', i)]);
      expect(await s.read('k'), 49);
      expect(File('${dir.path}/k.json.tmp').existsSync(), isFalse);
    });
  });

  group('Exchange rates', () {
    test('works offline from the bundled snapshot', () async {
      final fx = FxRepository(
        MemoryStore(),
        fetcher: () async => throw const SocketException('offline'),
      );
      await fx.load();
      expect(await fx.refresh(), isFalse);
      expect(fx.error, contains("Couldn't reach"));
      expect(fx.snapshot.source, FxSource.bundled);
      expect(fx.cross('USD', 'INR'), '92.913407'.dec);
      expect(
        (fx.cross('EUR', 'INR') * fx.cross('INR', 'EUR')).roundTo(30),
        Dec.one,
      );
    });

    test('caches a good reply with its timestamp', () async {
      final store = MemoryStore();
      final fx = FxRepository(store, fetcher: () async => reply());
      expect(await fx.refresh(), isTrue);
      final again = FxRepository(store);
      await again.load();
      expect(again.snapshot.source, FxSource.online);
      expect(again.snapshot.asOf, fx.snapshot.asOf);
      expect(again.cross('USD', 'INR'), '95.5'.dec);
    });

    test('bad replies never replace good rates', () async {
      for (final body in [
        'not json',
        '[]',
        reply(result: 'error'),
        reply(rates: {'USD': 1, 'EUR': 0.9}),
        reply(
          rates: {
            'USD': 1, 'EUR': -1, 'INR': 95, 'GBP': 1, 'JPY': 150, //
          },
        ),
        reply(rates: 'x'),
      ]) {
        final fx = FxRepository(MemoryStore(), fetcher: () async => body);
        expect(await fx.refresh(), isFalse, reason: body);
        expect(fx.snapshot.source, FxSource.bundled);
        expect(fx.refreshing, isFalse);
      }
    });

    test('manual rates win, persist and can be removed', () async {
      final store = MemoryStore();
      final fx = FxRepository(store);
      await fx.setManualRate('INR', 100.dec);
      final again = FxRepository(store);
      await again.load();
      expect(again.cross('USD', 'INR'), 100.dec);
      await again.setManualRate('INR', null);
      expect(again.cross('USD', 'INR'), '92.913407'.dec);
      expect(
        () => again.setManualRate('INR', Dec.zero),
        throwsA(isA<CalcException>()),
      );
    });

    test('staleness follows the clock', () {
      FxRepository at(Duration d) =>
          FxRepository(MemoryStore(), clock: () => bundledRates.asOf.add(d));
      expect(at(const Duration(hours: 5)).isStale, isFalse);
      expect(at(const Duration(days: 3)).isStale, isTrue);
    });
  });

  test('history is capped, de-duplicated and tolerant', () async {
    final store = MemoryStore();
    final h = HistoryRepository(store);
    HistoryEntry e(String s) => HistoryEntry(
      moduleId: 'm',
      summary: s,
      inputs: const {},
      at: DateTime(2026),
    );
    await h.add(e('a'));
    await h.add(e('a'));
    expect(h.entries.length, 1);
    for (var i = 0; i < 250; i++) {
      await h.add(e('$i'));
    }
    expect(h.entries.length, HistoryRepository.maxEntries);
    expect(h.entries.first.summary, '249');
    store.data['history'] =
        '[{"module":1},null,"x",'
        '{"module":"m","summary":"ok","inputs":{},"at":"2026-01-01"}]';
    final again = HistoryRepository(store);
    await again.load();
    expect(again.entries.single.summary, 'ok');
  });

  test('settings and custom units persist and ignore junk', () async {
    final store = MemoryStore();
    final s = SettingsRepository(store);
    await s.update(
      (s) => s
        ..currencyCode = 'EUR'
        ..haptics = false,
    );
    final again = SettingsRepository(store);
    await again.load();
    expect((again.currencyCode, again.haptics), ('EUR', false));
    store.data['settings'] = '{"currency":"XXX","haptics":"yes","theme":7}';
    final junk = SettingsRepository(store);
    await junk.load();
    expect((junk.currencyCode, junk.haptics), ('INR', true));

    final units = CustomUnitRepository(store, buildUnitRegistry());
    await units.setFactor('area', 'bigha_up', 2500.dec);
    await units.addUnit('area', 'Plot', '', 50.dec);
    expect(
      () => units.addUnit('area', ' ', '', 5.dec),
      throwsA(isA<CalcException>()),
    );
    final registry = buildUnitRegistry();
    final units2 = CustomUnitRepository(store, registry);
    await units2.load();
    expect(registry.unit('area', 'bigha_up').factor, 2500.dec);
    expect(registry.unit('area', 'custom_1').symbol, 'Plot');
    await units2.reset('area', 'bigha_up');
    expect(registry.unit('area', 'bigha_up').factor, '2529.285264'.dec);
  });
}
