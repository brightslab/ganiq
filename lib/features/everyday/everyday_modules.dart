library;

import 'package:material_ui/material_ui.dart';

import '../../core/converters/catalog.dart';
import '../../core/converters/unit.dart';
import '../../core/format/number_formatter.dart';
import '../../core/math_engine/dec.dart';
import '../../core/math_engine/everyday.dart';
import '../../core/registry/calc_result.dart';
import '../../core/registry/calculator_module.dart';
import '../../core/registry/input_spec.dart';

final List<CalculatorModule> everydayModules = [
  _percentage,
  _discount,
  _tax,
  _tip,
  _unitPrice,
  _age,
  _dates,
  _bmi,
];

bool Function(InputValues) _when(String id, Set<String> values) =>
    (v) => values.contains(v.choice(id));

final _percentage = CalculatorModule(
  id: 'percentage',
  title: 'Percentage',
  subtitle: 'Find a share, a ratio or a change',
  category: CalcCategory.everyday,
  icon: Icons.percent_rounded,
  keywords: const ['percent', 'increase', 'decrease', 'change', 'ratio'],
  inputs: const [
    ChoiceInput(
      id: 'mode',
      label: 'I want to find',
      options: {
        'of': 'A% of B',
        'what': 'A as a % of B',
        'change': 'Change from A to B',
        'up': 'B plus A%',
        'down': 'B minus A%',
      },
    ),
    NumberInput(id: 'a', label: 'A', initial: '15', min: '-1000000000000'),
    NumberInput(id: 'b', label: 'B', initial: '2400', min: '-1000000000000'),
  ],
  compute: (v) {
    final a = v.dec('a');
    final b = v.dec('b');
    final share = percentOf(a, b);
    return switch (v.choice('mode')) {
      'of' => CalcResult(label: 'A% of B', headline: ResultValue.number(share)),
      'what' => CalcResult(
        label: 'A as a share of B',
        headline: ResultValue.percent(whatPercent(a, b)),
      ),
      'change' => CalcResult(
        label: percentChange(a, b).isNegative ? 'Decrease' : 'Increase',
        headline: ResultValue.percent(percentChange(a, b).abs()),
        rows: [ResultRow('Difference', ResultValue.number(b - a))],
      ),
      'up' => CalcResult(
        label: 'B plus A%',
        headline: ResultValue.number(b + share),
        rows: [ResultRow('Added', ResultValue.number(share))],
      ),
      _ => CalcResult(
        label: 'B minus A%',
        headline: ResultValue.number(b - share),
        rows: [ResultRow('Taken off', ResultValue.number(share))],
      ),
    };
  },
);

final _discount = CalculatorModule(
  id: 'discount',
  title: 'Discount',
  subtitle: 'Sale price, stacked offers and tax',
  category: CalcCategory.everyday,
  icon: Icons.sell_rounded,
  keywords: const ['sale', 'offer', 'coupon', 'shopping', 'price'],
  inputs: const [
    NumberInput(
      id: 'price',
      label: 'Original price',
      initial: '2499',
      kind: NumberKind.money,
    ),
    NumberInput(
      id: 'first',
      label: 'Discount',
      initial: '20',
      kind: NumberKind.percent,
      max: '100',
      sliderMin: '0',
      sliderMax: '100',
      sliderStep: '1',
    ),
    NumberInput(
      id: 'second',
      label: 'Extra discount on the reduced price',
      initial: '0',
      kind: NumberKind.percent,
      max: '100',
      optional: true,
      presets: ['0', '5', '10', '15'],
    ),
    NumberInput(
      id: 'tax',
      label: 'Tax added at the till',
      initial: '0',
      kind: NumberKind.percent,
      max: '100',
      optional: true,
    ),
  ],
  compute: (v) {
    final d = discount(v.dec('price'), v.dec('first'), v.dec('second'));
    final tax = percentOf(v.dec('tax'), d.finalPrice).money;
    return CalcResult(
      label: 'You pay',
      headline: ResultValue.money(d.finalPrice + tax),
      rows: [
        ResultRow('You save', ResultValue.money(d.saved), emphasis: true),
        ResultRow('Total discount', ResultValue.percent(d.effectivePercent)),
        if (tax.isPositive) ResultRow('Tax', ResultValue.money(tax)),
      ],
    );
  },
);

