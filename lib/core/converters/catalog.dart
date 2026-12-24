/// Built-in unit catalogue. Factors are exact definitions unless a unit is
/// marked `editable`, in which case local custom decides the true size.
library;

import '../math_engine/dec.dart';
import 'unit.dart';

Unit _u(
  String id,
  String name,
  String symbol,
  String factor, {
  String group = 'Common',
  String? divisor,
  String? offset,
  bool editable = false,
  bool reciprocal = false,
  String? note,
}) => Unit(
  id: id,
  name: name,
  symbol: symbol,
  factor: factor.dec,
  divisor: divisor?.dec,
  offset: offset?.dec,
  group: group,
  editable: editable,
  reciprocal: reciprocal,
  note: note,
);

Unit _land(String id, String name, String sqMetres, String note) => _u(
  id,
  name,
  name.toLowerCase(),
  sqMetres,
  group: 'Regional land units',
  editable: true,
  note: note,
);

final areaDimension = UnitDimension(
  id: 'area',
  name: 'Area & Land',
  baseSymbol: 'm²',
  defaultFrom: 'acre',
  defaultTo: 'sqft',
  units: [
    _u('sqm', 'Square metre', 'm²', '1'),
    _u('sqft', 'Square foot', 'ft²', '0.09290304'),
    _u('sqyd', 'Square yard (gaj)', 'yd²', '0.83612736'),
    _u('acre', 'Acre', 'ac', '4046.8564224'),
    _u('hectare', 'Hectare', 'ha', '10000'),
    _u('sqcm', 'Square centimetre', 'cm²', '0.0001'),
    _u('sqin', 'Square inch', 'in²', '0.00064516'),
    _u('sqkm', 'Square kilometre', 'km²', '1000000'),
    _u('sqmi', 'Square mile', 'mi²', '2589988.110336'),
    _land('guntha', 'Guntha', '101.17141056', '1/40 acre (1,089 ft²)'),
    _land('cent', 'Cent', '40.468564224', '1/100 acre (435.6 ft²)'),
    _land('ground', 'Ground', '222.967296', 'Tamil Nadu: 2,400 ft²'),
    _land(
      'bigha_up',
      'Bigha (UP, Bihar, Rajasthan pucca)',
      '2529.285264',
      '3,025 yd². Differs between districts',
    ),
    _land(
      'bigha_wb',
      'Bigha (West Bengal)',
      '1337.803776',
      '1,600 yd² (14,400 ft²)',
    ),
    _land('bigha_as', 'Bigha (Assam)', '1337.803776', '14,400 ft²'),
    _land(
      'bigha_gj',
      'Bigha (Gujarat)',
      '1618.74256896',
      '17,424 ft² (16 guntha)',
    ),
    _land('biswa', 'Biswa', '126.4642632', '1/20 of a 3,025 yd² bigha'),
    _land('katha_wb', 'Katha (West Bengal)', '66.8901888', '720 ft²'),
    _land(
      'katha_br',
      'Katha (Bihar)',
      '126.4642632',
      '1,361.25 ft². Differs between districts',
    ),
    _land('kanal', 'Kanal', '505.8570528', '5,445 ft² (1/8 acre)'),
    _land('marla', 'Marla', '25.29285264', '272.25 ft² (1/20 kanal)'),
  ],
);

final lengthDimension = UnitDimension(
  id: 'length',
  name: 'Length & Distance',
  baseSymbol: 'm',
  defaultFrom: 'km',
  defaultTo: 'mi',
  units: [
    _u('mm', 'Millimetre', 'mm', '0.001', group: 'Metric'),
    _u('cm', 'Centimetre', 'cm', '0.01', group: 'Metric'),
    _u('m', 'Metre', 'm', '1', group: 'Metric'),
    _u('km', 'Kilometre', 'km', '1000', group: 'Metric'),
    _u('in', 'Inch', 'in', '0.0254', group: 'Imperial'),
    _u('ft', 'Foot', 'ft', '0.3048', group: 'Imperial'),
    _u('yd', 'Yard', 'yd', '0.9144', group: 'Imperial'),
    _u('mi', 'Mile', 'mi', '1609.344', group: 'Imperial'),
    _u('nmi', 'Nautical mile', 'nmi', '1852', group: 'Navigation'),
  ],
);

final volumeDimension = UnitDimension(
  id: 'volume',
  name: 'Volume',
  baseSymbol: 'L',
  defaultFrom: 'l',
  defaultTo: 'gal_us',
  units: [
    _u('ml', 'Millilitre', 'ml', '0.001', group: 'Metric'),
    _u('l', 'Litre', 'L', '1', group: 'Metric'),
    _u('m3', 'Cubic metre', 'm³', '1000', group: 'Metric'),
    _u('cm3', 'Cubic centimetre', 'cm³', '0.001', group: 'Metric'),
    _u('gal_us', 'Gallon (US)', 'gal', '3.785411784', group: 'US'),
    _u('qt_us', 'Quart (US)', 'qt', '0.946352946', group: 'US'),
    _u('cup_us', 'Cup (US)', 'cup', '0.2365882365', group: 'US'),
    _u('floz_us', 'Fluid ounce (US)', 'fl oz', '0.0295735295625', group: 'US'),
    _u('gal_uk', 'Gallon (UK)', 'gal UK', '4.54609', group: 'Imperial'),
    _u('pt_uk', 'Pint (UK)', 'pt UK', '0.56826125', group: 'Imperial'),
    _u('ft3', 'Cubic foot', 'ft³', '28.316846592', group: 'Imperial'),
    _u('in3', 'Cubic inch', 'in³', '0.016387064', group: 'Imperial'),
  ],
);

