import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/converters/spoken_metal.dart';
import 'package:omnicalc/core/math_engine/dec.dart';
import 'package:omnicalc/core/math_engine/metals.dart';
import 'package:omnicalc/data/repositories/metal_repository.dart';
import 'package:omnicalc/data/storage/key_value_store.dart';

String reply(String symbol, Object price, {String currency = 'USD'}) =>
    jsonEncode({
      'symbol': symbol,
      'currency': currency,
      'price': price,
      'updatedAt': '2026-12-26T05:00:00Z',
    });

void main() {
  test('price of a gram matches an independent calculation', () {
    Dec india(String usd) => pureGramPrice(
      usdPerOunce: usd.dec,
      localPerUsd: '92.913407'.dec,
      dutyPercent: 15.dec,
    ).roundTo(8);
    expect(india('3636.98999'), '12494.22704008'.dec);
    expect(india('42.622002'), '146.42024624'.dec);
  });

  test('a jewellery bill adds up', () {
    final b = jewelleryBill(
      metal: '114447.10'.dec,
      makingPercent: 10.dec,
      taxPercent: 3.dec,
    );
    expect(
      (b.making, b.tax, b.total),
      ('11444.71'.dec, '3776.75'.dec, '129668.56'.dec),
    );
  });

  for (final (said, meaning) in [
    ('2.783 grams of gold', '2.783 g gold 24'),
    ('2.783 grams gold', '2.783 g gold 24'),
    ('gold 10 grams', '10 g gold 24'),
    ('gold rate today', '1 g gold 24'),
    ("What is today's gold price?", '1 g gold 24'),
    ('22 karat gold 1 tola', '1 tola gold 22'),
    ('twenty two carat gold five grams', '5 g gold 22'),
    ('5 grams of 18k gold', '5 g gold 18'),
    ('price of 2 sovereigns of 22k gold in rupees', '2 sovereign gold 22'),
    ('half a kilo of silver', '0.5 kg silver 999'),
    ('925 silver 20 gm', '20 g silver 925'),
    ('one troy ounce of gold', '1 ozt gold 24'),
    ('silver rate per kg', '1 kg silver 999'),
    ('gold loan', null),
    ('gold and silver', null),
    ('5 km gold', null),
    ('9 karat gold 5 grams', null),
    ('golden', null),
    ('-5 grams gold', null),
    ('', null),
  ]) {
    test('metal: $said', () {
      expect(parseSpokenMetal(said)?.toString(), meaning);
    });
  }

  group('prices', () {
    test('download, save and reload', () async {
      final store = MemoryStore();
      final m = MetalRepository(
        store,
        fetcher: (s) async => reply(s, s == 'XAU' ? 3700.5 : 43),
      );
      expect(await m.refresh(), isTrue);
      expect(m.snapshot.gold, '3700.5'.dec);
      final again = MetalRepository(store);
      await again.load();
      expect(again.snapshot.silver, 43.dec);
      expect(again.snapshot.bundled, isFalse);
    });

    test('offline or nonsense replies keep the old prices', () async {
      for (final f in <MetalFetcher>[
        (_) async => throw Exception('offline'),
        (_) async => 'x',
        (_) async => '[]',
        (s) async => reply(s, 0),
        (s) async => reply(s, 43),
        (s) async => reply(s, 3700),
        (s) async => reply('XAU', 3700),
        (s) async => reply(s, s == 'XAU' ? 3700 : 43, currency: 'EUR'),
        (s) async => reply(s, 'abc'),
      ]) {
        final m = MetalRepository(MemoryStore(), fetcher: f);
        expect(await m.refresh(), isFalse);
        expect(m.error, isNotNull);
        expect(m.snapshot.bundled, isTrue);
        expect(m.refreshing, isFalse);
      }
    });
  });
}
