library;

import 'package:material_ui/material_ui.dart';

import '../../core/format/number_formatter.dart';
import '../../core/math_engine/dec.dart';
import '../../core/math_engine/finance.dart';
import '../../core/registry/calc_result.dart';
import '../../core/registry/calculator_module.dart';
import '../../core/registry/input_spec.dart';

const _depositDisclaimer =
    'Estimate only. Banks differ in how they compound, round and count days, '
    'and may deduct tax at source or charge for early withdrawal.';
const _fundDisclaimer =
    'Illustration, not a forecast. Market returns vary and can be negative. '
    'Expense ratios, exit loads, stamp duty and taxes are not included.';

final List<CalculatorModule> investmentModules = [
  _fixedDeposit,
  _recurringDeposit,
  _sip,
  _lumpsum,
  _swp,
  _cagr,
  _xirr,
];

// --- shared pieces ----------------------------------------------------------

const _inflationToggle = ToggleInput(
  id: 'inflation_on',
  label: "Show value in today's money",
  help: 'Adjusts the final amount for inflation.',
);

final _inflationRate = NumberInput(
  id: 'inflation',
  label: 'Inflation per year',
  initial: '6',
  kind: NumberKind.percent,
  max: '50',
  sliderMin: '0',
  sliderMax: '15',
  sliderStep: '0.1',
  visibleWhen: (v) => v.flag('inflation_on'),
);

const _taxRate = NumberInput(
  id: 'tax',
  label: 'Tax on the interest',
  initial: '0',
  kind: NumberKind.percent,
  max: '60',
  optional: true,
  presets: ['0', '5', '20', '30'],
  help: 'Your income-tax rate, for an after-tax estimate.',
);

NumberInput _returnRate(
  String initial, {
  String label = 'Expected return per year',
}) => NumberInput(
  id: 'rate',
  label: label,
  initial: initial,
  kind: NumberKind.percent,
  max: '100',
  sliderMin: '0',
  sliderMax: '30',
  sliderStep: '0.1',
);

NumberInput _years(String initial, {String max = '60', String slider = '40'}) =>
    NumberInput(
      id: 'years',
      label: 'Time in years',
      initial: initial,
      kind: NumberKind.whole,
      max: max,
      sliderMin: '0',
      sliderMax: slider,
      suffix: 'years',
    );

const _months = NumberInput(
  id: 'months',
  label: 'Extra months',
  initial: '0',
  kind: NumberKind.whole,
  max: '11',
  suffix: 'months',
  optional: true,
);

int _totalMonths(InputValues v) {
  final n = v.whole('years') * 12 + v.whole('months');
  if (n < 1) throw const CalcException('Enter a time above zero');
  return n;
}

List<ResultRow> _taxRows(Dec interest, Dec maturity, Dec taxPercent) {
  if (!taxPercent.isPositive) return const [];
  final tax = (interest * taxPercent / Dec.hundred).money;
  return [
    ResultRow('Estimated tax', ResultValue.money(tax)),
    ResultRow('After tax', ResultValue.money(maturity - tax), emphasis: true),
  ];
}

List<ResultRow> _realRows(InputValues v, Dec amount, Dec years) =>
    v.flag('inflation_on')
    ? [
        ResultRow(
          "Worth in today's money",
          ResultValue.money(realValue(amount, v.dec('inflation'), years).money),
          emphasis: true,
        ),
      ]
    : const [];

/// Year-end points plus the final month when it falls inside a year.
List<SavingsPoint> _yearEnds(List<SavingsPoint> p) => [
  for (final x in p)
    if (x.month % 12 == 0 || x == p.last) x,
];

String _yearLabel(int month) => month % 12 == 0
    ? 'Yr ${month ~/ 12}'
    : month < 12
    ? '$month mo'
    : 'Yr ${month ~/ 12}+';

