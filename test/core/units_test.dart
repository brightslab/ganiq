import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/converters/catalog.dart';
import 'package:omnicalc/core/converters/unit.dart';
import 'package:omnicalc/core/format/number_formatter.dart';
import 'package:omnicalc/core/math_engine/dec.dart';

void main() {
  final r = buildUnitRegistry();
  Dec c(String dim, String v, String from, String to) =>
      r.convert(v.dec, r.unit(dim, from), r.unit(dim, to));

  test('exact benchmark conversions', () {
    final cases = [
      ('area', '1', 'acre', 'sqft', '43560'),
      ('area', '1', 'acre', 'guntha', '40'),
      ('area', '1', 'acre', 'cent', '100'),
      ('area', '1', 'acre', 'sqyd', '4840'),
      ('area', '1', 'hectare', 'sqm', '10000'),
      ('area', '1', 'sqmi', 'acre', '640'),
      ('area', '1', 'bigha_up', 'sqyd', '3025'),
      ('area', '1', 'bigha_up', 'biswa', '20'),
      ('area', '1', 'bigha_wb', 'katha_wb', '20'),
      ('area', '1', 'bigha_gj', 'guntha', '16'),
      ('area', '1', 'bigha_up', 'katha_br', '20'),
      ('area', '1', 'acre', 'kanal', '8'),
      ('area', '1', 'kanal', 'marla', '20'),
      ('area', '1', 'ground', 'sqft', '2400'),
      ('length', '1', 'mi', 'ft', '5280'),
      ('length', '1', 'in', 'mm', '25.4'),
      ('length', '1', 'nmi', 'km', '1.852'),
      ('length', '26.21875', 'mi', 'km', '42.194988'),
      ('volume', '1', 'gal_us', 'l', '3.785411784'),
      ('volume', '1', 'gal_us', 'floz_us', '128'),
      ('volume', '1', 'gal_us', 'cup_us', '16'),
      ('volume', '1', 'gal_us', 'in3', '231'),
      ('volume', '1', 'gal_uk', 'pt_uk', '8'),
      ('volume', '1', 'ft3', 'in3', '1728'),
      ('data', '1', 'gib', 'mib', '1024'),
      ('data', '1', 'tb', 'gb', '1000'),
      ('data', '1', 'byte', 'bit', '8'),
      ('speed', '36', 'kmh', 'mps', '10'),
      ('speed', '1', 'knot', 'kmh', '1.852'),
      ('speed', '1', 'mph', 'kmh', '1.609344'),
      ('speed', '12', 'kmh', 'min_km', '5'),
      ('speed', '5', 'min_km', 'kmh', '12'),
      ('speed', '6', 'min_mi', 'mph', '10'),
      ('speed', '10', 's_100m', 'mps', '10'),
      ('weight', '1', 'lb', 'oz', '16'),
      ('weight', '1', 'st', 'lb', '14'),
      ('temperature', '100', 'c', 'f', '212'),
      ('temperature', '-40', 'c', 'f', '-40'),
      ('temperature', '0', 'k', 'c', '-273.15'),
    ];
    for (final (d, v, a, b, want) in cases) {
      expect(c(d, v, a, b).roundTo(30), want.dec, reason: '$v $a → $b');
    }
  });

  test('every pair round-trips', () {
    for (final d in r.dimensions) {
      for (final a in d.units) {
        for (final b in d.units) {
          final back = r.convert(r.convert('7.25'.dec, a, b), b, a);
          expect(
            (back - '7.25'.dec).abs() < '1e-25'.dec,
            isTrue,
            reason: '${a.id} ↔ ${b.id}',
          );
        }
      }
    }
  });

  test('zero pace has no speed', () {
    expect(
      () => c('speed', '0', 'min_km', 'kmh'),
      throwsA(isA<CalcException>()),
    );
  });

  test('overrides and custom units', () {
    final mine = buildUnitRegistry()
      ..applyOverrides([
        UnitOverride(
          dimensionId: 'area',
          unitId: 'bigha_up',
          factor: '2500'.dec,
        ),
        UnitOverride(dimensionId: 'area', unitId: 'acre', factor: '1'.dec),
        UnitOverride(
          dimensionId: 'area',
          unitId: 'custom_1',
          factor: '50'.dec,
          name: 'Plot',
          symbol: 'plot',
        ),
      ]);
    expect(mine.unit('area', 'bigha_up').factor, 2500.dec);
    // Exact international units cannot be changed.
    expect(mine.unit('area', 'acre').factor, '4046.8564224'.dec);
    expect(
      mine.convert(
        2.dec,
        mine.unit('area', 'custom_1'),
        mine.unit('area', 'sqm'),
      ),
      100.dec,
    );
  });

  test('duplicate registration fails fast', () {
    expect(() => buildUnitRegistry().register(areaDimension), throwsStateError);
  });

  test('number formatting', () {
    const india = NumberFormatter();
    const world = NumberFormatter(
      currencySymbol: r'$',
      grouping: DigitGrouping.international,
    );
    expect(india.money('123456789.5'.dec), '₹12,34,56,789.50');
    expect(world.money('123456789.5'.dec), r'$123,456,789.50');
    expect(world.money('-5'.dec), r'−$5.00');
    expect(
      const NumberFormatter(currencySymbol: 'AED').money(5.dec),
      'AED 5.00',
    );
    expect(world.number('0.1'.dec + '0.2'.dec), '0.3');
    expect(world.number(1.dec / 3.dec), '0.333333333333');
    expect(world.number('1e20'.dec), '1e20');
    expect(world.number('0.000000001234'.dec), '1.234e−9');
    expect(india.compact('12345678'.dec), '1.23 Cr');
    expect(india.compact('250000'.dec), '2.5 L');
    expect(world.compact('2500000'.dec), '2.5M');
    expect(world.compact('999'.dec), '999');
    expect(formatTenure(27), '2 years 3 months');
    expect(formatTenure(1), '1 month');
  });
}
