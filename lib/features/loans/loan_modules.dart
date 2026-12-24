/// EMI calculators. Every preset is the same schema and formula with
/// different starting values, so a new loan type is one `_loan(...)` call.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/format/number_formatter.dart';
import '../../core/math_engine/dec.dart';
import '../../core/math_engine/finance.dart';
import '../../core/registry/calc_result.dart';
import '../../core/registry/calculator_module.dart';
import '../../core/registry/input_spec.dart';

const _disclaimer =
    'Estimate only. Lenders may round the EMI, count days differently, and add '
    'processing fees, insurance, taxes or foreclosure charges. Check the '
    "lender's own schedule before you decide.";

final List<CalculatorModule> loanModules = [
  _loan(
    id: 'home_loan',
    title: 'Home Loan EMI',
    icon: Icons.home_rounded,
    amount: '5000000',
    maxAmount: '50000000',
    step: '100000',
    rate: '8.5',
    years: '20',
    maxYears: '30',
    keywords: ['house', 'mortgage', 'property', 'flat'],
  ),
  _loan(
    id: 'car_loan',
    title: 'Car Loan EMI',
    icon: Icons.directions_car_rounded,
    amount: '800000',
    maxAmount: '5000000',
    step: '10000',
    rate: '9.25',
    years: '5',
    maxYears: '8',
    keywords: ['auto', 'vehicle', 'bike'],
  ),
  _loan(
    id: 'personal_loan',
    title: 'Personal Loan EMI',
    icon: Icons.account_balance_wallet_rounded,
    amount: '300000',
    maxAmount: '4000000',
    step: '10000',
    rate: '13',
    years: '3',
    maxYears: '7',
    keywords: ['consumer', 'credit'],
  ),
  _loan(
    id: 'education_loan',
    title: 'Education Loan EMI',
    icon: Icons.school_rounded,
    amount: '1500000',
    maxAmount: '10000000',
    step: '50000',
    rate: '10.5',
    years: '10',
    maxYears: '15',
    study: true,
    keywords: ['student', 'college', 'moratorium'],
  ),
];