final _tax = CalculatorModule(
  id: 'gst',
  title: 'GST / VAT',
  subtitle: 'Add tax to a price or take it out',
  category: CalcCategory.everyday,
  icon: Icons.receipt_long_rounded,
  keywords: const ['tax', 'cgst', 'sgst', 'igst', 'invoice', 'vat'],
  disclaimer: 'Check which rate applies to your goods or service.',
  inputs: [
    const NumberInput(
      id: 'amount',
      label: 'Amount',
      initial: '10000',
      kind: NumberKind.money,
    ),
    const NumberInput(
      id: 'rate',
      label: 'Tax rate',
      initial: '18',
      kind: NumberKind.percent,
      max: '100',
      presets: ['5', '12', '18', '20', '28', '40'],
    ),
    const ChoiceInput(
      id: 'mode',
      label: 'The amount',
      options: {'add': 'Excludes tax', 'extract': 'Includes tax'},
    ),
    const ToggleInput(
      id: 'split',
      label: 'Split into CGST and SGST',
      help: 'For sales within one Indian state.',
    ),
  ],
  compute: (v) {
    final r = salesTax(
      v.dec('amount').money,
      v.dec('rate'),
      inclusive: v.choice('mode') == 'extract',
    );
    final half = (r.tax / Dec.two).money;
    final adding = v.choice('mode') == 'add';
    return CalcResult(
      label: adding ? 'Price with tax' : 'Price before tax',
      headline: ResultValue.money(adding ? r.gross : r.net),
      rows: [
        ResultRow('Before tax', ResultValue.money(r.net)),
        ResultRow('Tax', ResultValue.money(r.tax), emphasis: true),
        if (v.flag('split')) ...[
          ResultRow('CGST', ResultValue.money(half)),
          ResultRow('SGST', ResultValue.money(r.tax - half)),
        ],
        ResultRow('With tax', ResultValue.money(r.gross)),
      ],
      blocks: [
        ShareBlock('Price and tax', [
          ChartSlice('Before tax', r.net),
          ChartSlice('Tax', r.tax),
        ]),
      ],
    );
  },
);

final _tip = CalculatorModule(
  id: 'tip',
  title: 'Tip & Split Bill',
  subtitle: 'Each person’s share, tip included',
  category: CalcCategory.everyday,
  icon: Icons.restaurant_rounded,
  keywords: const ['restaurant', 'share', 'people', 'friends'],
  inputs: const [
    NumberInput(
      id: 'bill',
      label: 'Bill',
      initial: '1850',
      kind: NumberKind.money,
    ),
    NumberInput(
      id: 'tip',
      label: 'Tip',
      initial: '10',
      kind: NumberKind.percent,
      max: '100',
      sliderMin: '0',
      sliderMax: '30',
      sliderStep: '1',
    ),
    NumberInput(
      id: 'people',
      label: 'People',
      initial: '4',
      kind: NumberKind.whole,
      min: '1',
      max: '1000',
      sliderMin: '1',
      sliderMax: '20',
    ),
    ToggleInput(id: 'round', label: 'Round each share up to a whole amount'),
  ],
  compute: (v) {
    final n = v.whole('people');
    final r = splitBill(
      v.dec('bill').money,
      v.dec('tip'),
      n,
      roundUp: v.flag('round'),
    );
    final over = r.perPerson * n.dec - r.total;
    return CalcResult(
      label: 'Each person pays',
      headline: ResultValue.money(r.perPerson),
      rows: [
        ResultRow('Tip', ResultValue.money(r.tip)),
        ResultRow('Total bill', ResultValue.money(r.total)),
        if (over.isPositive)
          ResultRow('Left over after rounding', ResultValue.money(over)),
      ],
    );
  },
);

