/// Arbitrary-precision base-10 number used by every formula in OmniCalc.
///
/// The value is `unscaled × 10^-scale`, so decimal literals such as 0.1 are
/// exact. Results are kept to [precision] significant digits (half-even),
/// which is far beyond currency needs; rounding to paise/cents is always an
/// explicit [roundTo] call made by the formula.
library;

enum Rounding { halfUp, halfEven, down, up }

class CalcException implements Exception {
  const CalcException(this.message);
  final String message;
  @override
  String toString() => message;
}

final List<BigInt> _pow10Cache = [BigInt.one];
final BigInt _ten = BigInt.from(10);

BigInt pow10(int n) {
  if (n < 0) throw ArgumentError.value(n, 'n');
  if (n > 2000) return _ten.pow(n);
  while (_pow10Cache.length <= n) {
    _pow10Cache.add(_pow10Cache.last * _ten);
  }
  return _pow10Cache[n];
}

int digitCount(BigInt v) {
  final a = v.abs();
  if (a == BigInt.zero) return 1;
  // log10(2) estimate is never more than one digit off.
  final est = ((a.bitLength - 1) * 0.30102999566398120).floor();
  return a >= pow10(est + 1)
      ? est + 2
      : a >= pow10(est)
      ? est + 1
      : est;
}

BigInt _divRound(BigInt n, BigInt d, Rounding mode) {
  final q = n ~/ d;
  final r = n.remainder(d);
  if (r == BigInt.zero) return q;
  final away = (n.isNegative != d.isNegative) ? -BigInt.one : BigInt.one;
  switch (mode) {
    case Rounding.down:
      return q;
    case Rounding.up:
      return q + away;
    case Rounding.halfUp:
    case Rounding.halfEven:
      final c = (r.abs() * BigInt.two).compareTo(d.abs());
      if (c > 0) return q + away;
      if (c < 0) return q;
      return mode == Rounding.halfUp || q.isOdd ? q + away : q;
  }
}

class Dec implements Comparable<Dec> {
  const Dec._(this.unscaled, this.scale);

  factory Dec(BigInt unscaled, [int scale = 0]) => _normal(unscaled, scale);
  factory Dec.fromInt(int v) => _normal(BigInt.from(v), 0);

  static const int precision = 40;

  /// Largest supported decimal exponent; beyond it we report overflow rather
  /// than freezing the UI on a million-digit number.
  static const int maxExponent = 20000;

  static final Dec zero = Dec._(BigInt.zero, 0);
  static final Dec one = Dec._(BigInt.one, 0);
  static final Dec two = Dec._(BigInt.two, 0);
  static final Dec ten = Dec._(BigInt.one, -1);
  static final Dec hundred = Dec._(BigInt.one, -2);

  final BigInt unscaled;
  final int scale;

  static final RegExp _pattern = RegExp(
    r'^([+-]?)(\d*)(?:\.(\d*))?(?:[eE]([+-]?\d{1,6}))?$',
  );

  static Dec? tryParse(String source) {
    final s = source.trim().replaceAll(',', '').replaceAll('−', '-');
    if (s.isEmpty || s.length > 400) return null;
    final m = _pattern.firstMatch(s);
    if (m == null) return null;
    final whole = m.group(2) ?? '';
    final frac = m.group(3) ?? '';
    if (whole.isEmpty && frac.isEmpty) return null;
    final exp = int.parse(m.group(4) ?? '0');
    if (exp.abs() > maxExponent) return null;
    var u = BigInt.parse('$whole$frac');
    if (m.group(1) == '-') u = -u;
    return _normal(u, frac.length - exp);
  }

  static Dec parse(String s) =>
      tryParse(s) ?? (throw FormatException('Not a number', s));

  /// Strips trailing zeros and rounds to [precision] significant digits.
  static Dec _normal(BigInt u, int s) {
    if (u == BigInt.zero) return zero;
    final extra = digitCount(u) - precision;
    if (extra > 0) {
      u = _divRound(u, pow10(extra), Rounding.halfEven);
      s -= extra;
    }
    while (true) {
      // Strip in chunks first: far fewer divisions for round numbers.
      if (u.remainder(pow10(8)) == BigInt.zero) {
        u = u ~/ pow10(8);
        s -= 8;
      } else if (u.remainder(_ten) == BigInt.zero) {
        u = u ~/ _ten;
        s -= 1;
      } else {
        break;
      }
    }
    final magnitude = digitCount(u) - s;
    if (magnitude > maxExponent) {
      throw const CalcException('Result is too large');
    }
    if (magnitude < -maxExponent) return zero;
    return Dec._(u, s);
  }

  bool get isZero => unscaled == BigInt.zero;
  bool get isNegative => unscaled.isNegative;
  bool get isPositive => !isNegative && !isZero;
  bool get isInteger => scale <= 0;
  int get sign => unscaled.sign;

  /// Position of the leading digit: 1–9.99 → 0, 10–99.9 → 1, 0.1 → -1.
  int get exponent => isZero ? 0 : digitCount(unscaled) - scale - 1;

  Dec operator +(Dec o) {
    if (isZero) return o;
    if (o.isZero) return this;
    // An addend too small to affect the kept digits can be skipped safely.
    if (exponent - o.exponent > precision + 5) return this;
    if (o.exponent - exponent > precision + 5) return o;
    if (scale == o.scale) return _normal(unscaled + o.unscaled, scale);
    return scale > o.scale
        ? _normal(unscaled + o.unscaled * pow10(scale - o.scale), scale)
        : _normal(unscaled * pow10(o.scale - scale) + o.unscaled, o.scale);
  }