CalculatorModule _loan({
  required String id,
  required String title,
  required IconData icon,
  required String amount,
  required String maxAmount,
  required String step,
  required String rate,
  required String years,
  required String maxYears,
  required List<String> keywords,
  bool study = false,
}) {
  bool prepay(InputValues v) => v.flag('prepay');
  bool change(InputValues v) => v.flag('change');
  return CalculatorModule(
    id: id,
    title: title,
    subtitle: study
        ? 'EMI after your course, with study-period interest'
        : 'EMI, schedule, part-payments and rate changes',
    category: CalcCategory.loans,
    icon: icon,
    keywords: ['emi', 'loan', 'amortization', 'prepayment', ...keywords],
    disclaimer: _disclaimer,
    inputs: [
      NumberInput(
        id: 'amount',
        label: 'Loan amount',
        initial: amount,
        kind: NumberKind.money,
        min: '100',
        sliderMin: step,
        sliderMax: maxAmount,
        sliderStep: step,
      ),
      NumberInput(
        id: 'rate',
        label: 'Interest rate per year',
        initial: rate,
        kind: NumberKind.percent,
        max: '60',
        sliderMin: '0',
        sliderMax: '24',
        sliderStep: '0.05',
      ),
      NumberInput(
        id: 'years',
        label: 'Tenure in years',
        initial: years,
        kind: NumberKind.whole,
        max: '50',
        sliderMin: '0',
        sliderMax: maxYears,
        suffix: 'years',
      ),
      const NumberInput(
        id: 'months',
        label: 'Extra months',
        initial: '0',
        kind: NumberKind.whole,
        max: '11',
        suffix: 'months',
        optional: true,
      ),
      if (study) ...[
        const NumberInput(
          id: 'study',
          label: 'Study and grace period before EMIs start',
          initial: '30',
          kind: NumberKind.whole,
          max: '120',
          sliderMin: '0',
          sliderMax: '72',
          suffix: 'months',
        ),
        const ToggleInput(
          id: 'pay_study_interest',
          label: 'Pay the interest while studying',
          help: 'Otherwise simple interest is added to the loan.',
        ),
      ],
      const ToggleInput(id: 'prepay', label: 'Add part-payments'),
      NumberInput(
        id: 'lump',
        label: 'One-time part-payment',
        initial: '0',
        kind: NumberKind.money,
        optional: true,
        sliderMin: '0',
        sliderMax: maxAmount,
        sliderStep: step,
        visibleWhen: prepay,
      ),
      NumberInput(
        id: 'lump_month',
        label: 'Paid with EMI number',
        initial: '12',
        kind: NumberKind.whole,
        min: '1',
        max: '1200',
        visibleWhen: prepay,
      ),
      ChoiceInput(
        id: 'lump_effect',
        label: 'After the one-time payment',
        options: const {'tenure': 'Finish sooner', 'emi': 'Lower the EMI'},
        visibleWhen: prepay,
      ),
      NumberInput(
        id: 'extra_monthly',
        label: 'Extra every month',
        initial: '0',
        kind: NumberKind.money,
        optional: true,
        visibleWhen: prepay,
      ),
      NumberInput(
        id: 'extra_yearly',
        label: 'Extra every year',
        initial: '0',
        kind: NumberKind.money,
        optional: true,
        visibleWhen: prepay,
      ),
      NumberInput(
        id: 'fee',
        label: 'Part-payment charge',
        initial: '0',
        kind: NumberKind.percent,
        max: '20',
        optional: true,
        visibleWhen: prepay,
      ),
      const ToggleInput(id: 'change', label: 'Simulate a rate change'),
      NumberInput(
        id: 'new_rate',
        label: 'New interest rate',
        initial: '${rate.dec + Dec.one}',
        kind: NumberKind.percent,
        max: '60',
        sliderMin: '0',
        sliderMax: '24',
        sliderStep: '0.05',
        visibleWhen: change,
      ),
      NumberInput(
        id: 'change_month',
        label: 'Starts from EMI number',
        initial: '13',
        kind: NumberKind.whole,
        min: '1',
        max: '1200',
        visibleWhen: change,
      ),
      ChoiceInput(
        id: 'change_effect',
        label: 'When the rate changes',
        options: const {'tenure': 'Change tenure', 'emi': 'Change EMI'},
        visibleWhen: change,
      ),
    ],
    compute: (v) => computeLoan(v, study: study),
  );
}

