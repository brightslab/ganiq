/// Side-by-side offers of public-sector banks.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/math_engine/dec.dart';
import '../../core/math_engine/finance.dart';
import '../../core/math_engine/tenure.dart';
import '../../core/registry/calc_result.dart';
import '../../core/registry/calculator_module.dart';
import '../../core/registry/input_spec.dart';
import '../../data/bank_rates.dart';

const _checkFirst =
    "Rates were copied from the banks' own websites and last checked on "
    '$bankRatesChecked. Banks change them without notice, so confirm with the '
    'bank before you decide.';

/// Offers the user was quoted, for banks not listed or a personal deal.
const _ownOffers = RowsInput(
  id: 'own',
  label: 'Other offers you have',
  rowName: 'Offer',
  minRows: 0,
  maxRows: 8,
  initialRows: [],
  columns: [
    TextInput(id: 'name', label: 'Bank', initial: 'Other bank'),
    NumberInput(
      id: 'rate',
      label: 'Interest rate',
      initial: '7',
      kind: NumberKind.percent,
      max: '50',
    ),
  ],
);

final compareDeposits = CalculatorModule(
  id: 'compare_deposits',
  title: 'Compare FD & RD',
  subtitle: 'Public-sector banks, best maturity first',
  category: CalcCategory.investments,
  icon: Icons.account_balance_rounded,
  keywords: const [
    'fixed deposit', 'recurring deposit', 'nationalised', 'nationalized', //
    'government', 'sbi', 'pnb', 'baroda', 'union', 'central', 'indian bank',
    'uco', 'interest rate', 'best', 'senior citizen',
  ],
  disclaimer: _checkFirst,
  inputs: [
    const ChoiceInput(
      id: 'kind',
      label: 'Deposit',
      options: {'fd': 'Fixed (FD)', 'rd': 'Recurring (RD)'},
    ),
    NumberInput(
      id: 'amount',
      label: 'Deposit amount',
      initial: '100000',
      kind: NumberKind.money,
      min: '1',
      max: '29999999',
      sliderMin: '5000',
      sliderMax: '5000000',
      sliderStep: '5000',
      help: 'These rates apply below ₹3 crore.',
      visibleWhen: (v) => v.choice('kind') == 'fd',
    ),
    NumberInput(
      id: 'monthly',
      label: 'Paid in every month',
      initial: '5000',
      kind: NumberKind.money,
      min: '1',
      max: '200000',
      sliderMin: '500',
      sliderMax: '100000',
      sliderStep: '500',
      visibleWhen: (v) => v.choice('kind') == 'rd',
    ),
    const NumberInput(
      id: 'years',
      label: 'Time in years',
      initial: '1',
      kind: NumberKind.whole,
      max: '10',
      sliderMin: '0',
      sliderMax: '10',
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
    NumberInput(
      id: 'days',
      label: 'Extra days',
      initial: '0',
      kind: NumberKind.whole,
      max: '3650',
      suffix: 'days',
      optional: true,
      help: 'For a special term such as 444 days, set years to 0.',
      visibleWhen: (v) => v.choice('kind') == 'fd',
    ),
    const ToggleInput(
      id: 'senior',
      label: 'Senior citizen',
      help: 'Aged 60 or over.',
    ),
    const DateInput(id: 'start', label: 'Starts on', firstYear: 2000),
    _ownOffers,
  ],
  compute: _deposits,
);

CalcResult _deposits(InputValues v) {
  final fd = v.choice('kind') == 'fd';
  final months = v.whole('years') * 12 + v.whole('months');
  final days = fd ? v.whole('days') : 0;
  final start = v.date('start');
  final end = addMonths(start, months).add(Duration(days: days));
  if (fd && end.difference(start).inDays < 7) {
    throw const CalcException('Banks take fixed deposits for 7 days or more');
  }
  if (!fd && months < 6) {
    throw const CalcException(
      'Recurring deposits usually run for 6 months or more',
    );
  }
  if (end.isAfter(addMonths(start, 120))) {
    throw const CalcException('Banks publish rates for up to 10 years');
  }
  final years = months.dec / 12.dec + days.dec / 365.dec;
  final paid = fd ? v.dec('amount').money : v.dec('monthly').money;
  final total = fd ? paid : paid * months.dec;

  Dec maturity(Dec rate) => fd
      ? fixedDeposit(
          principal: paid,
          annualPercent: rate,
          years: years,
          payout: FdPayout.maturity,
        ).maturity
      : recurringDeposit(
          instalment: paid,
          annualPercent: rate,
          months: months,
        ).last.value.money;

  final senior = v.flag('senior');
  final offers = [
    for (final b in depositRates)
      if (b.card.at(start, end) case final Dec base)
        (
          b.bank,
          base + (senior ? b.seniorExtra.at(start, end) ?? Dec.zero : Dec.zero),
          b.from,
        ),
    for (final r in v.rows('own')) (r.text('name'), r.dec('rate'), 'Yours'),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final known = <Dec, Dec>{};
  Dec at(Dec rate) => known[rate] ??= maturity(rate);
  final best = offers.first;
  final top = [
    for (final o in offers)
      if (o.$2 == best.$2) o.$1,
  ];

  return CalcResult(
    label: 'Highest maturity value',
    headline: ResultValue.money(at(best.$2)),
    caption: '${top.join(', ')} at ${best.$2}%',
    rows: [
      ResultRow('You pay in', ResultValue.money(total)),
      ResultRow('Interest earned', ResultValue.money(at(best.$2) - total)),
      ResultRow(
        'More than the lowest offer',
        ResultValue.money(at(best.$2) - at(offers.last.$2)),
        emphasis: true,
      ),
    ],
    blocks: [
      TableBlock(
        'All offers',
        wideFirst: true,
        columns: const ['Bank', 'Rate', 'Maturity', 'Interest', 'Rate from'],
        rows: [
          for (final (bank, rate, from) in offers)
            [
              ResultValue.text(bank),
              ResultValue.percent(rate),
              ResultValue.money(at(rate)),
              ResultValue.money(at(rate) - total),
              ResultValue.text(from),
            ],
        ],
      ),
      if (fd)
        TableBlock(
          'Special terms that pay more',
          wideFirst: true,
          columns: const ['Bank', 'Term', 'Rate'],
          rows: _specialTerms(senior, start),
        ),
    ],
    notes: [
      'Interest is compounded quarterly.',
      if (!fd)
        'Uses each bank’s fixed deposit rate for the same term, which is what '
            'most banks pay on recurring deposits.',
      if (senior) 'Includes the extra rate for residents aged 60 or over.',
      'Bank deposits are insured up to ₹5 lakh per person per bank.',
    ],
  );
}

List<List<ResultValue>> _specialTerms(bool senior, DateTime start) {
  final found = [
    for (final b in depositRates)
      for (final s in b.card.slabs)
        if (s.exact && s.value >= '6.5'.dec)
          (
            b.bank,
            s.term,
            s.value +
                (senior
                    ? b.seniorExtra.at(
                            start,
                            start.add(Duration(days: s.count)),
                          ) ??
                          Dec.zero
                    : Dec.zero),
          ),
  ]..sort((a, b) => b.$3.compareTo(a.$3));
  return [
    for (final (bank, term, rate) in found)
      [
        ResultValue.text(bank),
        ResultValue.text(term),
        ResultValue.percent(rate),
      ],
  ];
}

final compareLoans = CalculatorModule(
  id: 'compare_loans',
  title: 'Compare Loans',
  subtitle: 'EMI and total interest, bank by bank',
  category: CalcCategory.loans,
  icon: Icons.balance_rounded,
  keywords: const [
    'home', 'car', 'personal', 'education', 'nationalised', 'nationalized', //
    'government', 'sbi', 'baroda', 'interest rate', 'cheapest', 'best',
  ],
  disclaimer:
      '$_checkFirst Your own rate depends on your credit score, income and '
      'loan amount. Processing fees and insurance are not included.',
  inputs: const [
    ChoiceInput(
      id: 'kind',
      label: 'Loan',
      options: {
        'home': 'Home',
        'car': 'Car',
        'personal': 'Personal',
        'education': 'Education',
      },
    ),
    NumberInput(
      id: 'amount',
      label: 'Loan amount',
      initial: '2500000',
      kind: NumberKind.money,
      min: '1',
      sliderMin: '100000',
      sliderMax: '10000000',
      sliderStep: '100000',
    ),
    NumberInput(
      id: 'years',
      label: 'Time in years',
      initial: '15',
      kind: NumberKind.whole,
      min: '1',
      max: '30',
      sliderMin: '1',
      sliderMax: '30',
      suffix: 'years',
    ),
    _ownOffers,
  ],
  compute: _loans,
);

CalcResult _loans(InputValues v) {
  final amount = v.dec('amount').money;
  final months = v.whole('years') * 12;
  final offers = [
    for (final r in loanRates[v.choice('kind')]!)
      (r.bank, r.low.dec, r.high?.dec, r.from),
    for (final r in v.rows('own'))
      (r.text('name'), r.dec('rate'), null as Dec?, 'Yours'),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  Dec monthly(Dec rate) => emi(amount, rate, months).money;
  Dec interest(Dec rate) =>
      (emi(amount, rate, months) * months.dec - amount).money;
  final best = offers.first;
  final worst = offers.last;

  return CalcResult(
    label: 'Lowest EMI',
    headline: ResultValue.money(monthly(best.$2)),
    caption: '${best.$1}, from ${best.$2}%',
    rows: [
      ResultRow('Total interest', ResultValue.money(interest(best.$2))),
      ResultRow(
        'Less interest than the dearest offer',
        ResultValue.money(interest(worst.$2) - interest(best.$2)),
        emphasis: true,
      ),
    ],
    blocks: [
      TableBlock(
        'At each bank’s lowest rate',
        wideFirst: true,
        columns: const ['Bank', 'Rate', 'EMI', 'Total interest', 'Rate from'],
        rows: [
          for (final (bank, low, _, from) in offers)
            [
              ResultValue.text(bank),
              ResultValue.percent(low),
              ResultValue.money(monthly(low)),
              ResultValue.money(interest(low)),
              ResultValue.text(from),
            ],
        ],
      ),
      TableBlock(
        'At each bank’s highest rate',
        wideFirst: true,
        columns: const ['Bank', 'Rate', 'EMI', 'Total interest'],
        rows: [
          for (final (bank, _, high, _) in offers)
            if (high != null)
              [
                ResultValue.text(bank),
                ResultValue.percent(high),
                ResultValue.money(monthly(high)),
                ResultValue.money(interest(high)),
              ],
        ],
      ),
    ],
    notes: [
      'The lowest rate goes to borrowers with the best credit scores.',
      if (v.choice('kind') == 'home')
        'SBI’s home loan rate dates from before the Reserve Bank’s increase on '
            '4 Dec 2026, so it may be higher now.',
      'Other public-sector banks do not publish dated loan rates on a page we '
          'could check. Add their quotes above.',
    ],
  );
}
