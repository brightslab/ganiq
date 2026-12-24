/// Understands conversions as people say them: "5 kilometres to miles",
/// "how many grams in a tola", "$2 million in crore rupees".
library;

import '../math_engine/dec.dart';
import 'spoken_words.dart';
import 'unit.dart';

/// A conversion request. For money, [dimension] is [currencyDimension] and
/// the unit ids are currency codes.
class SpokenConversion {
  const SpokenConversion({
    required this.dimension,
    required this.amount,
    required this.from,
    required this.to,
  });
  final String dimension;
  final Dec amount;
  final String from;
  final String to;

  @override
  String toString() => '$amount $from > $to';
}

typedef _Ref = ({String dimension, String unit});
typedef _Quantity = ({Dec amount, _Ref unit});

class SpokenConversionParser {
  /// [units] is read on construction, so build a new parser after the user
  /// edits their units.
  SpokenConversionParser(this._units, Iterable<String> currencyCodes) {
    void add(String phrase, String dimension, String unit) {
      final key = spokenTokens(phrase).join(' ');
      if (key.isEmpty) return;
      final refs = _phrases.putIfAbsent(key, () => []);
      final ref = (dimension: dimension, unit: unit);
      if (!refs.contains(ref)) refs.add(ref);
    }

    for (final d in _units.dimensions) {
      for (final u in _units.unitsOf(d.id)) {
        final words = [
          ...?unitWords[d.id]?[u.id],
          ...?unitShortForms[d.id]?[u.id],
          if (u.isCustom) u.name,
        ];
        for (final w in words) {
          for (final s in spellings(w)) {
            add(s, d.id, u.id);
          }
        }
        // Regional units use their long name as a symbol; the words cover them.
        add(u.symbol, d.id, u.id);
      }
    }
    for (final code in currencyCodes) {
      for (final w in currencyWords[code] ?? const <String>[]) {
        for (final s in spellings(w)) {
          add(s, currencyDimension, code);
        }
      }
      add(code, currencyDimension, code);
    }
    if (currencyCodes.contains('INR')) add('rs', currencyDimension, 'INR');
  }

  static const _maxLength = 160;
  static const _maxTokens = 24;
  static const _connectors = {'to', 'in', 'into', 'as', '=', 'equals'};
  static const _soundsLikeTo = {'2', 'two', 'too'};
  static final _trail = RegExp(r'( please| thanks| thank you| for me| now)+$');
  static final _lead = RegExp(
    r'^(please |hey |ok |can you |could you |tell me |convert |change |'
    r'what is |what are |whats |how much is |how much are |how much |calculate )+',
  );
  static final _reverse = RegExp(
    r'^how (?:many|much) (.+?) (?:is there in|are there in|are in|is in|in|is|'
    r'are|make|makes|for) (.+)$',
  );

  final UnitRegistry _units;
  final Map<String, List<_Ref>> _phrases = {};

  /// Null when [text] is not a complete conversion.
  SpokenConversion? parse(String text) {
    if (text.length > _maxLength) return null;
    final all = spokenTokens(text);
    if (all.isEmpty || all.length > _maxTokens) return null;
    final sentence = all.join(' ').replaceFirst(_trail, '');

    final asked = _reverse.firstMatch(sentence);
    if (asked != null) {
      final r = _match(
        _quantities(asked[2]!.split(' ')),
        _phrases[asked[1]] ?? const [],
      );
      if (r != null) return r;
    }

    final words = sentence.replaceFirst(_lead, '').split(' ');
    for (var i = 1; i < words.length - 1; i++) {
      if (!_connectors.contains(words[i])) continue;
      final r = _match(
        _quantities(words.sublist(0, i), impliedOne: true),
        _phrases[words.sublist(i + 1).join(' ')] ?? const [],
      );
      if (r != null) return r;
    }

    // "5 km" alone: show the usual partner unit.
    final q = _quantities(words).firstOrNull;
    if (q == null) {
      // "To" is often heard as "2": "10 inches 2 centimetres".
      for (var i = words.length - 2; i > 0; i--) {
        if (!_soundsLikeTo.contains(words[i])) continue;
        final r = _match(
          _quantities(words.sublist(0, i)),
          _phrases[words.sublist(i + 1).join(' ')] ?? const [],
        );
        if (r != null) return r;
      }
      return null;
    }
    return SpokenConversion(
      dimension: q.unit.dimension,
      amount: q.amount,
      from: q.unit.unit,
      to: _partner(q.unit),
    );
  }

