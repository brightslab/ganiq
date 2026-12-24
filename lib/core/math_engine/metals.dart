/// Gold and silver values from world prices.
library;

import 'dec.dart';

enum Metal { gold, silver }

final Dec gramsPerTroyOunce = '31.1034768'.dec;
final Dec gramsPerTola = '11.6638038'.dec;

/// Weight units used by jewellers → grams.
final Map<String, Dec> metalUnitGrams = {
  'g': Dec.one,
  'tola': gramsPerTola,
  'sovereign': 8.dec,
  'kg': 1000.dec,
  'ozt': gramsPerTroyOunce,
  'mg': '0.001'.dec,
};

/// Fineness by hallmark. 24K and 999 are priced as pure metal, as in the
/// Indian trade.
final Map<String, Dec> goldPurity = {
  '24': Dec.one,
  '22': '0.916'.dec,
  '18': '0.75'.dec,
  '14': '0.585'.dec,
};
final Map<String, Dec> silverPurity = {'999': Dec.one, '925': '0.925'.dec};

/// Import duty on gold and silver in India since 13 May 2026.
const String indiaMetalDuty = '15';

/// Price of one pure gram in local money.
Dec pureGramPrice({
  required Dec usdPerOunce,
  required Dec localPerUsd,
  required Dec dutyPercent,
}) =>
    usdPerOunce *
    localPerUsd *
    (Dec.one + dutyPercent / Dec.hundred) /
    gramsPerTroyOunce;

/// A jeweller's bill: metal, then making charges, then tax on both.
({Dec metal, Dec making, Dec tax, Dec total}) jewelleryBill({
  required Dec metal,
  required Dec makingPercent,
  required Dec taxPercent,
}) {
  final making = (metal * makingPercent / Dec.hundred).money;
  final tax = ((metal + making) * taxPercent / Dec.hundred).money;
  return (metal: metal, making: making, tax: tax, total: metal + making + tax);
}
