/// Understands "2.783 grams of gold", "22 karat gold 1 tola", "silver rate".
library;

import '../math_engine/dec.dart';
import '../math_engine/metals.dart';
import 'spoken_conversion.dart';

class SpokenMetal {
  const SpokenMetal(this.metal, this.weight, this.unit, this.purity);
  final Metal metal;
  final Dec weight;

  /// A key of [metalUnitGrams].
  final String unit;

  /// A key of [goldPurity] or [silverPurity].
  final String purity;

  @override
  String toString() => '$weight $unit ${metal.name} $purity';
}

const _metals = {
  'gold': Metal.gold,
  'sona': Metal.gold,
  'silver': Metal.silver,
  'chandi': Metal.silver,
};
const _karatWords = {'k', 'kt', 'karat', 'karats', 'carat', 'carats', 'ct'};
const _filler = {
  'of', 'the', 'rate', 'rates', 'price', 'prices', 'value', 'cost', //
  'worth', 'today', 'todays', "today's", 'now', 'current', 'is', 'what',
  'whats', 'how', 'much', 'for', 'per', 'in', 'to', 'rupees', 'inr', 'pure',
  'show', 'me', 'please', 'and',
};
const _units = {
  'g': 'g', 'gm': 'g', 'gms': 'g', 'gram': 'g', 'grams': 'g', //
  'kg': 'kg', 'kgs': 'kg', 'kilo': 'kg', 'kilos': 'kg', 'kilogram': 'kg',
  'kilograms': 'kg', 'mg': 'mg', 'milligram': 'mg', 'milligrams': 'mg',
  'tola': 'tola', 'tolas': 'tola', 'tolla': 'tola', 'thola': 'tola',
  'sovereign': 'sovereign', 'sovereigns': 'sovereign', 'pavan': 'sovereign',
  'pavans': 'sovereign', 'pawan': 'sovereign', 'savaran': 'sovereign',
  'ounce': 'ozt', 'ounces': 'ozt', 'oz': 'ozt',
};

/// Null unless every word of [text] fits a question about gold or silver.
SpokenMetal? parseSpokenMetal(String text) {
  if (text.length > 120) return null;
  final words = spokenTokens(text);
  final named = words.where(_metals.containsKey).toSet();
  if (named.length != 1) return null;
  final metal = _metals[named.single]!;
  words.removeWhere(_metals.containsKey);

  var purity = metal == Metal.gold ? '24' : '999';
  for (var i = 0; i + 1 < words.length; i++) {
    if (!_karatWords.contains(words[i + 1])) continue;
    // "Twenty two karat" is two words before the unit.
    for (final from in [if (i > 0) i - 1, i]) {
      final n = '${parseSpokenNumber(words.sublist(from, i + 1))}';
      if (metal == Metal.gold && goldPurity.containsKey(n)) {
        purity = n;
        words.removeRange(from, i + 2);
        break;
      }
    }
    break;
  }
  if (metal == Metal.silver &&
      (words.remove('925') | words.remove('sterling'))) {
    purity = '925';
  }

  final rest = words.where((w) => !_filler.contains(w)).toList();
  if (rest.isEmpty) return SpokenMetal(metal, Dec.one, 'g', purity);
  final unit = _units[rest.removeLast()];
  if (unit == null) return null;
  if (unit == 'ozt' && rest.isNotEmpty && rest.last == 'troy') {
    rest.removeLast();
  }
  final weight = rest.isEmpty ? Dec.one : parseSpokenNumber(rest);
  return weight == null || weight.isNegative
      ? null
      : SpokenMetal(metal, weight, unit, purity);
}