  /// First pair measuring the same thing, so "pounds to kilos" is weight and
  /// "pounds to dollars" is money.
  SpokenConversion? _match(List<_Quantity> from, List<_Ref> to) {
    for (final q in from) {
      for (final t in to) {
        if (q.unit.dimension != t.dimension) continue;
        return SpokenConversion(
          dimension: t.dimension,
          amount: q.amount,
          from: q.unit.unit,
          to: t.unit,
        );
      }
    }
    return null;
  }

  String _partner(_Ref r) {
    if (r.dimension == currencyDimension) {
      return r.unit == 'INR' ? 'USD' : 'INR';
    }
    final d = _units.dimension(r.dimension);
    return r.unit == d.defaultTo ? d.defaultFrom : d.defaultTo;
  }

  /// Every reading of [w] as a number and a unit.
  List<_Quantity> _quantities(List<String> w, {bool impliedOne = false}) {
    if (w.isEmpty) return const [];
    final out = <_Quantity>[
      if (impliedOne)
        for (final r in _phrases[w.join(' ')] ?? const <_Ref>[])
          (amount: Dec.one, unit: r),
    ];
    // Longest number first: "5 k usd" is 5,000 dollars, "300 k" is kelvin.
    for (var i = w.length - 1; i > 0; i--) {
      final n = parseSpokenNumber(w.sublist(0, i));
      if (n == null) continue;
      for (final r in _phrases[w.sublist(i).join(' ')] ?? const <_Ref>[]) {
        out.add((amount: n, unit: r));
      }
      // "5 feet 10 inches", totalled in the smaller unit so it stays exact.
      for (var j = i + 1; j < w.length - 1; j++) {
        final first = _phrases[w.sublist(i, j).join(' ')];
        if (first == null) continue;
        for (final rest in _quantities(w.sublist(j))) {
          final d = rest.unit.dimension;
          if (d != 'length' && d != 'weight') continue;
          for (final r in first.where((r) => r.dimension == d)) {
            final big = _units.unit(d, r.unit);
            final small = _units.unit(d, rest.unit.unit);
            // Feet and inches go together; inches and centimetres do not.
            if (big.group != small.group ||
                big.factor <= small.factor ||
                n.isNegative) {
              continue;
            }
            out.add((
              amount: _units.convert(n, big, small) + rest.amount,
              unit: rest.unit,
            ));
          }
        }
      }
    }
    return out;
  }
}

/// Lower-case words and numbers, with symbols such as ₹ and ² spelled out.
List<String> spokenTokens(String raw) {
  var s = raw
      .toLowerCase()
      .replaceAll(RegExp('[’′]'), "'")
      .replaceAll(RegExp('[“”″]'), '"')
      .replaceAll('−', '-')
      .replaceAll('²', '2')
      .replaceAll('³', '3')
      .replaceAll('½', ' 1/2')
      .replaceAll('°', ' ')
      .replaceAll("what's", 'whats')
      .replaceAllMapped(RegExp(r'(\d),(?=\d)'), (m) => m[1]!)
      // 5'10" is feet and inches.
      .replaceAllMapped(
        RegExp(
          r"(\d+)\s*'\s*(\d+(?:\.\d+)?)\s*(?:''|"
          '"'
          r')?',
        ),
        (m) => '${m[1]} feet ${m[2]} inches',
      )
      .replaceAll(RegExp(r'[?!,;:]|\.(?!\d)'), ' ')
      .replaceAll('=', ' = ')
      .replaceAllMapped(RegExp(r'([a-z0-9])-(?=[a-z])'), (m) => '${m[1]} ')
      .replaceAllMapped(RegExp(r'''(\d)([a-z"'])'''), (m) {
        // Keeps m2 and ft3 whole, splits 5km.
        return '${m[1]} ${m[2]}';
      });
  s = s.replaceAll(RegExp(r'\brs\.?\s*(?=\d)'), '₹');
  // "$2 million" is said "2 million dollars".
  s = s.replaceAllMapped(
    RegExp(
      r'([$₹€£¥])\s*(\d+(?:\.\d+)?(?:\s*(?:hundred|thousand|lakhs?|crores?|'
      r'million|billion|k)\b)*)',
    ),
    (m) => '${m[2]} ${currencySymbols[m[1]]} ',
  );
  for (final e in currencySymbols.entries) {
    s = s.replaceAll(e.key, ' ${e.value} ');
  }
  return s.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
}

const Map<String, int> smallNumbers = {
  'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, //
  'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11,
  'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
  'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
};