/// Pack units grouped by what they measure; only like can be compared.
final Map<String, (String, Unit)> _packUnits = {
  for (final id in ['g', 'kg', 'oz', 'lb'])
    id: ('weight', weightDimension.units.firstWhere((u) => u.id == id)),
  for (final id in ['ml', 'l', 'floz_us', 'gal_us'])
    id: ('volume', volumeDimension.units.firstWhere((u) => u.id == id)),
};

final _unitPrice = CalculatorModule(
  id: 'unit_price',
  title: 'Unit Price',
  subtitle: 'Which pack is the better buy?',
  category: CalcCategory.everyday,
  icon: Icons.shopping_cart_rounded,
  keywords: const ['compare', 'grocery', 'value', 'cheapest', 'shopping'],
  inputs: [
    RowsInput(
      id: 'items',
      label: 'Packs to compare',
      rowName: 'Pack',
      minRows: 2,
      maxRows: 12,
      columns: [
        const NumberInput(
          id: 'price',
          label: 'Price',
          initial: '100',
          kind: NumberKind.money,
        ),
        const NumberInput(
          id: 'size',
          label: 'Size',
          initial: '1',
          min: '0.0001',
        ),
        ChoiceInput(
          id: 'unit',
          label: 'Unit',
          options: {
            for (final e in _packUnits.entries) e.key: e.value.$2.symbol,
            'pcs': 'pieces',
          },
        ),
      ],
      initialRows: const [
        {'price': '120', 'size': '500', 'unit': 'g'},
        {'price': '215', 'size': '1', 'unit': 'kg'},
      ],
    ),
  ],
  compute: (v) {
    final rows = v.rows('items');
    String kind(String unit) => _packUnits[unit]?.$1 ?? 'count';
    final kinds = {for (final r in rows) kind(r.choice('unit'))};
    if (kinds.length > 1) {
      throw const CalcException(
        'Use one kind of unit: all weights, all volumes or all pieces',
      );
    }
    final per = [
      for (final r in rows)
        r.dec('price') /
            (_packUnits[r.choice('unit')]?.$2.toBase(r.dec('size')) ??
                r.dec('size')),
    ];
    final best = per.reduce(Dec.min);
    final worst = per.reduce(Dec.max);
    final unit = switch (kinds.single) {
      'weight' => 'kg',
      'volume' => 'L',
      _ => 'piece',
    };
    final winners = [
      for (final (i, p) in per.indexed)
        if (p == best) 'Pack ${i + 1}',
    ];
    return CalcResult(
      label: winners.length == rows.length
          ? 'Same value'
          : 'Best value: ${winners.join(' and ')}',
      headline: ResultValue.money(best.money),
      caption:
          'per $unit'
          '${worst.isPositive && best < worst ? ', ${((worst - best) / worst * Dec.hundred).roundTo(1)}% below the dearest' : ''}',
      rows: [
        for (final (i, p) in per.indexed)
          ResultRow(
            'Pack ${i + 1} per $unit',
            ResultValue.money(p.money),
            emphasis: p == best,
          ),
      ],
    );
  },
);

