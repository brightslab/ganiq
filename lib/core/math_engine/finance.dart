/// Pure financial formulas. No Flutter imports, no `double`, no clock access.
///
/// Rates are annual percentages (8.5 means 8.5% p.a.).
library;

import 'dec.dart';
import 'dec_math.dart';

final Dec _twelve = Dec.fromInt(12);
final Dec _hundred = Dec.hundred;

/// Annual percent → rate per month, using the nominal r/12 convention.
Dec monthlyRate(Dec annualPercent) => annualPercent / Dec.fromInt(1200);

// ---------------------------------------------------------------------------
// Loans
// ---------------------------------------------------------------------------

/// Equated monthly instalment, unrounded.
/// EMI = P·i·(1+i)^n / ((1+i)^n − 1), or P/n when the rate is zero.
Dec emi(Dec principal, Dec annualPercent, int months) {
  if (months < 1) throw const CalcException('Tenure must be at least 1 month');
  final i = monthlyRate(annualPercent);
  if (i.isZero) return principal / Dec.fromInt(months);
  final g = (Dec.one + i).powInt(months);
  return principal * i * g / (g - Dec.one);
}

class LoanPlan {
  const LoanPlan({
    required this.principal,
    required this.annualPercent,
    required this.months,
    this.extraMonthly,
    this.extraYearly,
    this.lumpSum,
    this.lumpSumMonth = 0,
    this.lumpSumLowersEmi = false,
    this.prepaymentFeePercent,
    this.newAnnualPercent,
    this.rateChangeMonth = 0,
    this.rateChangeKeepsEmi = false,
  });

  final Dec principal;
  final Dec annualPercent;
  final int months;

  /// Paid on top of the EMI every month / every 12th month.
  final Dec? extraMonthly;
  final Dec? extraYearly;

  /// One-time part-payment made together with instalment [lumpSumMonth].
  final Dec? lumpSum;
  final int lumpSumMonth;

  /// true: recompute a smaller EMI; false: keep the EMI and finish sooner.
  final bool lumpSumLowersEmi;
  final Dec? prepaymentFeePercent;

  /// The new rate applies from instalment [rateChangeMonth] onwards.
  final Dec? newAnnualPercent;
  final int rateChangeMonth;

  /// true: keep the EMI and change the tenure; false: the reverse.
  final bool rateChangeKeepsEmi;
}

class LoanRow {
  const LoanRow({
    required this.month,
    required this.payment,
    required this.interest,
    required this.principal,
    required this.prepayment,
    required this.balance,
  });
  final int month;

  /// The instalment, excluding [prepayment].
  final Dec payment;
  final Dec interest;
  final Dec principal;
  final Dec prepayment;
  final Dec balance;
}

class LoanResult {
  const LoanResult({
    required this.firstEmi,
    required this.lastRegularEmi,
    required this.rows,
    required this.totalInterest,
    required this.totalPrepaid,
    required this.fees,
  });
  final Dec firstEmi;
  final Dec lastRegularEmi;
  final List<LoanRow> rows;
  final Dec totalInterest;
  final Dec totalPrepaid;
  final Dec fees;
  int get months => rows.length;
}

