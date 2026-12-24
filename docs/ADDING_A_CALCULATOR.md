# Adding calculators, units and inputs

Existing screens and navigation never need to change.

## A new calculator

**1. Write the module.** Put it in the matching file under `lib/features/`, or a
new one. This example is compiled and run by
`test/core/example_module_test.dart`.

```dart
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
```

**2. Register it.** Add `fuelCost` to `everydayModules`, or directly to the list
in `lib/features/modules.dart`.

It now appears on the dashboard and in search, with sliders, validation, history,
favourites, copy and share.

**3. Test it.** `test/core/modules_test.dart` already runs every registered
module with default, extreme and malformed inputs. Add one benchmark of your own
with a known answer.

Rules:

- `id` values, for modules and inputs, are saved in history. Never rename them
  after release.
- Put reusable formulas in `core/math_engine/` as pure functions on `Dec`.
- Never use `double` in a formula. Write `'0.05'.dec` or `12.dec`.
- Throw `CalcException('What to do about it')` for impossible inputs.
- Round money with `.money` when it is paid or shown, not in between.

## Inputs you can use

| Input | For |
|---|---|
| `NumberInput` | Money, percentages, whole and plain numbers; slider and preset buttons are optional |
| `ChoiceInput` | One of several options; becomes a dropdown above five |
| `ToggleInput` | On or off |
| `DateInput` | A calendar date |
| `TextInput` | A short label |
| `RowsInput` | Repeating groups, such as cash flows or products |
| `CustomInput` | Anything else: supply your own editor widget |

Show an input only when it matters with `visibleWhen: (v) => v.flag('prepay')`.
Hidden inputs are not validated.

## Results you can return

`ResultValue.money`, `.percent`, `.number` and `.text` for figures;
`ShareBlock` (3D ring), `ColumnsBlock` (3D columns), `GaugeBlock`, `TableBlock`
(with an optional monthly view and spreadsheet copy) and `CustomBlock` for your
own widget.

## A calculator with its own screen

Use `CalculatorModule.custom(..., screen: (launch) => MyScreen(launch: launch))`.
Wrap the screen in `ScreenFrame` to get the title bar and favourite button.

## A new unit

- **As a user:** open a converter and choose Edit units. No code is needed.
- **Built in:** add one line to `lib/core/converters/catalog.dart`:

```dart
_land('ankanam', 'Ankanam', '6.68901888', '72 ft²'),
```

The number is the size in the base unit (m² for area). `_land` units can be
resized by the user; `_u` units are fixed unless `editable: true`.

A new kind of unit needs a `UnitDimension` in the same file, an entry in
`buildUnitRegistry()`, and one `_units(...)` line in `converter_modules.dart`.

## A new loan type

One `_loan(...)` call in `lib/features/loans/loan_modules.dart` with its starting
amount, rate and tenure.

## A new category

Add a value to `CalcCategory`, a paint in `Candy.of`, and an accent colour in
both `OmniColors` themes. The compiler flags the paint if you forget it.
