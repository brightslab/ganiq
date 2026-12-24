import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/math_engine/dec.dart';
import 'package:omnicalc/core/math_engine/dec_math.dart';
import 'package:omnicalc/core/math_engine/expression.dart';

Matcher calcError(String part) => throwsA(
  isA<CalcException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  group('Dec', () {
    test('has no binary drift', () {
      expect('0.1'.dec + '0.2'.dec, '0.3'.dec);
      var sum = Dec.zero;
      for (var i = 0; i < 10000; i++) {
        sum = sum + '0.01'.dec;
      }
      expect(sum, 100.dec);
    });

    test('division and remainder', () {
      expect((Dec.one / 3.dec).toString(), '0.${'3' * 40}');
      expect((2.dec / 3.dec).toString(), '0.${'6' * 39}7');
      expect(('1e20'.dec / '1e-20'.dec), '1e40'.dec);
      expect((-7).dec.remainder(3.dec), (-1).dec);
      expect(() => Dec.one / Dec.zero, calcError('zero'));
    });

    test('rounding modes', () {
      expect('2.345'.dec.money, '2.35'.dec);
      expect('-2.345'.dec.money, '-2.35'.dec);
      expect('2.345'.dec.roundTo(2, Rounding.halfEven), '2.34'.dec);
      expect('2.341'.dec.roundTo(2, Rounding.up), '2.35'.dec);
      expect('2.349'.dec.roundTo(2, Rounding.down), '2.34'.dec);
      expect('0.0001'.dec.roundTo(2), Dec.zero);
      expect('0.0001'.dec.roundTo(2, Rounding.up), '0.01'.dec);
      expect('-1.2'.dec.floor(), (-2).dec);
      expect('-1.2'.dec.ceil(), (-1).dec);
      expect('1234567'.dec.roundSignificant(3), '1230000'.dec);
    });

    test('ordering and equality across scales', () {
      expect('1.50'.dec, '1.5'.dec);
      expect('1.50'.dec.hashCode, '1.5'.dec.hashCode);
      expect('-3'.dec < '-2.9'.dec, isTrue);
      expect('-30'.dec < '-2.9'.dec, isTrue);
      expect('100'.dec > '99.99'.dec, isTrue);
      expect('1e-30'.dec > Dec.zero, isTrue);
    });

    test('formatting round-trips', () {
      for (final s in [
        '0',
        '100',
        '-0.005',
        '123456789.123456789',
        '1200000',
      ]) {
        expect(Dec.parse(s).toString(), s);
        expect(Dec.parse(Dec.parse(s).toScientific()), Dec.parse(s));
      }
      expect('5'.dec.toFixed(2), '5.00');
      expect('-0.5'.dec.toFixed(2), '-0.50');
      expect('1234.5'.dec.toDouble(), 1234.5);
    });

    test('rejects malformed text', () {
      for (final s in [
        '',
        '.',
        '-',
        '1.2.3',
        'abc',
        '1e',
        'NaN',
        'Infinity',
        '1e999999',
        '1;2',
        '0x10',
        '9' * 401,
      ]) {
        expect(Dec.tryParse(s), isNull, reason: s);
      }
    });
  });

  group('DecMath against 40-digit references', () {
    void near(Dec actual, String expected) => expect(
      (actual - expected.dec).abs() < '1e-36'.dec,
      isTrue,
      reason: '$actual vs $expected',
    );

    test('roots, logs, exponentials', () {
      near(DecMath.sqrt(2.dec), '1.4142135623730950488016887242096980785696');
      near(DecMath.ln(3.dec), '1.0986122886681096913952452369225257046474');
      near(DecMath.exp(3.dec), '20.085536923187667740928529654581717896987');
      near(DecMath.e, '2.7182818284590452353602874713526624977572');
      expect(DecMath.sqrt('1e-10'.dec), '1e-5'.dec);
      expect(DecMath.sqrt(144.dec), 12.dec);
      expect(DecMath.log10('1e-7'.dec), (-7).dec);
      near(DecMath.exp(DecMath.ln('0.97'.dec)), '0.97');
      near(DecMath.exp(DecMath.ln('123.456'.dec)) / 100.dec, '1.23456');
      expect(DecMath.pow((-2).dec, 3.dec), (-8).dec);
      expect(DecMath.pow(2.dec, (-2).dec), '0.25'.dec);
      near(DecMath.cbrt((-27).dec), '-3');
    });

    test('trigonometry', () {
      void close(Dec a, double b) => expect(a.toDouble(), closeTo(b, 1e-14));
      expect(DecMath.sin(30.dec, AngleUnit.degrees), '0.5'.dec);
      expect(DecMath.sin(180.dec, AngleUnit.degrees), Dec.zero);
      expect(DecMath.cos(90.dec, AngleUnit.degrees), Dec.zero);
      expect(DecMath.cos(60.dec, AngleUnit.degrees), '0.5'.dec);
      expect(DecMath.sin(36000030.dec, AngleUnit.degrees), '0.5'.dec);
      expect(DecMath.tan(45.dec, AngleUnit.degrees), Dec.one);
      expect(DecMath.sin(DecMath.pi), Dec.zero);
      close(DecMath.sin(1.dec), 0.8414709848078965);
      close(DecMath.sin((-1).dec), -0.8414709848078965);
      close(DecMath.cos(100.dec), 0.8623188722876839);
      close(DecMath.atan('2.5'.dec), 1.1902899496825317);
      close(DecMath.sinh('1.2'.dec), 1.5094613554121725);
      expect(DecMath.asin('0.5'.dec, AngleUnit.degrees), 30.dec);
      expect(DecMath.acos((-1).dec, AngleUnit.degrees), 180.dec);
      expect(DecMath.atan(1.dec, AngleUnit.degrees), 45.dec);
      expect(
        () => DecMath.tan(90.dec, AngleUnit.degrees),
        calcError('undefined'),
      );
    });

    test('domain errors and limits', () {
      expect(() => DecMath.sqrt((-1).dec), calcError('negative'));
      expect(() => DecMath.ln(Dec.zero), calcError('above zero'));
      expect(() => DecMath.asin(2.dec), calcError('-1 to 1'));
      expect(() => DecMath.factorial(2001.dec), calcError('2000'));
      expect(() => DecMath.factorial('1.5'.dec), calcError('whole'));
      expect(() => DecMath.pow(9.dec, '99999'.dec), calcError('too large'));
      expect(() => DecMath.pow(9.dec, '1e30'.dec), calcError('too large'));
    });
  });

  group('Expressions', () {
    Dec ev(String s, {AngleUnit a = AngleUnit.degrees, Dec? ans}) =>
        ExpressionEvaluator(angleUnit: a, answer: ans).evaluate(s);

    test('precedence and grouping', () {
      final cases = {
        '2+3×4': '14',
        '(2+3)×4': '20',
        '10−4−3': '3',
        '100÷10÷2': '5',
        '2^3^2': '512',
        '−2^2': '-4',
        '(−2)^2': '4',
        '2^−1': '0.5',
        '5×−3': '-15',
        '2(3+4)': '14',
        '5!': '120',
        '3!^2': '36',
        '√9+1': '4',
        '√(16)×2': '8',
        '17 mod 5': '2',
        '1.5E3+1': '1501',
        '7²': '49',
        '1,000+1': '1001',
        'log(1000)': '3',
        'sin(30)+cos(60)': '1',
        'abs(−4)': '4',
        '2³√(8)': '4',
        'cbrt(27)': '3',
      };
      cases.forEach((k, v) => expect(ev(k), Dec.parse(v), reason: k));
    });

    test('percent works like a desk calculator', () {
      expect(ev('200+10%'), 220.dec);
      expect(ev('200−10%'), 180.dec);
      expect(ev('200×10%'), 20.dec);
      expect(ev('50%'), '0.5'.dec);
      expect(ev('100+5%+5%'), '110.25'.dec);
    });

    test('constants, Ans and inverse names', () {
      expect(ev('2π') > '6.28'.dec, isTrue);
      expect(ev('Ans×2', ans: 21.dec), 42.dec);
      expect(ev('asin(0.5)'), 30.dec);
      expect(ev('exp(0)'), 1.dec);
      expect(ev('ln(e)').roundTo(35), 1.dec);
      expect(ev('sinh(0)'), Dec.zero);
    });

    test('malformed input gives a message, never a crash', () {
      for (final s in [
        '',
        '1+',
        '(1',
        '1)',
        '×2',
        '1..2',
        '1.2.3',
        'foo(1)',
        'sin',
        'sin 3',
        '1÷0',
        '0^−1',
        '()',
        '%',
        '!',
        '1;2',
        r'$x',
        '(' * 200,
        '−' * 300,
        '9^9^9^9',
        '1' * 600,
      ]) {
        expect(() => ev(s), throwsA(isA<CalcException>()), reason: s);
      }
    });

    test('live preview tolerates unfinished entry', () {
      const e = ExpressionEvaluator();
      expect(e.preview('12+'), 12.dec);
      expect(e.preview('2×(3+4'), 14.dec);
      expect(e.preview('2×('), 2.dec);
      expect(e.preview('sin('), isNull);
      expect(e.preview(''), isNull);
    });
  });
}
