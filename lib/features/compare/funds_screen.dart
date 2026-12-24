import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/format/number_formatter.dart';
import '../../core/math_engine/dec.dart';
import '../../core/math_engine/funds.dart';
import '../../core/registry/calc_result.dart';
import '../../core/registry/calculator_module.dart';
import '../../core/registry/input_spec.dart';
import '../../data/repositories/fund_repository.dart';
import '../shared/form_screen.dart';
import '../shared/rate_badge.dart';

final compareFunds = CalculatorModule.custom(
  id: 'compare_funds',
  title: 'Compare Funds',
  subtitle: 'Mutual funds: what a SIP became',
  category: CalcCategory.investments,
  icon: Icons.leaderboard_rounded,
  keywords: const [
    'sip', 'mf', 'best', 'top', 'returns', 'nav', 'large cap', 'mid cap', //
    'small cap', 'flexi cap', 'elss', 'tax saver', 'index', 'nifty',
  ],
  screen: (l) => FundsScreen(launch: l),
);

/// The price service refuses browsers, so the web app shows the prices it was
/// published with. `tool/update_funds.py` refreshes them before publishing.
const _canUpdate = !kIsWeb;

class FundsScreen extends StatefulWidget {
  const FundsScreen({super.key, required this.launch});
  final ModuleLaunch launch;
  @override
  State<FundsScreen> createState() => _FundsScreenState();
}

class _FundsScreenState extends State<FundsScreen> {
  bool _started = false;
  CalculatorModule? _module;
  List<FundPrices>? _builtFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final s = AppScope.of(context);
    unawaited(
      s.funds.load().then((_) {
        if (_canUpdate && s.settings.autoRefreshRates && s.funds.isStale) {
          s.funds.refresh();
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final funds = AppScope.of(context).funds;
    return ListenableBuilder(
      listenable: funds,
      builder: (context, _) {
        if (!funds.isLoaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!identical(_builtFor, funds.funds)) {
          _builtFor = funds.funds;
          _module = buildFundModule(funds);
        }
        return FormScreen(
          launch: ModuleLaunch(_module!, restored: widget.launch.restored),
          banner: RateBadge(
            asOf: funds.asOf,
            dateOnly: true,
            bundled: funds.isBundled,
            stale: funds.isStale,
            refreshing: funds.refreshing,
            error: funds.error,
            staleText: 'Prices are published each working evening',
            onRefresh: _canUpdate ? funds.refresh : null,
          ),
        );
      },
    );
  }
}

CalculatorModule buildFundModule(FundRepository repo) => CalculatorModule(
  id: compareFunds.id,
  title: compareFunds.title,
  subtitle: compareFunds.subtitle,
  category: compareFunds.category,
  icon: compareFunds.icon,
  disclaimer:
      'Past results only, not a forecast or a recommendation. The best funds of '
      'one period are often not the best of the next. Mutual funds can lose '
      'money. Tax and exit loads are not included.',
  inputs: const [
    ChoiceInput(
      id: 'category',
      label: 'Type of fund',
      options: {
        'large': 'Large cap',
        'flexi': 'Flexi cap',
        'mid': 'Mid cap',
        'small': 'Small cap',
        'elss': 'Tax saver (ELSS)',
        'nifty': 'Nifty 50 index',
      },
    ),
    ChoiceInput(
      id: 'mode',
      label: 'You would have invested',
      options: {'sip': 'Every month (SIP)', 'once': 'Once'},
    ),
    NumberInput(
      id: 'amount',
      label: 'Amount',
      initial: '5000',
      kind: NumberKind.money,
      min: '1',
      max: '100000000',
      presets: ['1000', '5000', '10000', '100000'],
    ),
    ChoiceInput(
      id: 'years',
      label: 'Over the last',
      initial: '5',
      options: {
        '1': '1 year',
        '3': '3 years',
        '5': '5 years',
        '10': '10 years',
      },
    ),
  ],
  compute: (v) {
    final sip = v.choice('mode') == 'sip';
    final years = int.parse(v.choice('years'));
    final all = pastOutcomes(
      [
        for (final f in repo.funds)
          if (f.category == v.choice('category')) f,
      ],
      repo.months,
      years: years,
      amount: v.dec('amount').toDouble(),
      monthly: sip,
    );
    if (all.length < 3) {
      throw const CalcException('Too few funds are old enough for this period');
    }
    final middle = all[all.length ~/ 2];
    ResultValue money(double x) =>
        ResultValue.money(Dec.parse(x.toStringAsFixed(2)));
    ResultValue rate(FundOutcome o) => o.yearlyPercent == null
        ? const ResultValue.text('–')
        : ResultValue.percent(Dec.parse(o.yearlyPercent!.toStringAsFixed(2)));
    List<ResultValue> row(int rank, FundOutcome o) => [
      ResultValue.text('$rank. ${o.fund.name}'),
      rate(o),
      money(o.paid),
      money(o.value),
      money(o.value - o.paid),
    ];
    const columns = ['Fund', 'Yearly return', 'Paid in', 'Value now', 'Gain'];
    final back = years * 12 + 1;
    final from = repo.months[repo.months.length - back + (sip ? 1 : 0)];
    final history = [
      for (final o in all.take(3))
        valueOverTime(
          o.fund,
          years: years,
          amount: v.dec('amount').toDouble(),
          monthly: sip,
        ),
    ];
    final shownDays = [
      ...repo.months.skip(repo.months.length - back + (sip ? 1 : 0)),
      all.first.fund.latestOn,
    ];
    return CalcResult(
      label: 'Best past result',
      headline: money(all.first.value),
      caption: all.first.fund.name,
      rows: [
        ResultRow('You would have paid in', money(all.first.paid)),
        for (final (i, o) in all.take(3).indexed)
          ResultRow('${i + 1}. ${o.fund.name}', money(o.value)),
        ResultRow('Middle fund of ${all.length}', money(middle.value)),
        ResultRow('Lowest of ${all.length}', money(all.last.value)),
      ],
      blocks: [
        LinesBlock(
          'Top 3 over time',
          series: [for (final o in all.take(3)) o.fund.name, 'Paid in'],
          points: [
            for (final (i, on) in shownDays.indexed)
              ColumnPoint(formatDate(on), [
                for (final v in [
                  for (final h in history) h.values[i],
                  history.first.paid[i],
                ])
                  Dec.parse(v.toStringAsFixed(2)),
              ]),
          ],
        ),
        TableBlock(
          'Top 3 by past result',
          label: 'Top 3',
          wideFirst: true,
          columns: columns,
          rows: [for (var i = 0; i < 3; i++) row(i + 1, all[i])],
          alternate: TableBlock(
            'All funds',
            label: 'All ${all.length}',
            wideFirst: true,
            columns: columns,
            rows: [for (final (i, o) in all.indexed) row(i + 1, o)],
          ),
        ),
      ],
      notes: [
        sip
            ? 'Assumes $years × 12 payments, one at each month end from '
                  '${formatDate(from)}.'
            : 'Assumes one payment on ${formatDate(from)}.',
        'Direct plans with growth, from funds that have run for at least five '
            'years. Funds that closed are not shown, which flatters the '
            'averages.',
        'Prices: Association of Mutual Funds in India.',
      ],
    );
  },
);
