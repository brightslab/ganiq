import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../core/math_engine/dec.dart';
import '../storage/key_value_store.dart';

enum FxSource { bundled, online }

/// Units of each currency per 1 US dollar.
class FxSnapshot {
  const FxSnapshot(this.rates, this.asOf, this.source);
  final Map<String, Dec> rates;
  final DateTime asOf;
  final FxSource source;
}

typedef FxFetcher = Future<String> Function();

/// Exchange rates that always work offline: a bundled snapshot, replaced by
/// the last successful download, with the user's own rates on top.
class FxRepository extends ChangeNotifier {
  FxRepository(this._store, {FxFetcher? fetcher, DateTime Function()? clock})
    : _fetch = fetcher ?? _download,
      _now = clock ?? DateTime.now;

  static const _ratesKey = 'fx_rates';
  static const _manualKey = 'fx_manual';
  static final Uri endpoint = Uri.https('open.er-api.com', '/v6/latest/USD');
  static const int _maxBytes = 256 * 1024;

  final KeyValueStore _store;
  final FxFetcher _fetch;
  final DateTime Function() _now;

  FxSnapshot _snapshot = bundledRates;
  Map<String, Dec> _manual = const {};
  bool _refreshing = false;
  String? _error;

  FxSnapshot get snapshot => _snapshot;
  bool get refreshing => _refreshing;

  /// Why the last refresh failed; cleared by the next success.
  String? get error => _error;
  Duration get age => _now().difference(_snapshot.asOf);

  /// Daily source, so rates are current for a day and a little slack.
  bool get isStale => age > const Duration(hours: 36);
  bool hasManualRate(String code) => _manual.containsKey(code);

  List<String> get codes =>
      {..._snapshot.rates.keys, ..._manual.keys}.toList()..sort();

  Dec rate(String code) =>
      _manual[code] ??
      _snapshot.rates[code] ??
      (throw CalcException('No rate for $code'));

  /// Units of [to] for one unit of [from].
  Dec cross(String from, String to) =>
      from == to ? Dec.one : rate(to) / rate(from);

  Future<void> load() async {
    final cached = await _store.read(_ratesKey);
    if (cached is Map) {
      final at = DateTime.tryParse('${cached['asOf']}');
      final rates = _parseRates(cached['rates']);
      if (at != null && rates != null && at.isAfter(bundledRates.asOf)) {
        _snapshot = FxSnapshot(rates, at, FxSource.online);
      }
    }
    final manual = await _store.read(_manualKey);
    if (manual is Map) {
      _manual = _parseMap(manual);
    }
    notifyListeners();
  }

  /// Downloads new rates. On any failure the current rates stay in use.
  Future<bool> refresh() async {
    if (_refreshing) return false;
    _refreshing = true;
    _error = null;
    notifyListeners();
    try {
      final body = await _fetch();
      final j = jsonDecode(body);
      if (j is! Map || j['result'] != 'success' || j['base_code'] != 'USD') {
        throw const FormatException('Unexpected reply');
      }
      final rates = _parseRates(j['rates']);
      final unix = j['time_last_update_unix'];
      if (rates == null || unix is! int) {
        throw const FormatException('Incomplete reply');
      }
      _snapshot = FxSnapshot(
        rates,
        DateTime.fromMillisecondsSinceEpoch(unix * 1000, isUtc: true),
        FxSource.online,
      );
      await _store.write(_ratesKey, {
        'asOf': _snapshot.asOf.toIso8601String(),
        'rates': {for (final e in rates.entries) e.key: '${e.value}'},
      });
      return true;
    } on FormatException {
      _error =
          'The rate service sent an unreadable reply. '
          'Your saved rates are still in use.';
    } on Exception {
      _error =
          "Couldn't reach the rate service. "
          'Your saved rates are still in use.';
    } finally {
      _refreshing = false;
      notifyListeners();
    }
    return false;
  }

  /// Overrides one currency; null returns to the downloaded rate.
  Future<void> setManualRate(String code, Dec? perUsd) {
    if (perUsd != null && !perUsd.isPositive) {
      throw const CalcException('The rate must be more than zero');
    }
    _manual = {
      for (final e in _manual.entries)
        if (e.key != code) e.key: e.value,
      code: ?perUsd,
    };
    notifyListeners();
    return _store.write(_manualKey, {
      for (final e in _manual.entries) e.key: '${e.value}',
    });
  }

  static Map<String, Dec> _parseMap(Map<dynamic, dynamic> raw) => {
    for (final e in raw.entries)
      if (e.key is String && RegExp(r'^[A-Z]{3}$').hasMatch(e.key as String))
        if (Dec.tryParse('${e.value}') case final Dec d when d.isPositive)
          e.key as String: d,
  };