List<ResultBlock> _growthBlocks(
  List<SavingsPoint> p,
  String paidIn,
  String gain,
) => [
  ShareBlock('What the final amount is made of', [
    ChartSlice(paidIn, p.last.invested.money),
    ChartSlice(gain, p.last.gain.money),
  ]),
  ColumnsBlock(
    'Growth over time',
    series: [paidIn, gain],
    points: [
      for (final x in _yearEnds(p))
        ColumnPoint(_yearLabel(x.month), [x.invested.money, x.gain.money]),
    ],
  ),
  TableBlock(
    'Schedule',
    columns: ['Year', paidIn, gain, 'Value'],
    rows: [
      for (final x in _yearEnds(p))
        [
          ResultValue.text(_yearLabel(x.month)),
          ResultValue.money(x.invested.money),
          ResultValue.money(x.gain.money),
          ResultValue.money(x.value.money),
        ],
    ],
    alternate: TableBlock(
      'Schedule',
      label: 'Monthly',
      columns: ['Month', 'Paid', paidIn, gain, 'Value'],
      rows: [
        for (final x in p)
          [
            ResultValue.text('${x.month}'),
            ResultValue.money(x.contribution.money),
            ResultValue.money(x.invested.money),
            ResultValue.money(x.gain.money),
            ResultValue.money(x.value.money),
          ],
      ],
    ),
  ),
];

// --- deposits ---------------------------------------------------------------

final _fixedDeposit = CalculatorModule(
  id: 'fd',
  title: 'Fixed Deposit',
  subtitle: 'Maturity value or regular interest payouts',
  category: CalcCategory.investments,
  icon: Icons.savings_rounded,
  keywords: const [
    'fd',
    'term deposit',
    'bank',
    'interest',
    'compound',
    'simple',
  ],
  disclaimer: _depositDisclaimer,
  inputs: [
    const NumberInput(
      id: 'amount',
      label: 'Deposit amount',
      initial: '100000',
      kind: NumberKind.money,
      min: '1',
      sliderMin: '5000',
      sliderMax: '5000000',
      sliderStep: '5000',
    ),
    const NumberInput(
      id: 'rate',
      label: 'Interest rate per year',
      initial: '7',
      kind: NumberKind.percent,
      max: '50',
      sliderMin: '0',
      sliderMax: '15',
      sliderStep: '0.05',
    ),
    _years('5', max: '50', slider: '10'),
    _months,
    const NumberInput(
      id: 'days',
      label: 'Extra days',
      initial: '0',
      kind: NumberKind.whole,
      max: '364',
      suffix: 'days',
      optional: true,
    ),
    const ChoiceInput(
      id: 'payout',
      label: 'Interest is paid',
      options: {
        'maturity': 'At maturity, compounded',
        'monthly': 'Monthly',
        'quarterly': 'Quarterly',
        'halfYearly': 'Half-yearly',
        'yearly': 'Yearly',
        'simple': 'At maturity, simple',
      },
    ),
    ChoiceInput(
      id: 'compounding',
      label: 'Compounding',
      initial: '4',
      options: const {
        '12': 'Monthly',
        '4': 'Quarterly',
        '2': 'Half-yearly',
        '1': 'Yearly',
      },
      help: 'Most Indian banks compound quarterly.',
      visibleWhen: (v) => v.choice('payout') != 'simple',
    ),
    _taxRate,
  ],
  compute: (v) {
    final p = v.dec('amount').money;
    final rate = v.dec('rate');
    final years =
        v.whole('years').dec +
        v.whole('months').dec / 12.dec +
        v.whole('days').dec / 365.dec;
    final payout = FdPayout.values.byName(v.choice('payout'));
    final m = int.parse(v.choice('compounding'));
    FdResult at(Dec t) => fixedDeposit(
      principal: p,
      annualPercent: rate,
      years: t,
      payout: payout,
      compoundsPerYear: m,
    );
    final r = at(years);
    final regular = r.payout != null;
    final whole = years.ceil().toInt();
    return CalcResult(
      label: regular ? 'Interest each payout' : 'Maturity value',
      headline: ResultValue.money(r.payout ?? r.maturity),
      caption: regular
          ? '${r.payoutCount} payout${r.payoutCount == 1 ? '' : 's'}, then your deposit back'
          : null,
      rows: [
        ResultRow('Deposit', ResultValue.money(p)),
        ResultRow('Total interest', ResultValue.money(r.interest)),
        if (regular)
          ResultRow('Paid at maturity', ResultValue.money(r.maturity)),
        if (!regular)
          ResultRow(
            'Effective yearly yield',
            ResultValue.percent(cagr(p, r.maturity, years)),
          ),
        ..._taxRows(r.interest, p + r.interest, v.dec('tax')),
      ],
      blocks: [
        ShareBlock('Deposit and interest', [
          ChartSlice('Deposit', p),
          ChartSlice('Interest', r.interest),
        ]),
        ColumnsBlock(
          'Growth over time',
          series: const ['Deposit', 'Interest so far'],
          points: [
            for (var y = 1; y <= whole; y++)
              ColumnPoint(y.dec <= years ? 'Yr $y' : 'End', [
                p,
                at(Dec.min(y.dec, years)).interest,
              ]),
          ],
        ),
      ],
    );
  },
);

