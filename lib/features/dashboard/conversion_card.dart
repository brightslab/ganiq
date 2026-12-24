import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/services.dart';
import '../../core/converters/spoken_conversion.dart';
import '../../core/converters/spoken_metal.dart';
import '../../core/converters/spoken_words.dart';
import '../../core/format/number_formatter.dart';
import '../../core/math_engine/dec.dart';
import '../../core/math_engine/metals.dart';
import '../../data/repositories/fx_repository.dart';
import '../../design/tokens.dart';
import '../../design/widgets/slab.dart';
import '../metals/metals_screen.dart';

/// A worked-out conversion, ready to show. The full names are always shown,
/// so a misheard unit or the wrong kind of dollar is easy to spot.
class ConversionAnswer {
  const ConversionAnswer._({
    required this.question,
    required this.answer,
    required this.detail,
    required this.moduleId,
    required this.restored,
  });

  /// Today's value of an amount of gold or silver.
  factory ConversionAnswer.metal(
    SpokenMetal q,
    AppServices s,
    NumberFormatter f,
  ) {
    final gold = q.metal == Metal.gold;
    final pricing = MetalPricing(s);
    final rate =
        (pricing.pureGram(q.metal, pricing.defaultDuty.dec) *
                (gold ? goldPurity : silverPurity)[q.purity]!)
            .money;
    final value = (q.weight * metalUnitGrams[q.unit]! * rate).money;
    final name = gold ? '${q.purity}K gold' : '${q.purity} silver';
    const units = {'ozt': 'troy oz'};
    return ConversionAnswer._(
      question:
          '${f.number(q.weight)} ${units[q.unit] ?? q.unit} of $name is about',
      answer: f.money(value),
      detail:
          '${f.money(rate)} a gram. '
          'Rates from ${formatDateTime(s.metals.snapshot.asOf.toLocal())}',
      moduleId: 'metals',
      restored: {
        'metal': q.metal.name,
        'weight': '${q.weight}',
        'unit': q.unit,
        gold ? 'karat' : 'fineness': q.purity,
      },
    );
  }

  factory ConversionAnswer.of(
    SpokenConversion q,
    AppServices s,
    NumberFormatter f,
  ) {
    final String from, to, detail;
    String question;
    String answer;
    if (q.dimension == currencyDimension) {
      String name(String c) => currencyNames[c] ?? c;
      from = name(q.from);
      to = name(q.to);
      question = '${f.money(q.amount, symbol: q.from)} is about';
      final mine = s.fx.hasManualRate(q.from) || s.fx.hasManualRate(q.to);
      detail =
          '$from to $to. '
          '${mine ? 'Uses your own rate' : 'Rates from ${formatDate(s.fx.snapshot.asOf.toLocal())}'}';
      answer = q.amount.isNegative
          ? 'Must be 0 or more'
          : f.money(q.amount * s.fx.cross(q.from, q.to), symbol: q.to);
    } else {
      final a = s.units.unit(q.dimension, q.from);
      final b = s.units.unit(q.dimension, q.to);
      question = '${f.number(q.amount)} ${a.symbol} is';
      detail = '${a.name} to ${b.name}';
      if (q.amount.isNegative &&
          !s.units.dimension(q.dimension).allowsNegative) {
        answer = 'Must be 0 or more';
      } else if (q.dimension == 'temperature' &&
          a.toBase(q.amount).isNegative) {
        answer = 'Below absolute zero';
      } else {
        try {
          final v = s.units.convert(q.amount, a, b);
          answer = '${f.number(v, significant: 10)} ${b.symbol}';
        } on CalcException catch (e) {
          answer = e.message;
        }
      }
    }
    return ConversionAnswer._(
      question: question,
      answer: answer,
      detail: detail,
      moduleId: q.dimension,
      restored: {'amount': '${q.amount}', 'from': q.from, 'to': q.to},
    );
  }

  final String question;
  final String answer;
  final String detail;
  final String moduleId;
  final Map<String, Object?> restored;

  /// Opens the full calculator with the same amount and units.
  void open(BuildContext context) {
    final module = AppScope.of(context).registry.find(moduleId);
    if (module == null) return;
    openModule(context, module, restored: restored);
  }
}

class ConversionCard extends StatelessWidget {
  const ConversionCard(this.data, {super.key});
  final ConversionAnswer data;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ink = Candy.aqua.ink;
    return Semantics(
      liveRegion: true,
      child: TactileButton(
        paintwork: Candy.aqua,
        depth: Depth.card,
        radius: Radii.card,
        padding: const EdgeInsets.all(Space.l),
        semanticLabel:
            '${data.question} ${data.answer}. ${data.detail}. '
            'Open the calculator',
        onPressed: () => data.open(context),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(data.question, style: t.titleMedium!.copyWith(color: ink)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  data.answer,
                  style: t.displayMedium!.copyWith(color: ink),
                ),
              ),
              const SizedBox(height: Space.xs),
              Text(data.detail, style: t.bodyLarge!.copyWith(color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}
