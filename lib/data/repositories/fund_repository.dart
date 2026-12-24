import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/math_engine/funds.dart';
import '../net/http_text.dart';
import '../storage/key_value_store.dart';

typedef FundFetcher = Future<String> Function(Uri uri);

/// Prices of established Indian mutual funds: ten years of month ends shipped
/// with the app, plus daily prices from the Association of Mutual Funds in
/// India. Loaded only when a screen needs it, to keep the app quick to open.
class FundRepository extends ChangeNotifier {
  FundRepository(
    this._store,
    this._bundle, {
    FundFetcher? fetcher,
    DateTime Function()? clock,
  }) : _fetch = fetcher ?? _download,
       _now = clock ?? DateTime.now;

  static const _key = 'fund_prices';
  static const host = 'portal.amfiindia.com';
  static final latestPrices = Uri.https(host, '/spages/NAVAll.txt');
  static Uri pricesOn(DateTime day) {
    final d =
        '${day.day.toString().padLeft(2, '0')}-${_names[day.month - 1]}-${day.year}';
    return Uri.https(host, '/DownloadNAVHistoryReport_Po.aspx', {
      'frmdt': d,
      'todt': d,
    });
  }

  static const _names = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  final KeyValueStore _store;
  final Future<String> Function() _bundle;
  final FundFetcher _fetch;
  final DateTime Function() _now;

  List<FundPrices> _funds = const [];
  List<DateTime> _months = const [];
  Future<void>? _loading;
  bool _updated = false;
  bool _refreshing = false;
  String? _error;

  /// Month ends and latest prices downloaded since the app was built.
  final Map<String, Map<int, double>> _extraMonths = {};

  List<FundPrices> get funds => _funds;
  List<DateTime> get months => _months;
  bool get isLoaded => _funds.isNotEmpty;
  bool get isBundled => !_updated;
  bool get refreshing => _refreshing;
  String? get error => _error;

  DateTime get asOf => _funds.fold(
    DateTime.utc(2000),
    (d, f) => f.latestOn.isAfter(d) ? f.latestOn : d,
  );

