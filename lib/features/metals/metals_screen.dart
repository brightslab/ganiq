import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/math_engine/dec.dart';
import '../../core/math_engine/metals.dart';
import '../../core/registry/calc_result.dart';
import '../../core/registry/calculator_module.dart';
import '../../core/registry/input_spec.dart';
import '../shared/form_screen.dart';
import '../shared/rate_badge.dart';

const _unitNames = {
  'g': 'Grams',
  'tola': 'Tola',
  'sovereign': 'Sovereign / pavan (8 g)',
  'kg': 'Kilograms',
  'ozt': 'Troy ounces',
  'mg': 'Milligrams',
};
const _unitShort = {
  'g': 'g',
  'tola': 'tola',
  'sovereign': 'sovereign',
  'kg': 'kg',
  'ozt': 'troy oz',
  'mg': 'mg',
};

final metalsModule = CalculatorModule.custom(
  id: 'metals',
  title: 'Gold & Silver',
  subtitle: 'Today’s rate for any weight and purity',
  category: CalcCategory.everyday,
  icon: Icons.diamond_rounded,
  keywords: const [
    'rate', 'price', 'jewellery', 'tola', 'gram', 'karat', 'carat', //
    'sovereign', 'pavan', 'making charges', 'sona', 'chandi', '22k', '24k',
  ],
  screen: (l) => MetalsScreen(launch: l),
);

/// World price turned into the user's own currency.
class MetalPricing {
  MetalPricing(AppServices s)
    : code = s.fx.codes.contains(s.settings.currencyCode)
          ? s.settings.currencyCode
          : 'USD',
      _s = s;
  final AppServices _s;
  final String code;

  String get defaultDuty => code == 'INR' ? indiaMetalDuty : '0';

  Dec pureGram(Metal m, Dec duty) => pureGramPrice(
    usdPerOunce: m == Metal.gold
        ? _s.metals.snapshot.gold
        : _s.metals.snapshot.silver,
    localPerUsd: _s.fx.rate(code),
    dutyPercent: duty,
  );
}

class MetalsScreen extends StatefulWidget {
  const MetalsScreen({super.key, required this.launch});
  final ModuleLaunch launch;
  @override
  State<MetalsScreen> createState() => _MetalsScreenState();
}

class _MetalsScreenState extends State<MetalsScreen> {
  CalculatorModule? _module;
  Object? _builtFor;