final _age = CalculatorModule(
  id: 'age',
  title: 'Age',
  subtitle: 'Exact age and days to the next birthday',
  category: CalcCategory.everyday,
  icon: Icons.cake_rounded,
  keywords: const ['birthday', 'date of birth', 'dob', 'years old'],
  inputs: const [
    DateInput(id: 'dob', label: 'Date of birth', initialOffsetDays: -9131),
    DateInput(id: 'on', label: 'Age on'),
  ],
  compute: (v) {
    final dob = v.date('dob');
    final on = v.date('on');
    if (dob.isAfter(on)) {
      throw const CalcException('The date of birth is after the other date');
    }
    final s = calendarSpan(dob, on);
    final next = addMonths(dob, (s.years + 1) * 12);
    final wait = next.difference(on).inDays;
    return CalcResult(
      label: 'Age',
      headline: ResultValue.text('${s.years} years'),
      caption: '${s.months} months and ${s.days} days',
      rows: [
        ResultRow('Born on a', ResultValue.text(weekdayName(dob))),
        ResultRow('Total months', ResultValue.number(s.totalMonths.dec)),
        ResultRow('Total weeks', ResultValue.number((s.totalDays ~/ 7).dec)),
        ResultRow('Total days', ResultValue.number(s.totalDays.dec)),
        ResultRow(
          'Next birthday',
          ResultValue.text('${weekdayName(next)}, ${formatDate(next)}'),
        ),
        ResultRow('Days to go', ResultValue.number(wait.dec)),
      ],
      notes: [
        if (dob.month == 2 && dob.day == 29)
          'In years without 29 February, the birthday is counted on '
              '28 February.',
      ],
    );
  },
);

final _dates = CalculatorModule(
  id: 'date_difference',
  title: 'Dates',
  subtitle: 'Days between dates, or a date from today',
  category: CalcCategory.everyday,
  icon: Icons.calendar_month_rounded,
  keywords: const [
    'difference',
    'duration',
    'deadline',
    'add days',
    'weekdays',
  ],
  inputs: [
    const ChoiceInput(
      id: 'mode',
      label: 'I want to',
      options: {
        'between': 'Count between dates',
        'add': 'Add to a date',
        'subtract': 'Subtract from a date',
      },
    ),
    const DateInput(id: 'from', label: 'Start date'),
    DateInput(
      id: 'to',
      label: 'End date',
      initialOffsetDays: 90,
      visibleWhen: _when('mode', {'between'}),
    ),
    ToggleInput(
      id: 'inclusive',
      label: 'Count the end date too',
      visibleWhen: _when('mode', {'between'}),
    ),
    for (final (id, label, initial, max) in [
      ('years', 'Years', '0', '500'),
      ('months', 'Months', '0', '6000'),
      ('days', 'Days', '30', '200000'),
    ])
      NumberInput(
        id: id,
        label: label,
        initial: initial,
        max: max,
        kind: NumberKind.whole,
        optional: true,
        visibleWhen: _when('mode', {'add', 'subtract'}),
      ),
  ],
  compute: (v) {
    final from = v.date('from');
    final mode = v.choice('mode');
    if (mode == 'between') {
      final to = v.date('to');
      final extra = v.flag('inclusive') ? 1 : 0;
      final s = calendarSpan(from, to);
      final (a, b) = to.isBefore(from) ? (to, from) : (from, to);
      final days = s.totalDays + extra;
      return CalcResult(
        label: 'Difference',
        headline: ResultValue.text('$days day${days == 1 ? '' : 's'}'),
        rows: [
          ResultRow(
            'Years, months, days',
            ResultValue.text('${s.years}y ${s.months}m ${s.days}d'),
          ),
          ResultRow(
            'Weeks and days',
            ResultValue.text('${days ~/ 7}w ${days % 7}d'),
          ),
          ResultRow(
            'Monday to Friday',
            ResultValue.number(
              weekdaysBetween(
                a,
                DateTime.utc(b.year, b.month, b.day + extra),
              ).dec,
            ),
          ),
        ],
        notes: const [
          'Public holidays are not removed from the weekday count.',
        ],
      );
    }
    final sign = mode == 'add' ? 1 : -1;
    final shifted = addMonths(
      from,
      sign * (v.whole('years') * 12 + v.whole('months')),
    );
    final r = DateTime.utc(
      shifted.year,
      shifted.month,
      shifted.day + sign * v.whole('days'),
    );
    if (r.year < 1) throw const CalcException('That is before year 1');
    return CalcResult(
      label: 'Resulting date',
      headline: ResultValue.text(formatDate(r)),
      caption: weekdayName(r),
    );
  },
);

