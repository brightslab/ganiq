/// Expression parser for the standard and scientific keypad.
///
/// Input is tokenised and evaluated by a small recursive-descent parser. Only
/// the grammar below is reachable: there is no `eval` of any kind.
///
///   sum     := product (('+' | '-') product)*
///   product := unary (('×' | '÷' | mod | implicit) unary)*
///   unary   := ('+' | '-') unary | power
///   power   := postfix ('^' unary)?
///   postfix := primary ('!' | '%')*
library;

import 'dec.dart';
import 'dec_math.dart';

class ExpressionEvaluator {
  const ExpressionEvaluator({this.angleUnit = AngleUnit.degrees, this.answer});

  static const int maxLength = 500;
  static const int maxDepth = 60;

  final AngleUnit angleUnit;

  /// What `Ans` stands for; zero when absent.
  final Dec? answer;

  Dec evaluate(String source) {
    if (source.trim().isEmpty) {
      throw const CalcException('Enter a calculation');
    }
    if (source.length > maxLength) {
      throw const CalcException('Calculation is too long');
    }
    return _Parser(source, angleUnit, answer ?? Dec.zero).parse();
  }

  /// Evaluates an unfinished entry for the live preview by dropping trailing
  /// operators and closing open brackets. Returns null if it still is invalid.
  Dec? preview(String source) {
    var s = source.replaceFirst(RegExp(r'([+\-−×÷*/^(.]|\s|mod)+$'), '');
    if (s.isEmpty) return null;
    final open = '('.allMatches(s).length - ')'.allMatches(s).length;
    if (open > 0) s += ')' * open;
    try {
      return evaluate(s);
    } on CalcException {
      return null;
    }
  }
}

/// A parsed value; [percent] remembers a trailing `%` so `200 + 10%` can mean
/// "add ten percent of 200", as on a desk calculator.
class _Value {
  const _Value(this.value, {this.percent = false});
  final Dec value;
  final bool percent;
}

class _Parser {
  _Parser(String source, this.angle, this.answer)
    : s = source
          .replaceAll('−', '-')
          .replaceAll('×', '*')
          .replaceAll('÷', '/')
          .replaceAll('**', '^')
          .replaceAll(RegExp(r'[\s,]'), '');

  final String s;
  final AngleUnit angle;
  final Dec answer;
  int i = 0;
  int depth = 0;

  static final RegExp _number = RegExp(
    r'(?:\d+(?:\.\d*)?|\.\d+)(?:E[+-]?\d+)?',
  );
  static final RegExp _name = RegExp(
    r'(?:sin|cos|tan)h?|a(?:sin|cos|tan|bs)|ln|log|exp|sqrt|cbrt|pi|Ans|³√|[πe√]',
  );

  Dec parse() {
    final v = _sum();
    if (i < s.length) {
      throw CalcException(
        s[i] == ')' ? 'Unmatched closing bracket' : 'Unexpected "${s[i]}"',
      );
    }
    return v.value;
  }

  bool _eat(String t) {
    if (!s.startsWith(t, i)) return false;
    i += t.length;
    return true;
  }

  _Value _sum() {
    if (++depth > ExpressionEvaluator.maxDepth) {
      throw const CalcException('Too many nested brackets');
    }
    var left = _product();
    while (true) {
      final plus = _eat('+');
      if (!plus && !_eat('-')) break;
      final right = _product();
      final r = right.percent ? left.value * right.value : right.value;
      left = _Value(plus ? left.value + r : left.value - r);
    }
    depth--;
    return left;
  }

  bool get _startsPrimary =>
      i < s.length && RegExp(r'[\d.(πe√³A-Za-z]').hasMatch(s[i]);

  _Value _product() {
    var left = _unary();
    while (true) {
      if (_eat('*')) {
        left = _Value(left.value * _unary().value);
      } else if (_eat('/')) {
        left = _Value(left.value / _unary().value);
      } else if (_eat('mod')) {
        left = _Value(left.value.remainder(_unary().value));
      } else if (_startsPrimary) {
        left = _Value(left.value * _power().value); // 2π, 3(4+1)
      } else {
        return left;
      }
    }
  }

  _Value _unary() {
    if (++depth > ExpressionEvaluator.maxDepth) {
      throw const CalcException('Too many nested signs');
    }
    try {
      if (_eat('-')) {
        final v = _unary();
        return _Value(-v.value, percent: v.percent);
      }
      if (_eat('+')) return _unary();
      return _power();
    } finally {
      depth--;
    }
  }

  _Value _power() {
    final base = _postfix();
    if (_eat('^')) return _Value(DecMath.pow(base.value, _unary().value));
    return base;
  }

  _Value _postfix() {
    var v = _Value(_primary());
    while (true) {
      if (_eat('!')) {
        v = _Value(DecMath.factorial(v.value));
      } else if (_eat('%')) {
        v = _Value(v.value / Dec.hundred, percent: true);
      } else if (_eat('²')) {
        v = _Value(v.value * v.value);
      } else {
        return v;
      }
    }
  }

  Dec _bracketed() {
    final v = _sum().value;
    if (!_eat(')')) throw const CalcException('Missing closing bracket');
    return v;
  }

  Dec _primary() {
    if (i >= s.length) throw const CalcException('Calculation is incomplete');
    if (_eat('(')) return _bracketed();

    final n = _number.matchAsPrefix(s, i);
    if (n != null) {
      i = n.end;
      if (i < s.length && s[i] == '.') {
        throw const CalcException('Number has two decimal points');
      }
      return Dec.tryParse(n[0]!) ??
          (throw const CalcException('Number is too large'));
    }

    final m = _name.matchAsPrefix(s, i);
    if (m == null) throw CalcException('Unexpected "${s[i]}"');
    final name = m[0]!;
    i = m.end;
    switch (name) {
      case 'π' || 'pi':
        return DecMath.pi;
      case 'e':
        return DecMath.e;
      case 'Ans':
        return answer;
    }
    final Dec Function(Dec) f = switch (name) {
      'sin' => (x) => DecMath.sin(x, angle),
      'cos' => (x) => DecMath.cos(x, angle),
      'tan' => (x) => DecMath.tan(x, angle),
      'asin' => (x) => DecMath.asin(x, angle),
      'acos' => (x) => DecMath.acos(x, angle),
      'atan' => (x) => DecMath.atan(x, angle),
      'sinh' => DecMath.sinh,
      'cosh' => DecMath.cosh,
      'tanh' => DecMath.tanh,
      'ln' => DecMath.ln,
      'log' => DecMath.log10,
      'exp' => DecMath.exp,
      'abs' => (x) => x.abs(),
      '√' || 'sqrt' => DecMath.sqrt,
      '³√' || 'cbrt' => DecMath.cbrt,
      _ => throw CalcException('Unknown function "$name"'),
    };
    if (_eat('(')) return f(_bracketed());
    if (name == '√' || name == '³√') return f(_primary()); // √9
    throw CalcException('Add brackets after $name');
  }
}