final _recurringDeposit = CalculatorModule(
  id: 'rd',
  title: 'Recurring Deposit',
  subtitle: 'Monthly savings with a month-by-month schedule',
  category: CalcCategory.investments,
  icon: Icons.event_repeat_rounded,
  keywords: const ['rd', 'monthly deposit', 'bank', 'savings'],
  disclaimer: _depositDisclaimer,
  inputs: [
    const NumberInput(
      id: 'amount',
      label: 'Monthly instalment',
      initial: '5000',
      kind: NumberKind.money,
      min: '1',
      sliderMin: '500',
      sliderMax: '100000',
      sliderStep: '500',
    ),
    const NumberInput(
      id: 'rate',
      label: 'Interest rate per year',
      initial: '7',
      kind: NumberKind.percent,
      max: '50',
      sliderMin: '0',
      sliderMax: '15',
      sliderStep: '0.05',
    ),
    _years('2', max: '30', slider: '10'),
    _months,
    const ChoiceInput(
      id: 'compounding',
      label: 'Compounding',
      initial: '12',
      options: {'12': 'Monthly', '4': 'Quarterly'},
      help: 'Choose Quarterly to match most Indian banks.',
    ),
    _taxRate,
  ],
  compute: (v) {
    final p = recurringDeposit(
      instalment: v.dec('amount').money,
      annualPercent: v.dec('rate'),
      months: _totalMonths(v),
      compoundsPerYear: int.parse(v.choice('compounding')),
    );
    final last = p.last;
    final gain = last.value.money - last.invested;
    return CalcResult(
      label: 'Maturity value',
      headline: ResultValue.money(last.value.money),
      rows: [
        ResultRow('Total deposited', ResultValue.money(last.invested)),
        ResultRow('Total interest', ResultValue.money(gain)),
        ..._taxRows(gain, last.value.money, v.dec('tax')),
      ],
      blocks: _growthBlocks(p, 'Deposited', 'Interest'),
    );
  },
);

// --- mutual funds -----------------------------------------------------------

final _sip = CalculatorModule(
  id: 'sip',
  title: 'SIP',
  subtitle: 'Monthly investing, with optional yearly step-up',
  category: CalcCategory.investments,
  icon: Icons.trending_up_rounded,
  keywords: const [
    'mutual fund',
    'step up',
    'monthly investment',
    'future value',
  ],
  disclaimer: _fundDisclaimer,
  inputs: [
    const NumberInput(
      id: 'amount',
      label: 'Monthly investment',
      initial: '10000',
      kind: NumberKind.money,
      min: '1',
      sliderMin: '500',
      sliderMax: '200000',
      sliderStep: '500',
    ),
    _returnRate('12'),
    _years('10'),
    _months,
    const NumberInput(
      id: 'step',
      label: 'Increase the SIP every year by',
      initial: '0',
      kind: NumberKind.percent,
      max: '100',
      optional: true,
      presets: ['0', '5', '10', '15'],
    ),
    _inflationToggle,
    _inflationRate,
  ],
  compute: (v) {
    final months = _totalMonths(v);
    final p = sip(
      monthly: v.dec('amount').money,
      annualPercent: v.dec('rate'),
      months: months,
      stepUpPercent: v.dec('step'),
    );
    final value = p.last.value.money;
    return CalcResult(
      label: 'Estimated value',
      headline: ResultValue.money(value),
      caption: 'after ${formatTenure(months)}',
      rows: [
        ResultRow('You invest', ResultValue.money(p.last.invested.money)),
        ResultRow('Estimated gain', ResultValue.money(p.last.gain.money)),
        if (v.dec('step').isPositive)
          ResultRow(
            'Final monthly SIP',
            ResultValue.money(p.last.contribution.money),
          ),
        ..._realRows(v, value, months.dec / 12.dec),
      ],
      blocks: _growthBlocks(p, 'Invested', 'Gain'),
      notes: const [
        'Assumes investing at the start of each month and a monthly return of '
            'one twelfth of the yearly rate, as fund-house calculators do.',
      ],
    );
  },
);

