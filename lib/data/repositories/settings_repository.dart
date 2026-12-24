import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/number_formatter.dart';
import '../../core/math_engine/dec_math.dart';
import '../storage/key_value_store.dart';

const Map<String, String> currencySymbols = {
  'INR': '₹',
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'JPY': '¥',
  'AED': 'AED',
  'AUD': r'A$',
  'CAD': r'C$',
  'SGD': r'S$',
  'BDT': kIsWeb ? 'Tk' : '৳', // The web app's font has no taka sign.
  'NPR': 'Rs',
  'LKR': 'Rs',
};

class SettingsRepository extends ChangeNotifier {
  SettingsRepository(this._store);
  static const _key = 'settings';
  final KeyValueStore _store;

  ThemeMode themeMode = ThemeMode.system;
  String currencyCode = 'INR';
  DigitGrouping grouping = DigitGrouping.indian;
  bool haptics = true;
  bool reduceMotion = false;
  bool keepHistory = true;
  bool autoRefreshRates = true;
  AngleUnit angleUnit = AngleUnit.degrees;

  /// The phone's own error when lying flat, in degrees, set on the Level.
  double levelZeroX = 0;
  double levelZeroY = 0;

  NumberFormatter get formatter => NumberFormatter(
    currencySymbol: currencySymbols[currencyCode] ?? currencyCode,
    grouping: grouping,
  );

  Future<void> load() async {
    final j = await _store.read(_key);
    if (j is! Map) return;
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    bool flag(String k, bool fallback) =>
        j[k] is bool ? j[k] as bool : fallback;
    themeMode = pick(ThemeMode.values, j['theme'], themeMode);
    grouping = pick(DigitGrouping.values, j['grouping'], grouping);
    angleUnit = pick(AngleUnit.values, j['angle'], angleUnit);
    if (currencySymbols.containsKey(j['currency'])) {
      currencyCode = j['currency'] as String;
    }
    double small(String k) =>
        j[k] is num ? (j[k] as num).toDouble().clamp(-5.0, 5.0) : 0;
    levelZeroX = small('levelZeroX');
    levelZeroY = small('levelZeroY');
    haptics = flag('haptics', haptics);
    reduceMotion = flag('reduceMotion', reduceMotion);
    keepHistory = flag('keepHistory', keepHistory);
    autoRefreshRates = flag('autoRefreshRates', autoRefreshRates);
    notifyListeners();
  }

  /// Applies a change, tells the UI, and saves.
  Future<void> update(void Function(SettingsRepository s) change) {
    change(this);
    notifyListeners();
    return _store.write(_key, {
      'theme': themeMode.name,
      'grouping': grouping.name,
      'angle': angleUnit.name,
      'currency': currencyCode,
      'haptics': haptics,
      'reduceMotion': reduceMotion,
      'keepHistory': keepHistory,
      'autoRefreshRates': autoRefreshRates,
      'levelZeroX': levelZeroX,
      'levelZeroY': levelZeroY,
    });
  }
}