/// Month-by-month schedule with every posting rounded to two places, as a
/// lender's ledger does. The final instalment absorbs the rounding residue so
/// the closing balance is exactly zero.
LoanResult amortize(LoanPlan p) {
  const maxMonths = 1200;
  var rate = monthlyRate(p.annualPercent);
  var instalment = emi(p.principal, p.annualPercent, p.months).money;
  if (instalment.isZero) throw const CalcException('Loan amount is too small');
  final first = instalment;
  var balance = p.principal;
  var interestSum = Dec.zero;
  var prepaidSum = Dec.zero;
  var fees = Dec.zero;
  int? lastMonth = p.months;
  final rows = <LoanRow>[];

  for (var m = 1; balance.isPositive; m++) {
    if (m > maxMonths) {
      throw const CalcException(
        'At this EMI the loan would take over 100 years to repay',
      );
    }
    final changed = p.newAnnualPercent;
    if (changed != null &&
        m == p.rateChangeMonth &&
        changed != p.annualPercent) {
      rate = monthlyRate(changed);
      if (p.rateChangeKeepsEmi) {
        lastMonth = null; // the tenure now floats
      } else {
        instalment = emi(balance, changed, p.months - m + 1).money;
      }
    }

    final interest = (balance * rate).money;
    final due = balance + interest;
    final Dec payment;
    if (due <= instalment || m == lastMonth) {
      payment = due;
    } else {
      payment = instalment;
      if (payment <= interest) {
        throw const CalcException(
          'The EMI no longer covers the interest, so the loan would never '
          'be repaid. Choose "Change EMI" or a lower rate.',
        );
      }
    }
    final toPrincipal = payment - interest;
    balance = balance - toPrincipal;

    var extra = p.extraMonthly ?? Dec.zero;
    if (m % 12 == 0) extra = extra + (p.extraYearly ?? Dec.zero);
    final lumpNow = p.lumpSum != null && m == p.lumpSumMonth;
    if (lumpNow) extra = extra + p.lumpSum!;
    extra = Dec.min(extra.money, balance);
    if (extra.isPositive) {
      balance = balance - extra;
      prepaidSum = prepaidSum + extra;
      fees =
          fees +
          (extra * (p.prepaymentFeePercent ?? Dec.zero) / _hundred).money;
      if (lumpNow && p.lumpSumLowersEmi && balance.isPositive && m < p.months) {
        instalment = emi(balance, rate * Dec.fromInt(1200), p.months - m).money;
      }
    }

    interestSum = interestSum + interest;
    rows.add(
      LoanRow(
        month: m,
        payment: payment,
        interest: interest,
        principal: toPrincipal,
        prepayment: extra,
        balance: balance,
      ),
    );
  }

  return LoanResult(
    firstEmi: Dec.min(first, rows.first.payment),
    lastRegularEmi: instalment,
    rows: rows,
    totalInterest: interestSum,
    totalPrepaid: prepaidSum,
    fees: fees,
  );
}

// ---------------------------------------------------------------------------
// Deposits
// ---------------------------------------------------------------------------

/// P·(1 + r/m)^(m·t); [years] may be fractional.
Dec compoundAmount(Dec principal, Dec annualPercent, int perYear, Dec years) {
  final base = Dec.one + annualPercent / Dec.fromInt(100 * perYear);
  return principal * DecMath.pow(base, Dec.fromInt(perYear) * years);
}

enum FdPayout { maturity, simple, monthly, quarterly, halfYearly, yearly }

class FdResult {
  const FdResult({
    required this.maturity,
    required this.interest,
    this.payout,
    this.payoutCount = 0,
  });

  /// Amount received on the maturity date.
  final Dec maturity;

  /// Interest over the whole term, including interest already paid out.
  final Dec interest;
  final Dec? payout;
  final int payoutCount;
}

/// Fixed deposit.
///
/// Periodic payouts use the discounted equivalent of the compounding rate:
/// payout = P·((1 + r/m)^(m/k) − 1). With quarterly compounding this gives
/// P·r/4 per quarter and the slightly lower monthly figure banks quote.
FdResult fixedDeposit({
  required Dec principal,
  required Dec annualPercent,
  required Dec years,
  required FdPayout payout,
  int compoundsPerYear = 4,
}) {
  if (!years.isPositive) {
    throw const CalcException('Enter a tenure longer than zero');
  }
  switch (payout) {
    case FdPayout.maturity:
      final a = compoundAmount(
        principal,
        annualPercent,
        compoundsPerYear,
        years,
      ).money;
      return FdResult(maturity: a, interest: a - principal);
    case FdPayout.simple:
      final i = (principal * annualPercent * years / _hundred).money;
      return FdResult(maturity: principal + i, interest: i);
    case FdPayout.monthly ||
        FdPayout.quarterly ||
        FdPayout.halfYearly ||
        FdPayout.yearly:
      final k = switch (payout) {
        FdPayout.monthly => 12,
        FdPayout.quarterly => 4,
        FdPayout.halfYearly => 2,
        _ => 1,
      };
      final each =
          (compoundAmount(
                    principal,
                    annualPercent,
                    compoundsPerYear,
                    Dec.one / Dec.fromInt(k),
                  ) -
                  principal)
              .money;
      // Thirds and twelfths are not exact decimals: round before flooring.
      final periods = (years * Dec.fromInt(k)).roundTo(20);
      final count = periods.floor().toInt();
      final rest = (periods - Dec.fromInt(count)) / Dec.fromInt(k);
      final broken = (principal * annualPercent * rest / _hundred).money;
      return FdResult(
        maturity: principal + broken,
        interest: each * Dec.fromInt(count) + broken,
        payout: each,
        payoutCount: count,
      );
  }
}