final _lumpsum = CalculatorModule(
  id: 'lumpsum',
  title: 'Lumpsum',
  subtitle: 'Future value of a one-time investment',
  category: CalcCategory.investments,
  icon: Icons.diamond_rounded,
  keywords: const ['mutual fund', 'one time', 'future value', 'compound'],
  disclaimer: _fundDisclaimer,
  inputs: [
    const NumberInput(
      id: 'amount',
      label: 'Investment',
      initial: '100000',
      kind: NumberKind.money,
      min: '1',
      sliderMin: '5000',
      sliderMax: '10000000',
      sliderStep: '5000',
    ),
    _returnRate('12'),
    _years('10'),
    _months,
    _inflationToggle,
    _inflationRate,
  ],
  compute: (v) {
    final months = _totalMonths(v);
    final p = v.dec('amount').money;
    Dec at(int m) => compoundAmount(p, v.dec('rate'), 1, m.dec / 12.dec).money;
    final value = at(months);
    final marks = [for (var m = 12; m < months; m += 12) m, months];
    return CalcResult(
      label: 'Estimated value',
      headline: ResultValue.money(value),
      caption: 'after ${formatTenure(months)}',
      rows: [
        ResultRow('You invest', ResultValue.money(p)),
        ResultRow('Estimated gain', ResultValue.money(value - p)),
        ResultRow(
          'Money multiplied',
          ResultValue.number((value / p).roundTo(2), 'times'),
        ),
        ..._realRows(v, value, months.dec / 12.dec),
      ],
      blocks: [
        ShareBlock('What the final amount is made of', [
          ChartSlice('Invested', p),
          ChartSlice('Gain', value - p),
        ]),
        ColumnsBlock(
          'Growth over time',
          series: const ['Invested', 'Gain'],
          points: [
            for (final m in marks) ColumnPoint(_yearLabel(m), [p, at(m) - p]),
          ],
        ),
      ],
    );
  },
);

final _swp = CalculatorModule(
  id: 'swp',
  title: 'SWP',
  subtitle: 'How long a corpus lasts with monthly withdrawals',
  category: CalcCategory.investments,
  icon: Icons.water_drop_rounded,
  keywords: const [
    'systematic withdrawal',
    'pension',
    'retirement',
    'mutual fund',
  ],
  disclaimer: _fundDisclaimer,
  inputs: [
    const NumberInput(
      id: 'amount',
      label: 'Starting corpus',
      initial: '5000000',
      kind: NumberKind.money,
      min: '1',
      sliderMin: '100000',
      sliderMax: '50000000',
      sliderStep: '100000',
    ),
    const NumberInput(
      id: 'withdrawal',
      label: 'Monthly withdrawal',
      initial: '35000',
      kind: NumberKind.money,
      min: '1',
      sliderMin: '1000',
      sliderMax: '500000',
      sliderStep: '1000',
    ),
    _returnRate('8'),
    _years('20'),
    _months,
    const NumberInput(
      id: 'step',
      label: 'Increase withdrawals every year by',
      initial: '0',
      kind: NumberKind.percent,
      max: '50',
      optional: true,
      presets: ['0', '4', '6', '8'],
    ),
    _inflationToggle,
    _inflationRate,
  ],
  compute: (v) {
    final months = _totalMonths(v);
    final p = swp(
      corpus: v.dec('amount').money,
      withdrawal: v.dec('withdrawal').money,
      annualPercent: v.dec('rate'),
      months: months,
      yearlyIncreasePercent: v.dec('step'),
    );
    final last = p.last;
    final ranOut = last.balance.isZero && last.month < months;
    final ends = [
      for (final x in p)
        if (x.month % 12 == 0 || x == last) x,
    ];
    return CalcResult(
      label: ranOut ? 'Money runs out after' : 'Left at the end',
      headline: ranOut
          ? ResultValue.text(formatTenure(last.month))
          : ResultValue.money(last.balance.money),
      caption: ranOut
          ? 'Withdraw less to last ${formatTenure(months)}'
          : 'after ${formatTenure(months)} of withdrawals',
      rows: [
        ResultRow(
          'Total withdrawn',
          ResultValue.money(last.totalWithdrawn.money),
        ),
        ResultRow(
          'Growth earned',
          ResultValue.money(
            (last.totalWithdrawn + last.balance - v.dec('amount').money).money,
          ),
        ),
        if (!ranOut) ..._realRows(v, last.balance.money, months.dec / 12.dec),
      ],
      blocks: [
        ColumnsBlock(
          'Balance over time',
          series: const ['Balance'],
          points: [
            for (final x in ends)
              ColumnPoint(_yearLabel(x.month), [x.balance.money]),
          ],
        ),
        TableBlock(
          'Schedule',
          columns: const ['Year', 'Withdrawn', 'Balance'],
          rows: [
            for (final x in ends)
              [
                ResultValue.text(_yearLabel(x.month)),
                ResultValue.money(x.totalWithdrawn.money),
                ResultValue.money(x.balance.money),
              ],
          ],
          alternate: TableBlock(
            'Schedule',
            label: 'Monthly',
            columns: const ['Month', 'Withdrawal', 'Withdrawn', 'Balance'],
            rows: [
              for (final x in p)
                [
                  ResultValue.text('${x.month}'),
                  ResultValue.money(x.withdrawn.money),
                  ResultValue.money(x.totalWithdrawn.money),
                  ResultValue.money(x.balance.money),
                ],
            ],
          ),
        ),
      ],
      notes: const ['Withdrawals are taken at the end of each month.'],
    );
  },
);