final speedDimension = UnitDimension(
  id: 'speed',
  name: 'Speed & Pace',
  baseSymbol: 'm/s',
  defaultFrom: 'kmh',
  defaultTo: 'min_km',
  allowsCustomUnits: false,
  units: [
    _u(
      'kmh',
      'Kilometres per hour',
      'km/h',
      '1',
      divisor: '3.6',
      group: 'Speed',
    ),
    _u('mph', 'Miles per hour', 'mph', '0.44704', group: 'Speed'),
    _u('mps', 'Metres per second', 'm/s', '1', group: 'Speed'),
    _u('fps', 'Feet per second', 'ft/s', '0.3048', group: 'Speed'),
    _u('knot', 'Knot', 'kn', '1852', divisor: '3600', group: 'Speed'),
    // 1000 m ÷ (v min × 60 s) — faster running means a smaller number.
    Unit(
      id: 'min_km',
      name: 'Minutes per kilometre',
      symbol: 'min/km',
      factor: '1000'.dec / '60'.dec,
      reciprocal: true,
      group: 'Pace',
    ),
    _u(
      'min_mi',
      'Minutes per mile',
      'min/mi',
      '26.8224',
      reciprocal: true,
      group: 'Pace',
    ),
    _u(
      's_100m',
      'Seconds per 100 m',
      's/100 m',
      '100',
      reciprocal: true,
      group: 'Pace',
    ),
  ],
);

final dataDimension = UnitDimension(
  id: 'data',
  name: 'Data Size',
  baseSymbol: 'bytes',
  defaultFrom: 'gb',
  defaultTo: 'gib',
  units: [
    _u('bit', 'Bit', 'bit', '0.125', group: 'Basic'),
    _u('byte', 'Byte', 'B', '1', group: 'Basic'),
    _u('kb', 'Kilobyte', 'KB', '1000', group: 'Decimal (drives, networks)'),
    _u('mb', 'Megabyte', 'MB', '1000000', group: 'Decimal (drives, networks)'),
    _u(
      'gb',
      'Gigabyte',
      'GB',
      '1000000000',
      group: 'Decimal (drives, networks)',
    ),
    _u(
      'tb',
      'Terabyte',
      'TB',
      '1000000000000',
      group: 'Decimal (drives, networks)',
    ),
    _u('kib', 'Kibibyte', 'KiB', '1024', group: 'Binary (memory, Windows)'),
    _u('mib', 'Mebibyte', 'MiB', '1048576', group: 'Binary (memory, Windows)'),
    _u(
      'gib',
      'Gibibyte',
      'GiB',
      '1073741824',
      group: 'Binary (memory, Windows)',
    ),
    _u(
      'tib',
      'Tebibyte',
      'TiB',
      '1099511627776',
      group: 'Binary (memory, Windows)',
    ),
  ],
);

final weightDimension = UnitDimension(
  id: 'weight',
  name: 'Weight',
  baseSymbol: 'kg',
  defaultFrom: 'kg',
  defaultTo: 'lb',
  units: [
    _u('mg', 'Milligram', 'mg', '0.000001', group: 'Metric'),
    _u('g', 'Gram', 'g', '0.001', group: 'Metric'),
    _u('kg', 'Kilogram', 'kg', '1', group: 'Metric'),
    _u('quintal', 'Quintal', 'q', '100', group: 'Metric'),
    _u('tonne', 'Tonne', 't', '1000', group: 'Metric'),
    _u('oz', 'Ounce', 'oz', '0.028349523125', group: 'Imperial'),
    _u('lb', 'Pound', 'lb', '0.45359237', group: 'Imperial'),
    _u('st', 'Stone', 'st', '6.35029318', group: 'Imperial'),
    _u(
      'tola',
      'Tola',
      'tola',
      '0.0116638038',
      group: 'Regional',
      editable: true,
      note: '11.6638038 g. Many jewellers round to 11.66 g or 10 g',
    ),
    _u('ozt', 'Troy ounce', 'oz t', '0.0311034768', group: 'Jewellery'),
    _u('sovereign', 'Sovereign (pavan)', 'pavan', '0.008', group: 'Jewellery'),
    _u('carat', 'Carat (gems)', 'ct', '0.0002', group: 'Jewellery'),
    _u(
      'masha',
      'Masha',
      'masha',
      '0.00097198365',
      group: 'Jewellery',
      editable: true,
      note: '1/12 tola',
    ),
    _u(
      'ratti',
      'Ratti',
      'ratti',
      '0.00012149795625',
      group: 'Jewellery',
      editable: true,
      note: '1/96 tola. Gem sellers often use 0.18 g',
    ),
  ],
);

final temperatureDimension = UnitDimension(
  id: 'temperature',
  name: 'Temperature',
  baseSymbol: 'K',
  defaultFrom: 'c',
  defaultTo: 'f',
  allowsNegative: true,
  allowsCustomUnits: false,
  units: [
    _u('c', 'Celsius', '°C', '1', offset: '273.15'),
    _u('f', 'Fahrenheit', '°F', '5', divisor: '9', offset: '459.67'),
    _u('k', 'Kelvin', 'K', '1'),
  ],
);

UnitRegistry buildUnitRegistry() => UnitRegistry([
  areaDimension,
  lengthDimension,
  volumeDimension,
  speedDimension,
  dataDimension,
  weightDimension,
  temperatureDimension,
]);