  Dec operator -(Dec o) => this + (-o);
  Dec operator -() => isZero ? this : Dec._(-unscaled, scale);
  Dec operator *(Dec o) => _normal(unscaled * o.unscaled, scale + o.scale);

  Dec operator /(Dec o) {
    if (o.isZero) throw const CalcException('Cannot divide by zero');
    if (isZero) return zero;
    final shift = precision + 4 + digitCount(o.unscaled) - digitCount(unscaled);
    final up = shift > 0 ? shift : 0;
    return _normal(
      _stickyDiv(unscaled * pow10(up), o.unscaled),
      scale - o.scale + up,
    );
  }

  /// Truncating division that marks a non-zero remainder in the last digit, so
  /// the later half-even rounding cannot see a false tie.
  static BigInt _stickyDiv(BigInt n, BigInt d) {
    final q = n ~/ d;
    if (n.remainder(d) == BigInt.zero) return q;
    if (q.remainder(BigInt.from(5)) == BigInt.zero) {
      return q + (n.isNegative != d.isNegative ? -BigInt.one : BigInt.one);
    }
    return q;
  }

  /// Remainder with the sign of the dividend.
  Dec remainder(Dec o) {
    if (o.isZero) throw const CalcException('Cannot divide by zero');
    if (exponent - o.exponent > 1000) {
      throw const CalcException('Number is too large for this operation');
    }
    final s = scale > o.scale ? scale : o.scale;
    return _normal(
      (unscaled * pow10(s - scale)).remainder(o.unscaled * pow10(s - o.scale)),
      s,
    );
  }

  Dec abs() => isNegative ? -this : this;

  Dec roundTo(int places, [Rounding mode = Rounding.halfUp]) {
    if (scale <= places) return this;
    final drop = scale - places;
    if (drop > digitCount(unscaled) + 1 && mode != Rounding.up) return zero;
    return _normal(_divRound(unscaled, pow10(drop), mode), places);
  }

  Dec roundSignificant(int digits) => roundTo(digits - 1 - exponent);

  /// Money rounding: two places, half up.
  Dec get money => roundTo(2);

  Dec floor() {
    final t = roundTo(0, Rounding.down);
    return isNegative && t != this ? t - one : t;
  }

  Dec ceil() => -((-this).floor());

  /// Integer power by squaring; [n] may be negative.
  Dec powInt(int n) {
    if (n < 0) return one / powInt(-n);
    var result = one;
    var base = this;
    while (n > 0) {
      if (n.isOdd) result = result * base;
      n >>= 1;
      if (n > 0) base = base * base;
    }
    return result;
  }

  BigInt toBigInt() {
    final t = roundTo(0, Rounding.down);
    return t.unscaled * pow10(-t.scale);
  }

  int toInt() => toBigInt().toInt();

  /// For drawing only (charts, sliders). Never feed this back into a formula.
  double toDouble() => double.parse(toScientific());

  static Dec max(Dec a, Dec b) => a >= b ? a : b;
  static Dec min(Dec a, Dec b) => a <= b ? a : b;

  @override
  int compareTo(Dec o) {
    if (sign != o.sign) return sign.compareTo(o.sign);
    if (isZero) return 0;
    if (exponent != o.exponent) {
      return isNegative
          ? o.exponent.compareTo(exponent)
          : exponent.compareTo(o.exponent);
    }
    final s = scale > o.scale ? scale : o.scale;
    return (unscaled * pow10(s - scale)).compareTo(
      o.unscaled * pow10(s - o.scale),
    );
  }

  bool operator <(Dec o) => compareTo(o) < 0;
  bool operator <=(Dec o) => compareTo(o) <= 0;
  bool operator >(Dec o) => compareTo(o) > 0;
  bool operator >=(Dec o) => compareTo(o) >= 0;

  // Values are always normalised, so equal numbers have equal parts.
  @override
  bool operator ==(Object other) =>
      other is Dec && other.unscaled == unscaled && other.scale == scale;

  @override
  int get hashCode => Object.hash(unscaled, scale);

  /// Plain notation with exactly [places] decimals.
  String toFixed(int places) {
    final r = roundTo(places);
    final digits = (r.unscaled.abs() * pow10(places - r.scale))
        .toString()
        .padLeft(places + 1, '0');
    final sign = r.isNegative ? '-' : '';
    if (places == 0) return '$sign$digits';
    final cut = digits.length - places;
    return '$sign${digits.substring(0, cut)}.${digits.substring(cut)}';
  }

  String toScientific() {
    if (isZero) return '0';
    final d = unscaled.abs().toString();
    final mantissa = d.length == 1 ? d : '${d[0]}.${d.substring(1)}';
    return '${isNegative ? '-' : ''}$mantissa${exponent == 0 ? '' : 'e$exponent'}';
  }

  /// Plain notation, or scientific when it would exceed 60 characters.
  @override
  String toString() =>
      exponent.abs() > 45 ? toScientific() : toFixed(scale > 0 ? scale : 0);
}

extension DecInt on int {
  Dec get dec => Dec.fromInt(this);
}

extension DecString on String {
  Dec get dec => Dec.parse(this);
}