// --- return helpers ---------------------------------------------------------

final _cagr = CalculatorModule(
  id: 'cagr',
  title: 'CAGR',
  subtitle: 'Yearly growth rate between two values',
  category: CalcCategory.investments,
  icon: Icons.speed_rounded,
  keywords: const ['annual growth', 'return', 'compound annual'],
  disclaimer: _fundDisclaimer,
  inputs: [
    const NumberInput(
      id: 'begin',
      label: 'Starting value',
      initial: '100000',
      kind: NumberKind.money,
    ),
    const NumberInput(
      id: 'end',
      label: 'Final value',
      initial: '200000',
      kind: NumberKind.money,
    ),
    _years('5', max: '200'),
    _months,
  ],
  compute: (v) {
    final a = v.dec('begin');
    final b = v.dec('end');
    final years = _totalMonths(v).dec / 12.dec;
    final rate = cagr(a, b, years);
    return CalcResult(
      label: 'CAGR',
      headline: ResultValue.percent(rate),
      caption: 'growth per year',
      rows: [
        ResultRow('Total gain or loss', ResultValue.money((b - a).money)),
        ResultRow(
          'Total return',
          ResultValue.percent((b - a) / a * Dec.hundred),
        ),
      ],
    );
  },
);

final _xirr = CalculatorModule(
  id: 'xirr',
  title: 'XIRR',
  subtitle: 'True yearly return on irregular investments',
  category: CalcCategory.investments,
  icon: Icons.timeline_rounded,
  keywords: const ['irr', 'cash flow', 'return', 'mutual fund'],
  disclaimer: _fundDisclaimer,
  inputs: const [
    RowsInput(
      id: 'flows',
      label: 'Your transactions',
      rowName: 'Transaction',
      minRows: 2,
      maxRows: 100,
      help:
          'Enter the current value of the investment as money received today.',
      columns: [
        ChoiceInput(
          id: 'kind',
          label: 'Type',
          options: {'out': 'Invested', 'in': 'Received'},
        ),
        NumberInput(
          id: 'amount',
          label: 'Amount',
          initial: '10000',
          kind: NumberKind.money,
        ),
        DateInput(id: 'date', label: 'Date'),
      ],
      initialRows: [
        {'kind': 'out', 'amount': '100000', 'date': -730},
        {'kind': 'out', 'amount': '50000', 'date': -365},
        {'kind': 'in', 'amount': '180000'},
      ],
    ),
  ],
  compute: (v) {
    final flows = [
      for (final r in v.rows('flows'))
        CashFlow(
          r.date('date'),
          r.choice('kind') == 'out' ? -r.dec('amount') : r.dec('amount'),
        ),
    ];
    final net = flows.fold(Dec.zero, (Dec a, f) => a + f.amount);
    Dec sum(bool Function(Dec) test) => flows
        .where((f) => test(f.amount))
        .fold(Dec.zero, (Dec a, f) => a + f.amount.abs());
    return CalcResult(
      label: 'XIRR',
      headline: ResultValue.percent(xirr(flows)),
      caption: 'return per year',
      rows: [
        ResultRow('Invested', ResultValue.money(sum((a) => a.isNegative))),
        ResultRow('Received', ResultValue.money(sum((a) => a.isPositive))),
        ResultRow('Gain or loss', ResultValue.money(net)),
      ],
      notes: const [
        'Uses actual days ÷ 365, like XIRR in a spreadsheet. Returns over a '
            'few days or weeks look extreme when stretched to a year.',
      ],
    );
  },
);
