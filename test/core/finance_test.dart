// Expected values come from an independent 50-digit Python `decimal`
// implementation (tool/benchmarks.py) and, where noted, published examples.
import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/math_engine/dec.dart';
import 'package:omnicalc/core/math_engine/everyday.dart';
import 'package:omnicalc/core/math_engine/finance.dart';

Matcher calcError(String part) => throwsA(
  isA<CalcException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  group('EMI', () {
    test('benchmarks', () {
      final cases = [
        ('100000', '12', 12, '8884.88'),
        ('2500000', '8.5', 240, '21695.58'),
        ('5000000', '9', 360, '40231.13'),
        ('1000000', '10.5', 120, '13493.50'),
        ('200000', '6.5', 360, '1264.14'),
        ('500000', '0', 60, '8333.33'), // 0% interest
        ('100000', '12', 1, '101000'), // 1-month tenure
        ('1000000000000', '36', 360, '30000717349.41'), // extreme
      ];
      for (final (p, r, n, want) in cases) {
        expect(emi(p.dec, r.dec, n).money, want.dec, reason: '$p $r $n');
      }
      expect(() => emi(100.dec, 5.dec, 0), calcError('at least 1 month'));
    });

    test('schedule closes at exactly zero and adds up', () {
      for (final (p, r, n) in [
        ('2500000', '8.5', 240),
        ('100000', '12', 12),
        ('500000', '0', 60),
        ('99999.99', '13.37', 37),
        ('1000', '10', 1),
        ('1000000000000', '36', 360),
      ]) {
        final s = amortize(
          LoanPlan(principal: p.dec, annualPercent: r.dec, months: n),
        );
        expect(s.rows.last.balance, Dec.zero);
        expect(s.months, n, reason: '$p $r $n');
        final principal = s.rows.fold(Dec.zero, (Dec a, x) => a + x.principal);
        final paid = s.rows.fold(Dec.zero, (Dec a, x) => a + x.payment);
        expect(principal, p.dec);
        expect(paid, p.dec + s.totalInterest);
      }
    });

    test('schedule totals match the reference ledger', () {
      final s = amortize(
        LoanPlan(principal: 2500000.dec, annualPercent: '8.5'.dec, months: 240),
      );
      expect(s.totalInterest, '2706939.76'.dec);
      expect(s.rows.last.payment, '21696.14'.dec);
      final t = amortize(
        LoanPlan(principal: 100000.dec, annualPercent: 12.dec, months: 12),
      );
      expect(t.totalInterest, '6618.53'.dec);
      expect(t.rows.last.payment, '8884.85'.dec);
    });

    LoanResult run({
      String? lump,
      int at = 12,
      bool lowers = false,
      String? monthly,
      String? newRate,
      int rateAt = 13,
      bool keeps = false,
      String? fee,
    }) => amortize(
      LoanPlan(
        principal: 1000000.dec,
        annualPercent: 9.dec,
        months: 120,
        lumpSum: lump?.dec,
        lumpSumMonth: at,
        lumpSumLowersEmi: lowers,
        extraMonthly: monthly?.dec,
        newAnnualPercent: newRate?.dec,
        rateChangeMonth: rateAt,
        rateChangeKeepsEmi: keeps,
        prepaymentFeePercent: fee?.dec,
      ),
    );

    test('prepayment shortens the loan or lowers the EMI', () {
      final base = run();
      final shorter = run(lump: '200000');
      final lower = run(lump: '200000', lowers: true);
      expect(shorter.months, lessThan(base.months));
      expect(lower.months, base.months);
      expect(lower.lastRegularEmi < base.firstEmi, isTrue);
      expect(shorter.totalInterest < lower.totalInterest, isTrue);
      expect(lower.totalInterest < base.totalInterest, isTrue);
      expect(run(lump: '200000', fee: '2').fees, 4000.dec);
      expect(run(monthly: '2000').months, lessThan(120));
    });

    test('prepayment larger than the balance just closes the loan', () {
      final s = run(lump: '99999999', at: 6);
      expect(s.months, 6);
      expect(s.rows.last.balance, Dec.zero);
      expect(s.totalPrepaid < 1000000.dec, isTrue);
    });

    test('rate change alters EMI or tenure', () {
      final base = run();
      final dearer = run(newRate: '11');
      expect(dearer.months, 120);
      expect(dearer.lastRegularEmi > base.firstEmi, isTrue);
      expect(run(newRate: '11', keeps: true).months, greaterThan(120));
      expect(run(newRate: '7', keeps: true).months, lessThan(120));
      expect(run(newRate: '9', keeps: true).months, 120);
      expect(
        () => run(newRate: '40', keeps: true),
        calcError('no longer covers'),
      );
    });
  });

  group('Fixed deposit', () {
    FdResult fd(FdPayout p, {String t = '5', int m = 4, String r = '7'}) =>
        fixedDeposit(
          principal: 100000.dec,
          annualPercent: r.dec,
          years: t.dec,
          payout: p,
          compoundsPerYear: m,
        );

    test('benchmarks', () {
      expect(fd(FdPayout.maturity).maturity, '141477.82'.dec);
      expect(fd(FdPayout.maturity, m: 12).maturity, '141762.53'.dec);
      expect(fd(FdPayout.maturity, m: 1).maturity, '140255.17'.dec);
      expect(fd(FdPayout.maturity, m: 2, t: '1.5').maturity, '110871.79'.dec);
      expect(fd(FdPayout.simple).interest, 35000.dec);
      final monthly = fd(FdPayout.monthly);
      expect(monthly.payout, '579.96'.dec);
      expect(monthly.payoutCount, 60);
      expect(monthly.maturity, 100000.dec);
      expect(fd(FdPayout.quarterly).payout, 1750.dec);
      expect(fd(FdPayout.halfYearly).payout, '3530.63'.dec);
      expect(fd(FdPayout.halfYearly).payoutCount, 10);
    });

    test('edge cases', () {
      expect(fd(FdPayout.maturity, r: '0').interest, Dec.zero);
      expect(() => fd(FdPayout.maturity, t: '0'), calcError('tenure'));
      final sevenMonths = fixedDeposit(
        principal: 100000.dec,
        annualPercent: 7.dec,
        years: 7.dec / 12.dec,
        payout: FdPayout.monthly,
      );
      expect(sevenMonths.payoutCount, 7);
      expect(sevenMonths.maturity, 100000.dec);
    });
  });

  test('Recurring deposit benchmarks', () {
    Dec rd(int r, String i, int n, int m) => recurringDeposit(
      instalment: r.dec,
      annualPercent: i.dec,
      months: n,
      compoundsPerYear: m,
    ).last.value.money;
    expect(rd(5000, '7', 12, 4), '62310.66'.dec);
    expect(rd(5000, '7', 12, 12), '62324.38'.dec);
    expect(rd(5000, '7', 60, 4), '359663.95'.dec);
    expect(rd(1000, '6.5', 24, 4), '25685.06'.dec);
    expect(rd(5000, '7', 1, 12), '5029.17'.dec);
    expect(rd(5000, '0', 12, 4), 60000.dec);
  });

  group('Mutual funds', () {
    test('SIP and step-up', () {
      SavingsPoint s(int p, String r, int n, [String step = '0']) => sip(
        monthly: p.dec,
        annualPercent: r.dec,
        months: n,
        stepUpPercent: step.dec,
      ).last;
      expect(s(1000, '12', 120).value.money, '232339.08'.dec);
      expect(s(25000, '12', 240).value.money, '24978697.98'.dec);
      expect(s(10000, '12', 120, '10').value.money, '3374326.26'.dec);
      expect(s(10000, '12', 120, '10').invested.money, '1912490.95'.dec);
      expect(s(1000, '0', 12).value, 12000.dec);
    });

    test('SWP, including running out', () {
      final a = swp(
        corpus: 1000000.dec,
        withdrawal: 8000.dec,
        annualPercent: 8.dec,
        months: 120,
      );
      expect(a.last.balance.money, '756071.95'.dec);
      final b = swp(
        corpus: 100000.dec,
        withdrawal: 10000.dec,
        annualPercent: 8.dec,
        months: 120,
      );
      expect(b.last.month, 11);
      expect(b.last.balance, Dec.zero);
      expect(b.last.totalWithdrawn.money, '103841.75'.dec);
    });

    test('lumpsum, inflation and CAGR', () {
      final fv = compoundAmount(100000.dec, 12.dec, 1, 10.dec);
      expect(fv.money, '310584.82'.dec);
      expect(realValue(fv, 6.dec, 10.dec).money, '173428.94'.dec);
      expect(cagr(100000.dec, 200000.dec, 5.dec).roundTo(6), '14.869835'.dec);
      expect(cagr(100.dec, 0.dec, 5.dec), (-100).dec);
      expect(() => cagr(0.dec, 5.dec, 5.dec), calcError('above zero'));
    });

    test('XIRR matches the spreadsheet documentation example', () {
      final r = xirr([
        CashFlow(DateTime.utc(2008, 1, 1), (-10000).dec),
        CashFlow(DateTime.utc(2008, 3, 1), 2750.dec),
        CashFlow(DateTime.utc(2008, 10, 30), 4250.dec),
        CashFlow(DateTime.utc(2009, 2, 15), 3250.dec),
        CashFlow(DateTime.utc(2009, 4, 1), 2750.dec),
      ]);
      expect(r.roundTo(10), '37.3362533519'.dec); // published: 37.3362535%
    });

    test('XIRR edge cases', () {
      final d = DateTime.utc(2024);
      final y = DateTime.utc(2024, 12, 31); // 365 days, leap year
      expect(
        xirr([CashFlow(d, (-100).dec), CashFlow(y, 110.dec)]).roundTo(9),
        10.dec,
      );
      expect(
        xirr([CashFlow(d, (-100).dec), CashFlow(y, 50.dec)]).roundTo(9),
        (-50).dec,
      );
      expect(xirr([CashFlow(d, (-100).dec), CashFlow(y, 100.dec)]), Dec.zero);
      expect(
        () => xirr([CashFlow(d, 5.dec), CashFlow(y, 5.dec)]),
        calcError('at least one'),
      );
      expect(
        () => xirr([CashFlow(d, (-5).dec), CashFlow(d, 5.dec)]),
        calcError('different dates'),
      );
    });
  });

  group('Everyday', () {
    test('tax splits always add up', () {
      final ex = salesTax(1000.dec, 18.dec, inclusive: false);
      expect((ex.tax, ex.gross), (180.dec, 1180.dec));
      final inc = salesTax(1180.dec, 18.dec, inclusive: true);
      expect((inc.net, inc.tax), (1000.dec, 180.dec));
      final odd = salesTax('99.99'.dec, 18.dec, inclusive: true);
      expect(odd.net + odd.tax, '99.99'.dec);
    });

    test('tip shares cover the bill', () {
      final s = splitBill(100.dec, 0.dec, 3);
      expect(s.perPerson, '33.34'.dec);
      expect(splitBill(100.dec, 0.dec, 3, roundUp: true).perPerson, 34.dec);
    });

    test('percent and discount', () {
      expect(discount(1000.dec, 20.dec, 10.dec).finalPrice, 720.dec);
      expect(discount(1000.dec, 20.dec, 10.dec).effectivePercent, 28.dec);
      expect(percentChange(80.dec, 100.dec), 25.dec);
      expect(percentChange((-50).dec, 50.dec), 200.dec);
      expect(whatPercent(30.dec, 120.dec), 25.dec);
      expect(() => percentChange(0.dec, 1.dec), calcError('zero'));
    });

    test('dates and leap years', () {
      DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);
      (int, int, int, int) span(DateTime a, DateTime b) {
        final s = calendarSpan(a, b);
        return (s.years, s.months, s.days, s.totalDays);
      }

      expect(span(d(2000, 2, 29), d(2024, 2, 29)), (24, 0, 0, 8766));
      expect(span(d(2000, 2, 29), d(2023, 2, 28)).$1, 23);
      expect(span(d(2024, 1, 31), d(2024, 3, 1)), (0, 1, 1, 30));
      expect(span(d(2023, 12, 31), d(2024, 1, 1)), (0, 0, 1, 1));
      expect(span(d(2024, 5, 5), d(2024, 5, 5)), (0, 0, 0, 0));
      expect(span(d(2024, 1, 1), d(2023, 1, 1)).$1, 1);
      expect(addMonths(d(2024, 1, 31), 1), d(2024, 2, 29));
      expect(addMonths(d(2024, 1, 31), -11), d(2023, 2, 28));
      // 24 Dec 2026 is a Thursday.
      expect(weekdaysBetween(d(2026, 12, 24), d(2026, 12, 31)), 5);
      expect(weekdaysBetween(d(2026, 12, 25), d(2026, 12, 28)), 1);
    });

    test('BMI', () {
      expect(bmi(70.dec, '1.75'.dec).roundTo(2), '22.86'.dec);
      expect(bmiClass('18.4'.dec), 'Underweight');
      expect(bmiClass('24.94'.dec), 'Healthy range');
      expect(bmiClass('24.95'.dec), 'Overweight');
      expect(bmiClass(24.dec, asian: true), 'Overweight');
      expect(bmiClass(30.dec), 'Obese');
      expect(() => bmi(70.dec, 0.dec), calcError('height'));
    });
  });
}
