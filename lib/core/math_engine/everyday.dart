/// Pure everyday formulas: percentages, tax, tips, dates and BMI.
library;

import 'dec.dart';

Dec percentOf(Dec percent, Dec value) => value * percent / Dec.hundred;

Dec whatPercent(Dec part, Dec whole) {
  if (whole.isZero) throw const CalcException('The whole cannot be zero');
  return part / whole * Dec.hundred;
}

Dec percentChange(Dec from, Dec to) {
  if (from.isZero) {
    throw const CalcException('Change from zero has no percentage');
  }
  return (to - from) / from.abs() * Dec.hundred;
}

class TaxSplit {
  const TaxSplit(this.net, this.tax, this.gross);
  final Dec net;
  final Dec tax;
  final Dec gross;
}

/// GST/VAT. The three figures always add up exactly after rounding.
TaxSplit salesTax(Dec amount, Dec percent, {required bool inclusive}) {
  if (inclusive) {
    final net = (amount / (Dec.one + percent / Dec.hundred)).money;
    return TaxSplit(net, amount - net, amount);
  }
  final tax = percentOf(percent, amount).money;
  return TaxSplit(amount, tax, amount + tax);
}

class TipSplit {
  const TipSplit(this.tip, this.total, this.perPerson);
  final Dec tip;
  final Dec total;
  final Dec perPerson;
}

/// Shares round up to the cent (or whole unit) so the bill is always covered.
TipSplit splitBill(
  Dec bill,
  Dec tipPercent,
  int people, {
  bool roundUp = false,
}) {
  if (people < 1) throw const CalcException('At least one person must pay');
  final tip = percentOf(tipPercent, bill).money;
  final total = bill + tip;
  final share = (total / Dec.fromInt(people)).roundTo(
    roundUp ? 0 : 2,
    Rounding.up,
  );
  return TipSplit(tip, total, share);
}

class DiscountResult {
  const DiscountResult(this.finalPrice, this.saved, this.effectivePercent);
  final Dec finalPrice;
  final Dec saved;
  final Dec effectivePercent;
}

/// Discounts apply one after the other: 20% then 10% is 28%, not 30%.
DiscountResult discount(Dec price, Dec firstPercent, Dec secondPercent) {
  final after =
      (price *
              (Dec.one - firstPercent / Dec.hundred) *
              (Dec.one - secondPercent / Dec.hundred))
          .money;
  final saved = price - after;
  return DiscountResult(
    after,
    saved,
    price.isZero ? Dec.zero : saved / price * Dec.hundred,
  );
}

// ---------------------------------------------------------------------------
// Dates (UTC internally, so daylight saving never shifts a day)
// ---------------------------------------------------------------------------

DateTime dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

/// Adds calendar months, clamping to the month's end (31 Jan + 1 = 28/29 Feb).
DateTime addMonths(DateTime d, int months) {
  final index = d.year * 12 + d.month - 1 + months;
  final y = index ~/ 12;
  final m = index % 12 + 1;
  final last = daysInMonth(y, m);
  return DateTime.utc(y, m, d.day > last ? last : d.day);
}

class CalendarSpan {
  const CalendarSpan(this.years, this.months, this.days, this.totalDays);
  final int years;
  final int months;
  final int days;
  final int totalDays;
  int get totalMonths => years * 12 + months;
}

/// Whole years, months and days from [a] to [b]; the order does not matter.
/// Someone born on 29 February completes a year on 28 February in other years.
CalendarSpan calendarSpan(DateTime a, DateTime b) {
  var from = dateOnly(a);
  var to = dateOnly(b);
  if (to.isBefore(from)) (from, to) = (to, from);
  var months = (to.year - from.year) * 12 + to.month - from.month;
  if (addMonths(from, months).isAfter(to)) months--;
  final days = to.difference(addMonths(from, months)).inDays;
  return CalendarSpan(
    months ~/ 12,
    months % 12,
    days,
    to.difference(from).inDays,
  );
}

/// Monday–Friday count from [a] up to but excluding [b].
int weekdaysBetween(DateTime a, DateTime b) {
  var from = dateOnly(a);
  var to = dateOnly(b);
  if (to.isBefore(from)) (from, to) = (to, from);
  final total = to.difference(from).inDays;
  var count = total ~/ 7 * 5;
  for (var i = 0; i < total % 7; i++) {
    if ((from.weekday - 1 + i) % 7 < 5) count++;
  }
  return count;
}

// ---------------------------------------------------------------------------
// Health
// ---------------------------------------------------------------------------

Dec bmi(Dec kilograms, Dec metres) {
  if (!metres.isPositive) throw const CalcException('Enter a height');
  return kilograms / (metres * metres);
}

/// Adult BMI class. Asian-Pacific cut-offs are lower than the WHO ones.
String bmiClass(Dec value, {bool asian = false}) {
  final v = value.roundTo(1);
  bool under(String limit) => v < Dec.parse(limit);
  if (under('18.5')) return 'Underweight';
  if (under(asian ? '23' : '25')) return 'Healthy range';
  if (under(asian ? '25' : '30')) return 'Overweight';
  return 'Obese';
}