const Map<String, int> tensNumbers = {
  'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, //
  'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
};

const Map<String, int> bigNumbers = {
  'thousand': 1000, 'k': 1000, 'lakh': 100000, 'lakhs': 100000, //
  'lac': 100000, 'lacs': 100000, 'million': 1000000, 'crore': 10000000,
  'crores': 10000000, 'billion': 1000000000,
};

final _digits = RegExp(r'^\d*\.?\d+$');
final _fraction = RegExp(r'^(\d{1,6})/(\d{1,6})$');

/// Reads "two and a half lakh", "3 crore 20 lakh", "one point five", "1/2".
/// Null unless every word belongs to one sensible number.
Dec? parseSpokenNumber(List<String> words) {
  var w = [...words];
  if (w.isEmpty) return null;
  var negative = false;
  if (w.first == 'minus' || w.first == 'negative' || w.first == '-') {
    negative = true;
    w = w.sublist(1);
  } else if (w.first.startsWith('-') && w.first.length > 1) {
    negative = true;
    w[0] = w.first.substring(1);
  }
  final v = _positive(w);
  return v == null || !negative ? v : -v;
}

Dec? _positive(List<String> w) {
  if (w.isEmpty) return null;
  var total = Dec.zero;
  Dec? group; // The part before the next lakh, thousand and so on.
  var lastScale = Dec.parse('1e30');
  var room = 1000; // Next word must be smaller: "twenty five", not "five six".
  var i = 0;
  bool at(List<String> phrase) {
    if (i + phrase.length > w.length) return false;
    for (var j = 0; j < phrase.length; j++) {
      if (w[i + j] != phrase[j]) return false;
    }
    return true;
  }

  while (i < w.length) {
    final t = w[i];
    final small = smallNumbers[t] ?? tensNumbers[t];
    if (at(['and', 'a', 'half']) || at(['and', 'half'])) {
      if (group == null || room == -1) return null;
      group += '0.5'.dec;
      room = -1;
      i += w[i + 1] == 'a' ? 3 : 2;
    } else if (at(['and', 'a', 'quarter'])) {
      if (group == null || room == -1) return null;
      group += '0.25'.dec;
      room = -1;
      i += 3;
    } else if (t == 'and') {
      if (group == null && total.isZero || i == w.length - 1) return null;
      i++;
    } else if (t == 'half' || t == 'quarter') {
      if (group != null) return null;
      group = t == 'half' ? '0.5'.dec : '0.25'.dec;
      room = -1;
      i++;
      if (i < w.length && (w[i] == 'a' || w[i] == 'an')) i++;
    } else if (t == 'a' || t == 'an') {
      if (group != null) return null;
      group = Dec.one;
      room = -1;
      i++;
      if (at(['half']) || at(['quarter'])) {
        group = null;
      } else if (at(['hundred'])) {
        room = 1;
      }
    } else if (small != null) {
      final fits = tensNumbers.containsKey(t)
          ? room >= 100
          : small < 10
          ? room >= 10
          : room >= 100;
      if (!fits) return null;
      group = (group ?? Dec.zero) + small.dec;
      room = tensNumbers.containsKey(t) ? 10 : 1;
      i++;
    } else if (t == 'hundred') {
      if (group == null || group >= 100.dec) return null;
      group = group * Dec.hundred;
      room = 100;
      i++;
    } else if (t == 'point') {
      var decimals = '';
      i++;
      while (i < w.length &&
          ((smallNumbers[w[i]] ?? 10) < 10 ||
              RegExp(r'^\d+$').hasMatch(w[i]))) {
        decimals += '${smallNumbers[w[i]] ?? w[i]}';
        i++;
      }
      if (decimals.isEmpty || room == -1) return null;
      group = (group ?? Dec.zero) + '0.$decimals'.dec;
      room = -1;
    } else if (bigNumbers[t] case final int scale) {
      final s = scale.dec;
      if (group == null || s >= lastScale) return null;
      total += group * s;
      group = null;
      lastScale = s;
      room = 1000;
      i++;
    } else if (_digits.hasMatch(t)) {
      if (group != null) return null;
      group = Dec.tryParse(t);
      if (group == null) return null;
      room = 1;
      i++;
    } else if (_fraction.firstMatch(t) case final RegExpMatch m) {
      if (m[2]!.dec.isZero || room == -1) return null;
      group = (group ?? Dec.zero) + m[1]!.dec / m[2]!.dec;
      room = -1;
      i++;
    } else {
      return null;
    }
  }
  return total + (group ?? Dec.zero);
}
