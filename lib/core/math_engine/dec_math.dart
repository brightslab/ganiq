/// Transcendental functions for [Dec], computed in fixed-point BigInt.
///
/// No `double` is involved, so results are identical on every device.
library;

import 'dec.dart';

enum AngleUnit { degrees, radians }

abstract final class DecMath {
  static const int _digits = 60;
  static final BigInt _s = pow10(_digits);

  static const String _piText =
      '3.14159265358979323846264338327950288419716939937510'
      '582097494459230781640628620899862803482534211706798214808651';
  static const String _ln2Text =
      '0.693147180559945309417232121458176568075500134360255254120680009493393621969';
  static const String _ln10Text =
      '2.302585092994045684017991454684364207601101488628772976033327900967572609677';

  static BigInt _constant(String text, int digits) =>
      BigInt.parse(text.replaceFirst('.', '').substring(0, digits + 1));

  static final BigInt _pi = _constant(_piText, _digits);
  static final BigInt _ln2 = _constant(_ln2Text, _digits);
  static final BigInt _ln10 = _constant(_ln10Text, _digits);

  static final Dec pi = Dec.parse(_piText);
  static final Dec e = exp(Dec.one);

  static final Dec _tiny = Dec(BigInt.one, 25);
  static final Dec _noise = Dec(BigInt.one, 30);

  // ---- fixed-point helpers -------------------------------------------------

  static BigInt _toFixed(Dec v, [int digits = _digits]) {
    final shift = digits - v.scale;
    return shift >= 0 ? v.unscaled * pow10(shift) : v.unscaled ~/ pow10(-shift);
  }

  static Dec _fromFixed(BigInt v, [int exp10 = 0]) => Dec(v, _digits - exp10);
  static BigInt _mul(BigInt a, BigInt b) => a * b ~/ _s;
  static BigInt _div(BigInt a, BigInt b) => a * _s ~/ b;

  static BigInt _isqrt(BigInt n) {
    if (n <= BigInt.one) return n;
    var x = BigInt.one << ((n.bitLength + 1) >> 1);
    while (true) {
      final y = (x + n ~/ x) >> 1;
      if (y >= x) return x;
      x = y;
    }
  }

  // ---- roots, exponentials, logarithms -------------------------------------

  static Dec sqrt(Dec v) {
    if (v.isNegative) {
      throw const CalcException('Square root of a negative number');
    }
    if (v.isZero) return v;
    // Scale so the integer root carries ~50 digits, with an even exponent.
    var shift = 100 - digitCount(v.unscaled);
    if (shift < 0) shift = 0;
    if ((v.scale + shift).isOdd) shift++;
    return Dec(_isqrt(v.unscaled * pow10(shift)), (v.scale + shift) ~/ 2);
  }

  static Dec cbrt(Dec v) {
    if (v.isNegative) return -cbrt(-v);
    if (v.isZero) return v;
    final root = exp(ln(v) / Dec.fromInt(3));
    // One third has no exact decimal, so recover exact roots such as 27 → 3.
    final snapped = root.roundSignificant(30);
    return snapped * snapped * snapped == v ? snapped : root;
  }

  static Dec ln(Dec v) {
    if (!v.isPositive) {
      throw const CalcException('Logarithm needs a number above zero');
    }
    if (v == Dec.one) return Dec.zero;
    // v = m × 10^k with m in [1, 10), then halve m into about [0.7, 1.4].
    var k = v.exponent;
    var m = _toFixed(Dec(v.unscaled, v.scale + k));
    if (k == -1) {
      // Avoid cancellation for values just below 1.
      k = 0;
      m = _toFixed(v);
    }
    var twos = 0;
    final hi = _s * BigInt.from(14) ~/ BigInt.from(10);
    final lo = _s * BigInt.from(7) ~/ BigInt.from(10);
    while (m > hi) {
      m >>= 1;
      twos++;
    }
    while (m < lo) {
      m <<= 1;
      twos--;
    }
    final y = _div(m - _s, m + _s);
    final y2 = _mul(y, y);
    var term = y;
    var sum = y;
    for (var n = 3; term != BigInt.zero; n += 2) {
      term = _mul(term, y2);
      sum += term ~/ BigInt.from(n);
    }
    return _fromFixed(
      sum * BigInt.two + _ln2 * BigInt.from(twos) + _ln10 * BigInt.from(k),
    );
  }

  static Dec log10(Dec v) {
    if (v.isPositive && v.unscaled == BigInt.one) {
      return Dec.fromInt(-v.scale); // exact powers of ten
    }
    return ln(v) / _fromFixed(_ln10);
  }

  static Dec exp(Dec v) {
    if (v.isZero) return Dec.one;
    if (v.exponent > 5) {
      if (v.isNegative) return Dec.zero;
      throw const CalcException('Result is too large');
    }
    final x = _toFixed(v);
    var k = x ~/ _ln10;
    if (x.isNegative) k -= BigInt.one;
    const halvings = 8;
    final r = (x - k * _ln10) >> halvings;
    var term = _s;
    var sum = _s;
    for (var n = 1; term != BigInt.zero; n++) {
      term = _mul(term, r) ~/ BigInt.from(n);
      sum += term;
    }
    for (var i = 0; i < halvings; i++) {
      sum = _mul(sum, sum);
    }
    return _fromFixed(sum, k.toInt());
  }