  /// Rebuilt only when a rate changes, so typing stays fast.
  CalculatorModule _moduleFor(AppServices s) {
    final key = (s.metals.snapshot, s.fx.snapshot, s.settings.currencyCode);
    if (_module == null || _builtFor != key) {
      _builtFor = key;
      _module = _build(MetalPricing(s));
    }
    return _module!;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.metals, s.fx]),
      builder: (context, _) => FormScreen(
        launch: ModuleLaunch(_moduleFor(s), restored: widget.launch.restored),
        banner: RateBadge(
          asOf: s.metals.snapshot.asOf,
          bundled: s.metals.snapshot.bundled,
          stale: s.metals.isStale,
          refreshing: s.metals.refreshing || s.fx.refreshing,
          error: s.metals.error,
          staleText: 'Older than today’s market',
          onRefresh: () => Future.wait([s.metals.refresh(), s.fx.refresh()]),
        ),
      ),
    );
  }

  CalculatorModule _build(MetalPricing pricing) => CalculatorModule(
    id: metalsModule.id,
    title: metalsModule.title,
    subtitle: metalsModule.subtitle,
    category: metalsModule.category,
    icon: metalsModule.icon,
    disclaimer:
        'An estimate from the world price, exchange rate and import duty. '
        'Local jewellers and official Indian rates often differ by a percent '
        'or two.',
    inputs: [
      const ChoiceInput(
        id: 'metal',
        label: 'Metal',
        options: {'gold': 'Gold', 'silver': 'Silver'},
      ),
      const NumberInput(id: 'weight', label: 'Weight', initial: '1'),
      const ChoiceInput(id: 'unit', label: 'Unit', options: _unitNames),
      ChoiceInput(
        id: 'karat',
        label: 'Purity',
        options: const {'24': '24K', '22': '22K', '18': '18K', '14': '14K'},
        visibleWhen: (v) => v.choice('metal') == 'gold',
      ),
      ChoiceInput(
        id: 'fineness',
        label: 'Purity',
        options: const {'999': '999 pure', '925': '925 sterling'},
        visibleWhen: (v) => v.choice('metal') == 'silver',
      ),
      const ToggleInput(
        id: 'bill',
        label: 'Add making charges and GST',
        help: 'For the full price of jewellery.',
      ),
      NumberInput(
        id: 'making',
        label: 'Making charges',
        initial: '10',
        kind: NumberKind.percent,
        max: '100',
        sliderMin: '0',
        sliderMax: '35',
        sliderStep: '0.5',
        visibleWhen: (v) => v.flag('bill'),
      ),
      NumberInput(
        id: 'gst',
        label: 'GST',
        initial: '3',
        kind: NumberKind.percent,
        max: '100',
        visibleWhen: (v) => v.flag('bill'),
      ),
      const NumberInput(
        id: 'own',
        label: 'Your jeweller’s rate per gram',
        initial: '',
        kind: NumberKind.money,
        optional: true,
        help: 'Leave empty to use today’s rate.',
      ),
      NumberInput(
        id: 'duty',
        label: 'Import duty included',
        initial: pricing.defaultDuty,
        kind: NumberKind.percent,
        max: '100',
        help: 'India charges 15% on gold and silver.',
        visibleWhen: (v) => v.dec('own').isZero,
      ),
    ],
    compute: (v) {
      final gold = v.choice('metal') == 'gold';
      final purities = gold ? goldPurity : silverPurity;
      final grade = v.choice(gold ? 'karat' : 'fineness');
      final own = v.dec('own');
      final pure = own.isPositive
          ? own / purities[grade]!
          : pricing.pureGram(gold ? Metal.gold : Metal.silver, v.dec('duty'));
      Dec gram(String p) => (pure * purities[p]!).money;
      final rate = gram(grade);
      final unit = v.choice('unit');
      final value = (v.dec('weight') * metalUnitGrams[unit]! * rate).money;
      final bill = jewelleryBill(
        metal: value,
        makingPercent: v.flag('bill') ? v.dec('making') : Dec.zero,
        taxPercent: v.flag('bill') ? v.dec('gst') : Dec.zero,
      );
      String name(String p) => gold ? '${p}K' : p;
      final metal = gold ? 'gold' : 'silver';
      return CalcResult(
        label: v.flag('bill')
            ? 'Jewellery price'
            : '${name(grade)} $metal value',
        headline: ResultValue.money(bill.total),
        caption: 'for ${v.text('weight')} ${_unitShort[unit]}',
        rows: [
          ResultRow('1 gram', ResultValue.money(rate), emphasis: true),
          if (gold) ...[
            ResultRow('10 grams', ResultValue.money((rate * Dec.ten).money)),
            ResultRow(
              '1 sovereign (8 g)',
              ResultValue.money((rate * 8.dec).money),
            ),
          ] else
            ResultRow('1 kilogram', ResultValue.money((rate * 1000.dec).money)),
          ResultRow('1 tola', ResultValue.money((rate * gramsPerTola).money)),
          if (v.flag('bill')) ...[
            ResultRow('Metal', ResultValue.money(bill.metal)),
            ResultRow('Making charges', ResultValue.money(bill.making)),
            ResultRow('GST', ResultValue.money(bill.tax)),
          ],
        ],
        blocks: [
          if (v.flag('bill'))
            ShareBlock('What you pay for', [
              ChartSlice('Metal', bill.metal),
              ChartSlice('Making', bill.making),
              ChartSlice('GST', bill.tax),
            ]),
          TableBlock(
            'All purities',
            columns: const ['Purity', '1 gram', '10 grams', '1 tola'],
            rows: [
              for (final p in purities.keys)
                [
                  ResultValue.text(name(p)),
                  ResultValue.money(gram(p)),
                  ResultValue.money((gram(p) * Dec.ten).money),
                  ResultValue.money((gram(p) * gramsPerTola).money),
                ],
            ],
          ),
        ],
      );
    },
  );
}
