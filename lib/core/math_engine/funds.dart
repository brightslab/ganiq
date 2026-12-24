/// What an investment in a real fund would be worth, from its past prices.
///
/// Prices are published to four decimals, so ordinary doubles are more than
/// exact enough here.
library;

import 'dart:math' as math;

class FundPrices {
  const FundPrices({
    required this.code,
    required this.name,
    required this.category,
    required this.monthEnds,
    required this.latest,
    required this.latestOn,
  });
  final int code;
  final String name;
  final String category;

  /// Last price of each month up to the month before [latestOn], oldest first.
  final List<double> monthEnds;
  final double latest;
  final DateTime latestOn;
}

class FundOutcome {
  const FundOutcome(this.fund, this.paid, this.value, this.yearlyPercent);
  final FundPrices fund;
  final double paid;
  final double value;

  /// Null for periods where a yearly figure cannot be worked out.
  final double? yearlyPercent;
}

/// [months] holds the month-end dates; every fund's list ends at the last one.
/// The period starts at the last month end that is at least [years] years
/// before the latest price. A SIP pays at each later month end.
/// Funds younger than the period are left out. Best result first.
List<FundOutcome> pastOutcomes(
  List<FundPrices> funds,
  List<DateTime> months, {
  required int years,
  required double amount,
  required bool monthly,
}) {
  final back = years * 12 + 1;
  final out = <FundOutcome>[];
  for (final f in funds) {
    final n = f.monthEnds.length;
    if (n < back || months.length < back) continue;
    final start = n - back;
    double age(int i) =>
        f.latestOn.difference(months[months.length - n + i]).inDays / 365;
    if (!monthly) {
      final growth = f.latest / f.monthEnds[start];
      out.add(
        FundOutcome(
          f,
          amount,
          amount * growth,
          (math.pow(growth, 1 / age(start)) - 1) * 100,
        ),
      );
      continue;
    }
    var units = 0.0;
    final ages = <double>[];
    for (var i = start + 1; i < n; i++) {
      units += amount / f.monthEnds[i];
      ages.add(age(i));
    }
    final value = units * f.latest;
    out.add(
      FundOutcome(
        f,
        amount * ages.length,
        value,
        _yearlyReturn(value / amount, ages),
      ),
    );
  }
  return out..sort((a, b) => b.value.compareTo(a.value));
}

/// The yearly rate at which equal payments made [ages] years ago grow to
/// [multiple] payments: the same definition as XIRR.
double? _yearlyReturn(double multiple, List<double> ages) {
  double grown(double r) =>
      ages.fold(0, (sum, t) => sum + math.pow(1 + r, t).toDouble());
  var lo = -0.99;
  var hi = 10.0;
  if (grown(lo) > multiple || grown(hi) < multiple) return null;
  for (var i = 0; i < 60; i++) {
    final mid = (lo + hi) / 2;
    grown(mid) < multiple ? lo = mid : hi = mid;
  }
  return lo * 100;
}

/// The value of the same investment as [pastOutcomes] at each month end of the
/// period and at the latest price, with what had been paid in by then.
({List<double> values, List<double> paid}) valueOverTime(
  FundPrices f, {
  required int years,
  required double amount,
  required bool monthly,
}) {
  final first = f.monthEnds.length - years * 12 - 1;
  final values = <double>[];
  final paid = <double>[];
  if (!monthly) {
    for (final price in [...f.monthEnds.skip(first), f.latest]) {
      values.add(amount * price / f.monthEnds[first]);
      paid.add(amount);
    }
    return (values: values, paid: paid);
  }
  var units = 0.0;
  for (final price in f.monthEnds.skip(first + 1)) {
    units += amount / price;
    values.add(units * price);
    paid.add(amount * (paid.length + 1));
  }
  values.add(units * f.latest);
  paid.add(paid.last);
  return (values: values, paid: paid);
}
