/// Turns [Dec] values into display text. Rounds for display only.
library;

import '../math_engine/dec.dart';

enum DigitGrouping { indian, international }

class NumberFormatter {
  const NumberFormatter({
    this.currencySymbol = '₹',
    this.grouping = DigitGrouping.indian,
  });

  final String currencySymbol;
  final DigitGrouping grouping;

  static const int _maxPlainExponent = 21;

  String _group(String digits) {
    if (digits.length <= 3) return digits;
    final tail = digits.substring(digits.length - 3);
    var head = digits.substring(0, digits.length - 3);
    final size = grouping == DigitGrouping.indian ? 2 : 3;
    final parts = <String>[];
    while (head.length > size) {
      parts.insert(0, head.substring(head.length - size));
      head = head.substring(0, head.length - size);
    }
    if (head.isNotEmpty) parts.insert(0, head);
    return '${parts.join(',')},$tail';
  }

  String _groupFixed(String fixed) {
    final negative = fixed.startsWith('-');
    final parts = (negative ? fixed.substring(1) : fixed).split('.');
    final body = _group(parts[0]) + (parts.length > 1 ? '.${parts[1]}' : '');
    return negative ? '−$body' : body;
  }

  String money(Dec v, {String? symbol, int places = 2}) {
    final s = symbol ?? currencySymbol;
    if (v.exponent > _maxPlainExponent) return '$s${scientific(v)}';
    final body = _groupFixed(v.toFixed(places));
    // "USD 5", but "$5".
    final gap = s.length > 1 && RegExp(r'[A-Za-z]$').hasMatch(s) ? ' ' : '';
    return body.startsWith('−') ? '−$s$gap${body.substring(1)}' : '$s$gap$body';
  }

  /// Up to [significant] digits, trailing zeros removed.
  String number(Dec v, {int significant = 12}) {
    final r = v.roundSignificant(significant);
    if (r.isZero) return '0';
    if (r.exponent > 14 || r.exponent < -7) {
      return scientific(r, significant: significant);
    }
    return _groupFixed(r.toFixed(r.scale > 0 ? r.scale : 0));
  }

  String scientific(Dec v, {int significant = 10}) {
    final r = v.roundSignificant(significant);
    return r.toScientific().replaceFirst('-', '−').replaceFirst('e-', 'e−');
  }

  String percent(Dec v, {int places = 2}) =>
      '${number(v.roundTo(places), significant: 30)}%';

  /// Short axis labels: 12.5 L, 1.2 Cr, 3.4M.
  String compact(Dec v, {bool withSymbol = false}) {
    final a = v.abs();
    final scales = grouping == DigitGrouping.indian
        ? const [(7, ' Cr'), (5, ' L'), (3, 'K')]
        : const [(12, 'T'), (9, 'B'), (6, 'M'), (3, 'K')];
    var body = number(a, significant: 3);
    for (final (power, suffix) in scales) {
      if (a >= Dec(BigInt.one, -power)) {
        final scaled = Dec(a.unscaled, a.scale + power);
        body =
            '${number(scaled, significant: scaled.exponent >= 3 ? scaled.exponent + 1 : 3)}$suffix';
        break;
      }
    }
    return '${v.isNegative ? '−' : ''}${withSymbol ? currencySymbol : ''}$body';
  }
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
  'Friday', 'Saturday', 'Sunday',
];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String weekdayName(DateTime d) => _weekdays[d.weekday - 1];

String formatDateTime(DateTime d) =>
    '${formatDate(d)}, ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// "20 years 3 months" from a month count.
String formatTenure(int months) {
  final y = months ~/ 12;
  final m = months % 12;
  return [
    if (y > 0) '$y year${y == 1 ? '' : 's'}',
    if (m > 0 || y == 0) '$m month${m == 1 ? '' : 's'}',
  ].join(' ');
}