class SavingsPoint {
  const SavingsPoint(this.month, this.contribution, this.invested, this.value);
  final int month;
  final Dec contribution;
  final Dec invested;
  final Dec value;
  Dec get gain => value - invested;
}

/// Recurring deposit: each instalment is paid at the start of its month and
/// earns (1 + r/m)^(m/12) per month until maturity.
List<SavingsPoint> recurringDeposit({
  required Dec instalment,
  required Dec annualPercent,
  required int months,
  int compoundsPerYear = 4,
}) {
  final growth = DecMath.pow(
    Dec.one + annualPercent / Dec.fromInt(100 * compoundsPerYear),
    Dec.fromInt(compoundsPerYear) / _twelve,
  );
  return _accumulate(instalment, growth, months, Dec.zero);
}

// ---------------------------------------------------------------------------
// Mutual funds
// ---------------------------------------------------------------------------

/// SIP with contributions at the start of each month and i = r/12, the
/// convention used by fund-house calculators. [stepUpPercent] raises the
/// contribution every 12 months.
List<SavingsPoint> sip({
  required Dec monthly,
  required Dec annualPercent,
  required int months,
  Dec? stepUpPercent,
}) => _accumulate(
  monthly,
  Dec.one + monthlyRate(annualPercent),
  months,
  stepUpPercent ?? Dec.zero,
);

List<SavingsPoint> _accumulate(
  Dec instalment,
  Dec growth,
  int months,
  Dec stepUpPercent,
) {
  if (months < 1) throw const CalcException('Tenure must be at least 1 month');
  final step = Dec.one + stepUpPercent / _hundred;
  var each = instalment;
  var invested = Dec.zero;
  var value = Dec.zero;
  final out = <SavingsPoint>[];
  for (var m = 1; m <= months; m++) {
    if (m > 1 && m % 12 == 1) each = each * step;
    invested = invested + each;
    value = (value + each) * growth;
    out.add(SavingsPoint(m, each, invested, value));
  }
  return out;
}

class SwpPoint {
  const SwpPoint(this.month, this.withdrawn, this.totalWithdrawn, this.balance);
  final int month;
  final Dec withdrawn;
  final Dec totalWithdrawn;
  final Dec balance;
}

/// Systematic withdrawal at the end of each month. Stops when the money runs
/// out, so `last.month < months` means the corpus was depleted early.
List<SwpPoint> swp({
  required Dec corpus,
  required Dec withdrawal,
  required Dec annualPercent,
  required int months,
  Dec? yearlyIncreasePercent,
}) {
  final growth = Dec.one + monthlyRate(annualPercent);
  final step = Dec.one + (yearlyIncreasePercent ?? Dec.zero) / _hundred;
  var balance = corpus;
  var each = withdrawal;
  var total = Dec.zero;
  final out = <SwpPoint>[];
  for (var m = 1; m <= months && balance.isPositive; m++) {
    if (m > 1 && m % 12 == 1) each = each * step;
    balance = balance * growth;
    final take = Dec.min(each, balance);
    balance = balance - take;
    total = total + take;
    out.add(SwpPoint(m, take, total, balance));
  }
  return out;
}