CalcResult computeLoan(InputValues v, {bool study = false}) {
  final months = v.whole('years') * 12 + v.whole('months');
  if (months < 1) throw const CalcException('Enter a tenure above zero');
  final borrowed = v.dec('amount').money;
  final rate = v.dec('rate');

  var principal = borrowed;
  var studyInterest = Dec.zero;
  var studyPaid = false;
  if (study) {
    studyInterest = (borrowed * monthlyRate(rate) * v.whole('study').dec).money;
    studyPaid = v.flag('pay_study_interest');
    if (!studyPaid) principal = principal + studyInterest;
  }

  final prepay = v.flag('prepay');
  final change = v.flag('change');
  final base = amortize(
    LoanPlan(principal: principal, annualPercent: rate, months: months),
  );

  LoanResult plan = base;
  if (prepay || change) {
    final changeMonth = change ? v.whole('change_month') : 0;
    final lumpMonth = prepay ? v.whole('lump_month') : 0;
    if (change && changeMonth > months) {
      throw CalcException(
        'The rate change must start by EMI $months, the last one',
      );
    }
    if (prepay && v.dec('lump').isPositive && lumpMonth > months) {
      throw CalcException(
        'The part-payment must be made by EMI $months, the last one',
      );
    }
    plan = amortize(
      LoanPlan(
        principal: principal,
        annualPercent: rate,
        months: months,
        lumpSum: prepay ? v.dec('lump') : null,
        lumpSumMonth: lumpMonth,
        lumpSumLowersEmi: v.choice('lump_effect') == 'emi',
        extraMonthly: prepay ? v.dec('extra_monthly') : null,
        extraYearly: prepay ? v.dec('extra_yearly') : null,
        prepaymentFeePercent: prepay ? v.dec('fee') : null,
        newAnnualPercent: change ? v.dec('new_rate') : null,
        rateChangeMonth: changeMonth,
        rateChangeKeepsEmi: v.choice('change_effect') == 'tenure',
      ),
    );
  }

  final interest = plan.totalInterest + studyInterest;
  final saved = base.totalInterest - plan.totalInterest - plan.fees;
  final sooner = base.months - plan.months;
  final emiChanged =
      plan.lastRegularEmi != plan.firstEmi &&
      (prepay || change) &&
      plan.months > 1;

  return CalcResult(
    label: 'Monthly EMI',
    headline: ResultValue.money(plan.firstEmi),
    caption: emiChanged
        ? 'Changes later; see the monthly schedule'
        : 'for ${formatTenure(plan.months)}',
    rows: [
      if (study && !studyPaid && studyInterest.isPositive)
        ResultRow('Loan when EMIs start', ResultValue.money(principal)),
      if (studyInterest.isPositive)
        ResultRow('Study-period interest', ResultValue.money(studyInterest)),
      if (emiChanged)
        ResultRow(
          'EMI after the change',
          ResultValue.money(plan.lastRegularEmi),
          emphasis: true,
        ),
      ResultRow('Total interest', ResultValue.money(interest)),
      if (plan.fees.isPositive)
        ResultRow('Part-payment charges', ResultValue.money(plan.fees)),
      ResultRow(
        'Total you pay',
        ResultValue.money(borrowed + interest + plan.fees),
      ),
      ResultRow('Paid off in', ResultValue.text(formatTenure(plan.months))),
      if (prepay || change) ...[
        ResultRow(
          saved.isNegative ? 'Total extra cost' : 'Total saved',
          ResultValue.money(saved.abs()),
          emphasis: true,
        ),
        if (sooner != 0)
          ResultRow(
            sooner > 0 ? 'Finishes sooner by' : 'Finishes later by',
            ResultValue.text(formatTenure(sooner.abs())),
            emphasis: true,
          ),
      ],
    ],
    blocks: [
      ShareBlock('Where your money goes', [
        ChartSlice('Principal', borrowed),
        ChartSlice('Interest', interest),
        if (plan.fees.isPositive) ChartSlice('Charges', plan.fees),
      ]),
      _yearlyColumns(plan),
      _schedule(plan),
    ],
    notes: [
      if (prepay || change)
        'Savings compare this plan with the same loan without part-payments or '
            'a rate change, after charges.',
    ],
  );
}

class _Year {
  Dec interest = Dec.zero, principal = Dec.zero, balance = Dec.zero;
}

List<_Year> _byYear(LoanResult r) {
  final out = <_Year>[];
  for (final x in r.rows) {
    if ((x.month - 1) % 12 == 0) out.add(_Year());
    out.last
      ..interest = out.last.interest + x.interest
      ..principal = out.last.principal + x.principal + x.prepayment
      ..balance = x.balance;
  }
  return out;
}

ColumnsBlock _yearlyColumns(LoanResult r) => ColumnsBlock(
  'Paid each year',
  series: const ['Principal', 'Interest'],
  points: [
    for (final (i, y) in _byYear(r).indexed)
      ColumnPoint('Yr ${i + 1}', [y.principal, y.interest]),
  ],
);

TableBlock _schedule(LoanResult r) {
  final extras = r.totalPrepaid.isPositive;
  return TableBlock(
    'Repayment schedule',
    columns: const ['Year', 'Principal', 'Interest', 'Balance'],
    rows: [
      for (final (i, y) in _byYear(r).indexed)
        [
          ResultValue.text('${i + 1}'),
          ResultValue.money(y.principal),
          ResultValue.money(y.interest),
          ResultValue.money(y.balance),
        ],
    ],
    alternate: TableBlock(
      'Repayment schedule',
      label: 'Monthly',
      columns: [
        'EMI no.',
        'EMI',
        'Principal',
        'Interest',
        if (extras) 'Part-payment',
        'Balance',
      ],
      rows: [
        for (final x in r.rows)
          [
            ResultValue.text('${x.month}'),
            ResultValue.money(x.payment),
            ResultValue.money(x.principal),
            ResultValue.money(x.interest),
            if (extras) ResultValue.money(x.prepayment),
            ResultValue.money(x.balance),
          ],
      ],
    ),
  );
}
