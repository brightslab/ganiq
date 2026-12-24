import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/math_engine/dec.dart';
import '../net/http_text.dart';
import '../storage/key_value_store.dart';

/// World prices in US dollars per troy ounce.
class MetalSnapshot {
  const MetalSnapshot({
    required this.gold,
    required this.silver,
    required this.asOf,
    this.bundled = false,
  });
  final Dec gold;
  final Dec silver;
  final DateTime asOf;
  final bool bundled;
}

typedef MetalFetcher = Future<String> Function(String symbol);

/// Gold and silver prices that always work offline: built-in prices, replaced
/// by the last successful download.
class MetalRepository extends ChangeNotifier {
  MetalRepository(
    this._store, {
    MetalFetcher? fetcher,
    DateTime Function()? clock,
  }) : _fetch = fetcher ?? _download,
       _now = clock ?? DateTime.now;

  static const _key = 'metal_prices';
  static const host = 'api.gold-api.com';

  final KeyValueStore _store;
  final MetalFetcher _fetch;
  final DateTime Function() _now;

  MetalSnapshot _snapshot = bundledMetals;
  bool _refreshing = false;
  String? _error;

  MetalSnapshot get snapshot => _snapshot;
  bool get refreshing => _refreshing;
  String? get error => _error;
  Duration get age => _now().difference(_snapshot.asOf);

  /// Metals move all day, so "today" means within the last few hours.
  bool get isStale => age > const Duration(hours: 6);

  Future<void> load() async {
    final j = await _store.read(_key);
    if (j is Map) {
      final s = _checked(j['gold'], j['silver'], j['asOf']);
      if (s != null && s.asOf.isAfter(bundledMetals.asOf)) _snapshot = s;
    }
    notifyListeners();
  }

  /// Downloads new prices. On any failure the current prices stay in use.
  Future<bool> refresh() async {
    if (_refreshing) return false;
    _refreshing = true;
    _error = null;
    notifyListeners();
    try {
      final [gold, silver] = [
        for (final body in await Future.wait([_fetch('XAU'), _fetch('XAG')]))
          jsonDecode(body),
      ];
      if (gold is! Map ||
          silver is! Map ||
          gold['symbol'] != 'XAU' ||
          silver['symbol'] != 'XAG' ||
          gold['currency'] != 'USD' ||
          silver['currency'] != 'USD') {
        throw const FormatException('Unexpected reply');
      }
      final s = _checked(gold['price'], silver['price'], gold['updatedAt']);
      if (s == null) throw const FormatException('Implausible reply');
      _snapshot = s;
      await _store.write(_key, {
        'gold': '${s.gold}',
        'silver': '${s.silver}',
        'asOf': s.asOf.toIso8601String(),
      });
      return true;
    } on FormatException {
      _error =
          'The price service sent an unreadable reply. '
          'Your saved prices are still in use.';
    } on Exception {
      _error =
          "Couldn't reach the price service. "
          'Your saved prices are still in use.';
    } finally {
      _refreshing = false;
      notifyListeners();
    }
    return false;
  }

  /// Null unless both prices are believable, so a fault at the service cannot
  /// show gold at the price of silver.
  static MetalSnapshot? _checked(Object? gold, Object? silver, Object? at) {
    final g = Dec.tryParse('$gold');
    final s = Dec.tryParse('$silver');
    final when = DateTime.tryParse('$at');
    if (g == null || s == null || when == null) return null;
    if (g < 500.dec || g > 50000.dec || s < 3.dec || s > 2000.dec) return null;
    if (g < s * 5.dec) return null;
    return MetalSnapshot(gold: g, silver: s, asOf: when.toUtc());
  }

  static Future<String> _download(String symbol) =>
      httpGetText(Uri.https(host, '/price/$symbol'), maxBytes: 16 * 1024);
}

/// Real prices shipped with the app. Source: gold-api.com.
final MetalSnapshot bundledMetals = MetalSnapshot(
  gold: Dec.parse('3636.98999'),
  silver: Dec.parse('42.622002'),
  asOf: DateTime.utc(2026, 12, 24, 19, 49, 11),
  bundled: true,
);