  /// Rejects a reply missing the majors rather than half-updating the cache.
  static Map<String, Dec>? _parseRates(Object? raw) {
    if (raw is! Map) return null;
    final m = _parseMap(raw);
    const required = ['USD', 'EUR', 'INR', 'GBP', 'JPY'];
    return required.every(m.containsKey) && m['USD'] == Dec.one ? m : null;
  }

  static Future<String> _download() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      return await () async {
        final request = await client.getUrl(endpoint);
        final response = await request.close();
        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}');
        }
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response) {
          bytes.add(chunk);
          if (bytes.length > _maxBytes) {
            throw const HttpException('Reply too large');
          }
        }
        return utf8.decode(bytes.takeBytes());
      }().timeout(const Duration(seconds: 15));
    } finally {
      client.close(force: true);
    }
  }
}

/// Real rates shipped with the app, used until the first download.
/// Source: Exchange Rate API, 24 December 2026 00:02 UTC.
final FxSnapshot bundledRates = FxSnapshot(
  {for (final e in _bundled.entries) e.key: Dec.parse(e.value)},
  DateTime.utc(2026, 12, 24, 0, 2, 31),
  FxSource.bundled,
);

const Map<String, String> _bundled = {
  'USD': '1', 'EUR': '0.936496', 'GBP': '0.784152', 'INR': '92.913407', //
  'JPY': '161.81486', 'AED': '3.6725', 'AUD': '1.538821', 'BDT': '125.075927',
  'BHD': '0.376', 'BRL': '5.652547', 'CAD': '1.436984', 'CHF': '0.865858',
  'CNY': '6.711443', 'CZK': '22.916645', 'DKK': '7.001183', 'EGP': '53.897434',
  'HKD': '7.835777', 'HUF': '343.320446', 'IDR': '18433.156969',
  'ILS': '3.305524', 'KES': '130.175028', 'KRW': '1338.187166',
  'KWD': '0.311861', 'LKR': '333.240573', 'MXN': '19.933218',
  'MYR': '4.169958', 'NGN': '1398.91711', 'NOK': '9.948703',
  'NPR': '148.657286', 'NZD': '1.860891', 'OMR': '0.384497',
  'PHP': '64.242032', 'PKR': '276.593514', 'PLN': '4.151219', 'QAR': '3.64',
  'RUB': '82.55714', 'SAR': '3.75', 'SEK': '10.513272', 'SGD': '1.301187',
  'THB': '34.065076', 'TRY': '51.581751', 'TWD': '33.098555',
  'VND': '26045.30962', 'ZAR': '17.792883',
};

const Map<String, String> currencyNames = {
  'USD': 'US dollar', 'EUR': 'Euro', 'GBP': 'British pound', //
  'INR': 'Indian rupee', 'JPY': 'Japanese yen', 'AED': 'UAE dirham',
  'AUD': 'Australian dollar', 'BDT': 'Bangladeshi taka',
  'BHD': 'Bahraini dinar', 'BRL': 'Brazilian real', 'CAD': 'Canadian dollar',
  'CHF': 'Swiss franc', 'CNY': 'Chinese yuan', 'CZK': 'Czech koruna',
  'DKK': 'Danish krone', 'EGP': 'Egyptian pound', 'HKD': 'Hong Kong dollar',
  'HUF': 'Hungarian forint', 'IDR': 'Indonesian rupiah',
  'ILS': 'Israeli shekel', 'KES': 'Kenyan shilling',
  'KRW': 'South Korean won', 'KWD': 'Kuwaiti dinar',
  'LKR': 'Sri Lankan rupee', 'MXN': 'Mexican peso',
  'MYR': 'Malaysian ringgit', 'NGN': 'Nigerian naira',
  'NOK': 'Norwegian krone', 'NPR': 'Nepalese rupee',
  'NZD': 'New Zealand dollar', 'OMR': 'Omani rial',
  'PHP': 'Philippine peso', 'PKR': 'Pakistani rupee', 'PLN': 'Polish zloty',
  'QAR': 'Qatari riyal', 'RUB': 'Russian rouble', 'SAR': 'Saudi riyal',
  'SEK': 'Swedish krona', 'SGD': 'Singapore dollar', 'THB': 'Thai baht',
  'TRY': 'Turkish lira', 'TWD': 'Taiwan dollar', 'VND': 'Vietnamese dong',
  'ZAR': 'South African rand',
};