final _bmi = CalculatorModule(
  id: 'bmi',
  title: 'BMI',
  subtitle: 'Body mass index and healthy weight',
  category: CalcCategory.everyday,
  icon: Icons.monitor_weight_rounded,
  keywords: const ['body mass', 'weight', 'health', 'height'],
  disclaimer:
      'For adults aged 18 and over. BMI does not account for muscle, age or '
      'pregnancy, and is not a diagnosis.',
  inputs: [
    const ChoiceInput(
      id: 'system',
      label: 'Units',
      options: {'metric': 'cm and kg', 'imperial': 'ft, in and lb'},
    ),
    NumberInput(
      id: 'cm',
      label: 'Height',
      initial: '170',
      min: '50',
      max: '275',
      suffix: 'cm',
      sliderMin: '120',
      sliderMax: '210',
      visibleWhen: _when('system', {'metric'}),
    ),
    NumberInput(
      id: 'kg',
      label: 'Weight',
      initial: '65',
      min: '10',
      max: '650',
      suffix: 'kg',
      sliderMin: '30',
      sliderMax: '180',
      sliderStep: '0.5',
      visibleWhen: _when('system', {'metric'}),
    ),
    NumberInput(
      id: 'ft',
      label: 'Height, feet',
      initial: '5',
      min: '2',
      max: '8',
      kind: NumberKind.whole,
      suffix: 'ft',
      visibleWhen: _when('system', {'imperial'}),
    ),
    NumberInput(
      id: 'inch',
      label: 'Height, inches',
      initial: '7',
      max: '11.99',
      suffix: 'in',
      optional: true,
      visibleWhen: _when('system', {'imperial'}),
    ),
    NumberInput(
      id: 'lb',
      label: 'Weight',
      initial: '143',
      min: '22',
      max: '1430',
      suffix: 'lb',
      sliderMin: '66',
      sliderMax: '400',
      visibleWhen: _when('system', {'imperial'}),
    ),
    const ToggleInput(
      id: 'asian',
      label: 'Use Asian-Pacific ranges',
      help: 'Lower limits recommended for South and East Asian adults.',
    ),
  ],
  compute: (v) {
    final metric = v.choice('system') == 'metric';
    final metres = metric
        ? v.dec('cm') / Dec.hundred
        : (v.dec('ft') * 12.dec + v.dec('inch')) * '0.0254'.dec;
    final kg = metric ? v.dec('kg') : v.dec('lb') * '0.45359237'.dec;
    final asian = v.flag('asian');
    final value = bmi(kg, metres).roundTo(1);
    final high = asian ? '22.9'.dec : '24.9'.dec;
    String weight(Dec limit) {
      final w = limit * metres * metres;
      return (metric ? w : w / '0.45359237'.dec).toFixed(1);
    }

    return CalcResult(
      label: bmiClass(value, asian: asian),
      headline: ResultValue.number(value),
      caption: 'kg/m²',
      rows: [
        ResultRow(
          'Healthy weight for this height',
          ResultValue.text(
            '${weight('18.5'.dec)} to ${weight(high)} '
            '${metric ? 'kg' : 'lb'}',
          ),
        ),
      ],
      blocks: [
        GaugeBlock(
          'Where this sits',
          min: 12.dec,
          value: value,
          bands: [
            GaugeBand('Underweight', '18.5'.dec, const Color(0xFF4F8DFF)),
            GaugeBand(
              'Healthy',
              asian ? 23.dec : 25.dec,
              const Color(0xFF1DB98F),
            ),
            GaugeBand(
              'Overweight',
              asian ? 25.dec : 30.dec,
              const Color(0xFFFFB81F),
            ),
            GaugeBand('Obese', 42.dec, const Color(0xFFF0478A)),
          ],
        ),
      ],
    );
  },
);
