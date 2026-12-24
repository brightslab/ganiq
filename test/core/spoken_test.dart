import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/converters/catalog.dart';
import 'package:omnicalc/core/converters/speech_grammar.dart';
import 'package:omnicalc/core/converters/spoken_conversion.dart';
import 'package:omnicalc/core/converters/unit.dart';
import 'package:omnicalc/core/math_engine/dec.dart';
import 'package:omnicalc/data/repositories/fx_repository.dart';

void main() {
  final parser = SpokenConversionParser(
    buildUnitRegistry(),
    // CUP, TRY and ALL are real codes that are also ordinary words.
    [...bundledRates.rates.keys, 'CUP', 'ALL'],
  );

  group('numbers', () {
    for (final (said, value) in [
      ('5', '5'),
      ('twenty five', '25'),
      ('two hundred and fifty', '250'),
      ('twenty five hundred', '2500'),
      ('one hundred five thousand two', '105002'),
      ('two and a half', '2.5'),
      ('two and a half lakh', '250000'),
      ('3 crore 20 lakh', '32000000'),
      ('1.5 million', '1500000'),
      ('one point two five', '1.25'),
      ('point five', '0.5'),
      ('half', '0.5'),
      ('half a', '0.5'),
      ('a hundred', '100'),
      ('a', '1'),
      ('a quarter', '0.25'),
      ('minus forty', '-40'),
      ('-40', '-40'),
      ('1/2', '0.5'),
      ('5 1/2', '5.5'),
      ('5 k', '5000'),
      ('zero', '0'),
    ]) {
      test(said, () => expect(parseSpokenNumber(said.split(' ')), value.dec));
    }
    for (final bad in [
      'five six',
      'twenty thirty',
      'five twenty',
      'and',
      'hundred',
      'lakh',
      'five lakh crore',
      'five thousand thousand',
      '1/0',
      '5 6',
      'point',
      'five and',
      'five banana',
      'half half',
      'minus',
      '',
    ]) {
      test('rejects "$bad"', () {
        expect(parseSpokenNumber(bad.isEmpty ? [] : bad.split(' ')), isNull);
      });
    }
  });

  group('sentences', () {
    for (final (said, meaning) in [
      ('5 kilometres to miles', '5 km > mi'),
      ('Convert five kilometers to miles.', '5 km > mi'),
      ('5km to miles', '5 km > mi'),
      ('what is 10 inches in centimetres?', '10 in > cm'),
      ("what's 10 in in cm", '10 in > cm'),
      ('5 in to cm', '5 in > cm'),
      ('km to miles', '1 km > mi'),
      ('how many miles in 5 kilometers', '5 km > mi'),
      ('how many grams are there in a tola', '1 tola > g'),
      ('how many rupees is 100 dollars', '100 USD > INR'),
      ('how much is 100 dollars in rupees', '100 USD > INR'),
      ('100 dollars to rupees', '100 USD > INR'),
      (r'$100 to rupees', '100 USD > INR'),
      (r'$2 million in INR', '2000000 USD > INR'),
      ('₹2 lakh to dollars', '200000 INR > USD'),
      ('Rs 500 to USD', '500 INR > USD'),
      ('Rs. 2 lakh in dollars', '200000 INR > USD'),
      ('500 rs to usd', '500 INR > USD'),
      ('10k usd to inr', '10000 USD > INR'),
      ('50 Singapore dollars to Indian rupees', '50 SGD > INR'),
      ('10 pounds to kilos', '10 lb > kg'),
      ('10 pounds to dollars', '10 GBP > USD'),
      ('8 ounces to grams', '8 oz > g'),
      ('8 ounces to ml', '8 floz_us > ml'),
      ('two cups to millilitres', '2 cup_us > ml'),
      ('5 feet 10 inches to centimetres', '70 in > cm'),
      ('5\'10" in cm', '70 in > cm'),
      ('five foot ten inches in cm', '70 in > cm'),
      ('10 pounds 4 ounces to kg', '164 oz > kg'),
      ('minus 40 celsius to fahrenheit', '-40 c > f'),
      ('98.6°F to °C', '98.6 f > c'),
      ('100 degrees fahrenheit in celsius', '100 f > c'),
      ('300 k to celsius', '300 k > c'),
      ('two acres to square feet', '2 acre > sqft'),
      ('1200 sq ft to gaj', '1200 sqft > sqyd'),
      ('1 bigha to acres', '1 bigha_up > acre'),
      ('1 west bengal bigha to acres', '1 bigha_wb > acre'),
      ('100 km/h to mph', '100 kmh > mph'),
      ('60 miles per hour to kilometres per hour', '60 mph > kmh'),
      ('5 minutes per kilometre to minutes per mile', '5 min_km > min_mi'),
      ('two and a half lakh rupees to dollars', '250000 INR > USD'),
      ('half a kilo to pounds', '0.5 kg > lb'),
      ('1,250.5 m to feet', '1250.5 m > ft'),
      ('16 GB to MB', '16 gb > mb'),
      ('100 try to usd', '100 TRY > USD'),
      ('5 km', '5 km > mi'),
      // As Whisper writes them.
      ('5 feet 10 inches 2 centimetres.', '70 in > cm'),
      ('10 inches 2 centimetres', '10 in > cm'),
      ('5 miles two kilometres', '5 mi > km'),
      ('5 feet 2 inches', '62 in > mi'),
      ('5 feet 2 inches to cm', '62 in > cm'),
      ('2-and-a-half acres to square feet.', '2.5 acre > sqft'),
      ('10-inch to cm', '10 in > cm'),
      ('Convert 3 Biga to acres, please.', '3 bigha_up > acre'),
      (r'$1,500.50 to rupees', '1500.5 USD > INR'),
      ('2 canal to acres.', '2 kanal > acre'),
      ('Thank you.', null),
      ('100 dollars', '100 USD > INR'),
      // Not conversions; the search box must stay a search box.
      ('home loan', null),
      ('5 km to kilograms', null),
      ('1200*18%', null),
      ('acre', null),
      ('land', null),
      ('5', null),
      ('5 km to', null),
      ('to', null),
      ('', null),
      ('convert', null),
      ('how many miles in', null),
    ]) {
      test(said, () => expect(parser.parse(said)?.toString(), meaning));
    }

    test('every unit can be asked for by its first name', () {
      final reg = buildUnitRegistry();
      for (final d in reg.dimensions) {
        for (final u in d.units) {
          final r = parser.parse('3 ${u.symbol} to ${u.symbol}');
          expect(r?.dimension, d.id, reason: u.id);
        }
      }
    });

    test("the user's own units work", () {
      final reg = buildUnitRegistry()
        ..applyOverrides([
          UnitOverride(
            dimensionId: 'area',
            unitId: 'mine',
            factor: 500.dec,
            name: 'Dhur',
            symbol: 'dhur',
          ),
        ]);
      expect(
        SpokenConversionParser(
          reg,
          const [],
        ).parse('3 dhurs to acres').toString(),
        '3 mine > acre',
      );
    });

    test('hostile text is refused quickly', () {
      final w = Stopwatch()..start();
      for (final s in [
        'five ' * 5000,
        '5 feet ' * 12,
        '9' * 159,
        '1 a ' * 40,
        '\$' * 160,
        '5 feet 1 feet 1 feet 1 inch 1 inch 1 inch to cm',
      ]) {
        parser.parse(s);
      }
      expect(w.elapsedMilliseconds, lessThan(1000));
    });
  });

  test('speech grammar has plain words, and no broken references', () {
    final reg = buildUnitRegistry()
      ..applyOverrides([
        UnitOverride(
          dimensionId: 'area',
          unitId: 'mine',
          factor: 500.dec,
          name: 'A<b>&"',
          symbol: 'x',
        ),
      ]);
    final xml = buildSpeechGrammar(reg, bundledRates.rates.keys);
    final defined = RegExp(r'<rule id="(\w+)"')
        .allMatches(xml)
        .map((m) => m[1])
        .toList();
    final used = RegExp(r'uri="#(\w+)"').allMatches(xml).map((m) => m[1]);
    expect(defined.toSet().length, defined.length);
    expect(defined.toSet().containsAll(used), isTrue);
    expect(xml, isNot(contains('<b>')));
    expect(xml, contains('kilometers'));
    expect(xml, contains('xml:lang="$grammarLanguageSlot"'));
  });
}
