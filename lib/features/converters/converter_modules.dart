library;

import 'package:material_ui/material_ui.dart';

import '../../core/registry/calculator_module.dart';
import 'currency_screen.dart';
import 'size_tables_screen.dart';
import 'unit_screen.dart';

final List<CalculatorModule> converterModules = [
  CalculatorModule.custom(
    id: 'currency',
    title: 'Currency',
    subtitle: 'Works offline, with fees if you want them',
    category: CalcCategory.converters,
    icon: Icons.currency_exchange_rounded,
    keywords: const ['fx', 'exchange rate', 'forex', 'dollar', 'rupee', 'euro'],
    screen: (l) => CurrencyScreen(launch: l),
  ),
  _units(
    'area',
    'Area & Land',
    'Acres, guntha, bigha, cents and more',
    Icons.landscape_rounded,
    ['land', 'plot', 'hectare', 'sq ft', 'gaj', 'katha', 'square'],
  ),
  _units(
    'length',
    'Length & Distance',
    'Millimetres to miles',
    Icons.straighten_rounded,
    ['mm', 'cm', 'km', 'inch', 'feet', 'yard', 'nautical', 'dimensions'],
  ),
  _units(
    'volume',
    'Volume',
    'Litres, gallons, cups and cubic units',
    Icons.local_drink_rounded,
    ['ml', 'liquid', 'capacity', 'size'],
  ),
  _units(
    'weight',
    'Weight',
    'Kilograms, pounds, tola and more',
    Icons.scale_rounded,
    ['mass', 'kg', 'gram', 'ounce', 'gold'],
  ),
  _units(
    'speed',
    'Speed & Pace',
    'km/h, mph, knots and running pace',
    Icons.directions_run_rounded,
    ['running', 'min/km', 'marathon'],
  ),
  _units(
    'data',
    'Data Size',
    'KB, MB, GB and KiB, MiB, GiB',
    Icons.sd_card_rounded,
    ['file', 'storage', 'bytes', 'disk'],
  ),
  _units(
    'temperature',
    'Temperature',
    'Celsius, Fahrenheit and Kelvin',
    Icons.thermostat_rounded,
    ['weather', 'oven', 'fever'],
  ),
  CalculatorModule.custom(
    id: 'size_tables',
    title: 'Clothes & Shoes',
    subtitle: 'UK, US and EU sizes side by side',
    category: CalcCategory.converters,
    icon: Icons.checkroom_rounded,
    keywords: const ['size', 'shirt', 'dress', 'footwear', 'chart'],
    screen: (l) => SizeTablesScreen(launch: l),
  ),
];

/// [id] doubles as the unit dimension id.
CalculatorModule _units(
  String id,
  String title,
  String subtitle,
  IconData icon,
  List<String> keywords,
) => CalculatorModule.custom(
  id: id,
  title: title,
  subtitle: subtitle,
  category: CalcCategory.converters,
  icon: icon,
  keywords: ['unit', 'convert', ...keywords],
  screen: (l) => UnitScreen(launch: l, dimensionId: id),
);
