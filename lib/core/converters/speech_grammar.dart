/// Builds the list of sentences Windows listens for (W3C SRGS). Limiting it to
/// real conversions lets recognition run offline and makes it more accurate.
library;

import 'spoken_conversion.dart';
import 'spoken_words.dart';
import 'unit.dart';

/// Replaced by the Windows runner with the recogniser's language.
const grammarLanguageSlot = '{lang}';

String buildSpeechGrammar(UnitRegistry units, Iterable<String> currencyCodes) {
  final groups = <String, Set<String>>{
    for (final d in units.dimensions)
      d.id: {
        for (final u in units.unitsOf(d.id))
          for (final w in [
            ...?unitWords[d.id]?[u.id],
            if (u.isCustom) u.name.toLowerCase(),
          ])
            ...spellings(w),
      },
    currencyDimension: {
      for (final c in currencyCodes)
        for (final w in currencyWords[c] ?? const <String>[]) ...spellings(w),
    },
  }..updateAll((_, words) => words.where(_sayable.hasMatch).toSet());
  groups.removeWhere((_, words) => words.isEmpty);

  final small = smallNumbers.keys.where((w) => w != 'zero');
  final digits = smallNumbers.entries
      .where((e) => e.value > 0 && e.value < 10)
      .map((e) => e.key);
  final scales = bigNumbers.keys.where((w) => w.length > 3);

  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<grammar version="1.0" xml:lang="$grammarLanguageSlot" '
      'root="sentence" xmlns="http://www.w3.org/2001/06/grammar">',
    )
    ..writeln(_rule('small', _oneOf(small)))
    ..writeln(_rule('digit', _oneOf(digits)))
    ..writeln(_rule('decimal', _oneOf(['zero', ...digits])))
    ..writeln(_rule('tens', _oneOf(tensNumbers.keys)))
    ..writeln(_rule('scale', _oneOf(scales)))
    ..writeln(
      _rule(
        'below100',
        _choice([_ref('small'), '${_ref('tens')}${_maybe(_ref('digit'))}']),
      ),
    )
    ..writeln(
      _rule(
        'below1000',
        _choice([
          _ref('below100'),
          '${_choice([_ref('below100'), 'a'])} hundred '
              '${_maybe('${_maybe('and')}${_ref('below100')}')}',
        ]),
      ),
    )
    ..writeln(
      _rule(
        'number',
        '${_maybe('minus')}${_choice([
          '${_ref('below1000')}${_maybe(_fractionPart)}${_maybe(_ref('scale'))}',
          '${_ref('below1000')}${_ref('scale')}${_maybe('and')}${_ref('below1000')}'
              '${_maybe('${_ref('scale')}${_maybe(_ref('below1000'))}')}',
          'zero ${_maybe(_fractionPart)}',
          'half ${_maybe(_choice(['a', 'an']))}',
        ])}',
      ),
    );

  for (final e in groups.entries) {
    final id = e.key;
    b.writeln(_rule('unit_$id', _oneOf(e.value)));
    final one = '${_ref('number')}${_ref('unit_$id')}';
    final amount = id == 'length' || id == 'weight'
        ? '$one${_maybe(one)}'
        : one;
    b.writeln(
      _rule(
        'ask_$id',
        _choice([
          '${_maybe(_choice(['convert', 'what is', 'how much is']))}'
              '$amount${_choice(['to', 'in', 'into'])}${_ref('unit_$id')}',
          'how many ${_ref('unit_$id')}'
              '${_choice(['in', 'is', 'are in', 'are there in'])}${_choice([amount, 'a ${_ref('unit_$id')}'])}',
        ]),
      ),
    );
  }
  b
    ..writeln(
      _rule(
        'sentence',
        _choice([for (final id in groups.keys) _ref('ask_$id')]),
        public: true,
      ),
    )
    ..writeln('</grammar>');
  return '$b';
}

final _sayable = RegExp(r'^[a-z]+( [a-z]+)*$');

final _fractionPart = _choice([
  'point <item repeat="1-6">${_ref('decimal')}</item>',
  'and a half',
]);

String _rule(String id, String body, {bool public = false}) =>
    '<rule id="$id"${public ? ' scope="public"' : ''}>$body</rule>';
String _ref(String id) => '<ruleref uri="#$id"/>';
String _maybe(String x) => '<item repeat="0-1">$x</item>';
String _choice(List<String> xs) =>
    '<one-of>${xs.map((x) => '<item>$x</item>').join()}</one-of>';
String _oneOf(Iterable<String> words) => _choice(words.toList());