  /// A price is published each working evening, so after a weekend or holiday
  /// an older date is still the newest there is.
  bool get isStale => _now().difference(asOf) > const Duration(hours: 40);

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final j = jsonDecode(await _bundle()) as Map<String, dynamic>;
    _months = [
      for (final d in j['months'] as List) DateTime.parse('${d}T00:00:00Z'),
    ];
    _funds = [
      for (final f in j['funds'] as List)
        FundPrices(
          code: f['id'] as int,
          name: f['n'] as String,
          category: f['c'] as String,
          monthEnds: [for (final n in f['nav'] as List) (n as num).toDouble()],
          latest: (f['last'] as num).toDouble(),
          latestOn: DateTime.parse('${f['on']}T00:00:00Z'),
        ),
    ];
    try {
      _restore(await _store.read(_key));
    } on Object {
      _extraMonths.clear(); // A damaged file only loses the saved download.
    }
    notifyListeners();
  }

  void _restore(Object? saved) {
    if (saved is! Map) return;
    Map<int, double> prices(Object? m) => {
      for (final e in (m! as Map).entries)
        int.parse('${e.key}'): (e.value as num).toDouble(),
    };
    final on = DateTime.parse(saved['on'] as String);
    if (!on.isAfter(asOf)) return;
    final extra = {
      for (final e in (saved['months'] as Map).entries)
        e.key as String: prices(e.value),
    };
    _apply(on, prices(saved['latest']), extra);
  }

  void _apply(
    DateTime on,
    Map<int, double> latest,
    Map<String, Map<int, double>> extra,
  ) {
    final days = extra.keys.toList()..sort();
    final next = <FundPrices>[];
    for (final f in _funds) {
      final now = latest[f.code];
      final added = [for (final d in days) extra[d]![f.code]];
      // A fund that has closed or skipped a month end leaves the comparison.
      if (now == null || added.contains(null)) continue;
      next.add(
        FundPrices(
          code: f.code,
          name: f.name,
          category: f.category,
          monthEnds: [...f.monthEnds, ...added.cast<double>()],
          latest: now,
          latestOn: on,
        ),
      );
    }
    if (next.length < _funds.length ~/ 2) {
      throw const FormatException('Too few funds');
    }
    _funds = next;
    _months = [
      ..._months,
      for (final d in days) DateTime.parse('${d}T00:00:00Z'),
    ];
    _extraMonths.addAll(extra);
    _updated = true;
  }

  Future<bool> refresh() async {
    if (_refreshing) return false;
    _refreshing = true;
    _error = null;
    notifyListeners();
    try {
      await load();
      final (on, latest) = _parse(await _fetch(latestPrices));
      if (on.isBefore(asOf)) throw const FormatException('Old prices');
      final extra = <String, Map<int, double>>{};
      var month = DateTime.utc(_months.last.year, _months.last.month + 2, 0);
      while (month.isBefore(DateTime.utc(on.year, on.month))) {
        final (day, prices) = await _monthEnd(month);
        extra[day.toIso8601String().substring(0, 10)] = prices;
        month = DateTime.utc(month.year, month.month + 2, 0);
      }
      _apply(on, latest, extra);
      Map<String, double> plain(Map<int, double> m) => {
        for (final e in m.entries) '${e.key}': e.value,
      };
      await _store.write(_key, {
        'on': on.toIso8601String(),
        'latest': plain(latest),
        'months': {for (final e in _extraMonths.entries) e.key: plain(e.value)},
      });
      return true;
    } on FormatException {
      _error =
          'The fund price service sent an unreadable reply. '
          'Your saved prices are still in use.';
    } on Exception {
      _error =
          "Couldn't reach the fund price service. "
          'Your saved prices are still in use.';
    } finally {
      _refreshing = false;
      notifyListeners();
    }
    return false;
  }

  /// Markets may be closed on the last days of a month.
  Future<(DateTime, Map<int, double>)> _monthEnd(DateTime last) async {
    for (var back = 0; back < 6; back++) {
      final day = last.subtract(Duration(days: back));
      if (day.weekday > DateTime.friday) continue;
      final text = await _fetch(pricesOn(day));
      try {
        return _parse(text);
      } on FormatException {
        continue; // A holiday: no prices that day.
      }
    }
    throw const FormatException('No month-end prices');
  }

  /// Both files are semicolon tables whose header names the columns.
  /// Only believable prices of the funds shown here are kept.
  (DateTime, Map<int, double>) _parse(String text) {
    final before = {for (final f in _funds) f.code: f.latest};
    final prices = <int, double>{};
    final days = <DateTime, int>{};
    var price = -1;
    var date = -1;
    for (final line in const LineSplitter().convert(text)) {
      final p = line.trim().split(';');
      if (p.length < 6) continue;
      if (price < 0) {
        price = p.indexOf('Net Asset Value');
        date = p.indexOf('Date');
        if (price < 0 || date < 0) throw const FormatException('Header');
        continue;
      }
      final code = int.tryParse(p.first);
      final old = before[code];
      if (code == null || old == null || p.length <= date) continue;
      final value = double.tryParse(p[price]);
      final d = p[date].split('-');
      final month = d.length == 3 ? _names.indexOf(d[1]) + 1 : 0;
      if (value == null || month == 0) continue;
      if (!(value > old / 4 && value < old * 4)) continue;
      prices[code] = value;
      final day = DateTime.utc(int.parse(d[2]), month, int.parse(d[0]));
      days[day] = (days[day] ?? 0) + 1;
    }
    if (_funds.isEmpty || prices.length < _funds.length ~/ 2) {
      throw const FormatException('Too few prices');
    }
    final common = days.entries.reduce((a, b) => b.value > a.value ? b : a);
    return (common.key, prices);
  }

  static Future<String> _download(Uri uri) =>
      httpGetText(uri, maxBytes: 6 * 1024 * 1024);
}