/// Today's purchasing power of [amount] received after [years].
Dec realValue(Dec amount, Dec inflationPercent, Dec years) =>
    amount / DecMath.pow(Dec.one + inflationPercent / _hundred, years);

/// Compound annual growth rate, in percent.
Dec cagr(Dec begin, Dec end, Dec years) {
  if (!begin.isPositive) {
    throw const CalcException('Starting value must be above zero');
  }
  if (!years.isPositive) {
    throw const CalcException('Period must be longer than zero');
  }
  if (end.isNegative) {
    throw const CalcException('Final value cannot be negative');
  }
  if (end.isZero) return -_hundred;
  return (DecMath.pow(end / begin, Dec.one / years) - Dec.one) * _hundred;
}

class CashFlow {
  const CashFlow(this.date, this.amount);
  final DateTime date;

  /// Negative for money invested, positive for money received.
  final Dec amount;
}

/// Annualised internal rate of return for dated cash flows, in percent.
/// Same definition as the spreadsheet XIRR: Σ cᵢ·(1+r)^(−dᵢ/365) = 0.
Dec xirr(List<CashFlow> flows) {
  if (!flows.any((f) => f.amount.isPositive) ||
      !flows.any((f) => f.amount.isNegative)) {
    throw const CalcException(
      'Add at least one investment and one amount received',
    );
  }
  final sorted = [...flows]..sort((a, b) => a.date.compareTo(b.date));
  final start = sorted.first.date;
  final terms = [
    for (final f in sorted)
      (
        f.amount,
        Dec.fromInt(f.date.difference(start).inDays) / Dec.fromInt(365),
      ),
  ];
  if (terms.last.$2.isZero) {
    throw const CalcException('Cash flows need at least two different dates');
  }

  // Solve in x = ln(1+r): every x is a valid rate above −100%.
  Dec npv(Dec x) =>
      terms.fold(Dec.zero, (sum, t) => sum + t.$1 * DecMath.exp(-(x * t.$2)));
  Dec slope(Dec x) => terms.fold(
    Dec.zero,
    (sum, t) => sum - t.$1 * t.$2 * DecMath.exp(-(x * t.$2)),
  );

  // Walk outwards from 0% so the root nearest zero is chosen if several exist.
  const steps = ['0.1', '0.3', '0.7', '1.5', '3', '6', '12', '25', '60'];
  (Dec, Dec)? bracket;
  final f0 = npv(Dec.zero);
  if (f0.isZero) return Dec.zero;
  var up = (Dec.zero, f0);
  var down = (Dec.zero, f0);
  for (final s in steps) {
    final u = Dec.parse(s);
    final fu = npv(u);
    if (fu.sign != up.$2.sign) {
      bracket = (up.$1, u);
      break;
    }
    up = (u, fu);
    final fd = npv(-u);
    if (fd.sign != down.$2.sign) {
      bracket = (-u, down.$1);
      break;
    }
    down = (-u, fd);
  }
  if (bracket == null) {
    throw const CalcException('No rate of return fits these cash flows');
  }
  var (lo, hi) = bracket;

  // Newton steps, falling back to bisection whenever one leaves the bracket.
  final tolerance = Dec(BigInt.one, 18);
  final loSign = npv(lo).sign;
  if (loSign == 0) return (DecMath.exp(lo) - Dec.one) * _hundred;
  var x = (lo + hi) / Dec.two;
  for (var i = 0; i < 100; i++) {
    final f = npv(x);
    if (f.isZero) break;
    if (f.sign == loSign) {
      lo = x;
    } else {
      hi = x;
    }
    final d = slope(x);
    var next = d.isZero ? (lo + hi) / Dec.two : x - f / d;
    if (next <= lo || next >= hi) next = (lo + hi) / Dec.two;
    final done = (next - x).abs() < tolerance;
    x = next;
    if (done) break;
  }
  return (DecMath.exp(x) - Dec.one) * _hundred;
}
