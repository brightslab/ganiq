// Compiles and runs the template from docs/ADDING_A_CALCULATOR.md, so the
// guide cannot drift away from the code.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omnicalc/core/format/number_formatter.dart';
import 'package:omnicalc/core/registry/calc_result.dart';
import 'package:omnicalc/core/registry/calculator_module.dart';
import 'package:omnicalc/core/registry/calculator_registry.dart';
import 'package:omnicalc/core/registry/input_spec.dart';
import 'package:omnicalc/features/modules.dart';

final fuelCost = CalculatorModule(
  id: 'fuel_cost',
  title: 'Fuel Cost',
  subtitle: 'What a trip costs in fuel',
  category: CalcCategory.everyday,
  icon: Icons.local_gas_station_rounded,
  keywords: const ['petrol', 'diesel', 'mileage', 'trip'],
  inputs: const [
    NumberInput(
      id: 'distance',
      label: 'Distance',
      initial: '250',
      suffix: 'km',
      sliderMin: '0',
      sliderMax: '2000',
      sliderStep: '10',
    ),
    NumberInput(
      id: 'mileage',
      label: 'Mileage',
      initial: '18',
      suffix: 'km/L',
      min: '0.1',
    ),
    NumberInput(
      id: 'price',
      label: 'Fuel price per litre',
      initial: '100',
      kind: NumberKind.money,
    ),
  ],
  compute: (v) {
    final litres = v.dec('distance') / v.dec('mileage');
    return CalcResult(
      label: 'Trip cost',
      headline: ResultValue.money((litres * v.dec('price')).money),
      rows: [ResultRow('Fuel needed', ResultValue.number(litres.money, 'L'))],
    );
  },
);

void main() {
  test('the documented template works in the registry', () {
    final registry = CalculatorRegistry([...buildRegistry().all, fuelCost]);
    final m = registry.search('petrol').single;
    final r = m.run(InputValues.initial(m.inputs!, DateTime.utc(2026)));
    expect(r.result!.headline.format(const NumberFormatter()), '₹1,388.89');
    expect(
      m
          .run(
            InputValues.initial(
              m.inputs!,
              DateTime.utc(2026),
            ).with_('mileage', '0'),
          )
          .errors,
      contains('mileage'),
    );
  });
}