  static Dec pow(Dec base, Dec exponent) {
    if (exponent.isZero) return Dec.one;
    if (base.isZero) {
      if (exponent.isNegative) {
        throw const CalcException('Cannot divide by zero');
      }
      return Dec.zero;
    }
    if (base == Dec.one) return base;
    if (exponent.isInteger && exponent.exponent <= 5) {
      return base.powInt(exponent.toInt());
    }
    if (base.isNegative) {
      if (!exponent.isInteger) {
        throw const CalcException('Fractional power of a negative number');
      }
      final r = exp(exponent * ln(-base));
      return exponent.remainder(Dec.two).isZero ? r : -r;
    }
    return exp(exponent * ln(base));
  }

  static Dec factorial(Dec v) {
    if (v.isNegative || !v.isInteger) {
      throw const CalcException('Factorial needs a whole number, 0 or above');
    }
    if (v > Dec.fromInt(2000)) {
      throw const CalcException('Factorial is limited to 2000!');
    }
    var r = BigInt.one;
    for (var i = 2; i <= v.toInt(); i++) {
      r *= BigInt.from(i);
    }
    return Dec(r);
  }

  // ---- trigonometry --------------------------------------------------------

  static Dec sin(Dec v, [AngleUnit unit = AngleUnit.radians]) =>
      _wave(v, unit, cosine: false);
  static Dec cos(Dec v, [AngleUnit unit = AngleUnit.radians]) =>
      _wave(v, unit, cosine: true);

  static Dec tan(Dec v, [AngleUnit unit = AngleUnit.radians]) {
    final c = cos(v, unit);
    if (c.isZero) throw const CalcException('tan is undefined at this angle');
    return sin(v, unit) / c;
  }

  static Dec _wave(Dec v, AngleUnit unit, {required bool cosine}) {
    if (v.exponent > 40) {
      throw const CalcException('Angle is too large');
    }
    BigInt x;
    if (unit == AngleUnit.degrees) {
      final d = v.remainder(Dec.fromInt(360));
      x = _toFixed(d) * _pi ~/ (_s * BigInt.from(180));
    } else {
      if (v.abs() < _tiny) return cosine ? Dec.one : v;
      const wide = 100;
      final twoPi = _constant(_piText, wide) * BigInt.two;
      x = _toFixed(v, wide).remainder(twoPi) ~/ pow10(wide - _digits);
    }
    // sin/cos Taylor series on |x| <= 2π; 60 digits leave ample guard room.
    final x2 = _mul(x, x);
    var term = cosine ? _s : x;
    var sum = term;
    for (var n = cosine ? 1 : 2; term != BigInt.zero; n += 2) {
      term = -(_mul(term, x2) ~/ BigInt.from(n * (n + 1)));
      sum += term;
    }
    final r = _fromFixed(sum);
    // sin(180°) and sin(π) should read 0, not the residue of a rounded π.
    return r.abs() < _noise && v.abs() > _tiny ? Dec.zero : r;
  }

  static Dec _fromRadians(Dec v, AngleUnit unit) =>
      unit == AngleUnit.radians ? v : (v * Dec.fromInt(180) / pi).roundTo(36);

  static Dec atan(Dec v, [AngleUnit unit = AngleUnit.radians]) =>
      _fromRadians(_atan(v), unit);

  static Dec _atan(Dec v) {
    if (v.isNegative) return -_atan(-v);
    if (v < _tiny) return v;
    if (v > Dec.one) return pi / Dec.two - _atan(Dec.one / v);
    var x = _toFixed(v);
    for (var i = 0; i < 2; i++) {
      final root = _isqrt(_s * _s + x * x);
      x = _div(x, _s + root);
    }
    final x2 = _mul(x, x);
    var term = x;
    var sum = x;
    for (var n = 3; term != BigInt.zero; n += 2) {
      term = -_mul(term, x2);
      sum += term ~/ BigInt.from(n);
    }
    return _fromFixed(sum * BigInt.from(4));
  }

  static Dec asin(Dec v, [AngleUnit unit = AngleUnit.radians]) {
    if (v.abs() > Dec.one) {
      throw const CalcException('asin needs a value from -1 to 1');
    }
    final r = v.abs() == Dec.one
        ? pi / Dec.two * v
        : _atan(v / sqrt(Dec.one - v * v));
    return _fromRadians(r, unit);
  }

  static Dec acos(Dec v, [AngleUnit unit = AngleUnit.radians]) {
    if (v.abs() > Dec.one) {
      throw const CalcException('acos needs a value from -1 to 1');
    }
    return _fromRadians(pi / Dec.two - asin(v), unit);
  }

  static Dec sinh(Dec v) => v.abs() < _tiny ? v : (exp(v) - exp(-v)) / Dec.two;
  static Dec cosh(Dec v) => (exp(v) + exp(-v)) / Dec.two;
  static Dec tanh(Dec v) {
    if (v.abs() > Dec.fromInt(60)) return Dec.fromInt(v.sign);
    return sinh(v) / cosh(v);
  }
}
