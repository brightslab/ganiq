/// App-wide services, created once in main and read through [AppScope].
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/converters/catalog.dart';
import '../core/converters/unit.dart';
import '../core/format/number_formatter.dart';
import '../core/registry/calculator_registry.dart';
import '../data/platform/native_bridge.dart';
import '../data/repositories/custom_unit_repository.dart';
import '../data/repositories/fund_repository.dart';
import '../data/repositories/fx_repository.dart';
import '../data/repositories/history_repository.dart';
import '../data/repositories/metal_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/storage/key_value_store.dart';

class AppServices {
  AppServices({
    required KeyValueStore store,
    required this.registry,
    FxFetcher? fxFetcher,
    MetalFetcher? metalFetcher,
    FundFetcher? fundFetcher,
    DateTime Function()? clock,
    this.native = const NativeBridge(),
  }) : units = buildUnitRegistry(),
       settings = SettingsRepository(store),
       history = HistoryRepository(store),
       favorites = FavoritesRepository(store),
       fx = FxRepository(store, fetcher: fxFetcher, clock: clock),
       metals = MetalRepository(store, fetcher: metalFetcher, clock: clock),
       funds = FundRepository(
         store,
         () async => utf8.decode(
           Uint8List.sublistView(
             await rootBundle.load('assets/data/funds.json'),
           ),
         ),
         fetcher: fundFetcher,
         clock: clock,
       ),
       now = clock ?? DateTime.now {
    customUnits = CustomUnitRepository(store, units);
  }

  final CalculatorRegistry registry;
  final UnitRegistry units;
  final SettingsRepository settings;
  final HistoryRepository history;
  final FavoritesRepository favorites;
  final FxRepository fx;
  final MetalRepository metals;

  /// Loads and updates itself when the fund screen opens.
  final FundRepository funds;
  final NativeBridge native;
  final DateTime Function() now;
  late final CustomUnitRepository customUnits;

  Future<void> load() => Future.wait([
    settings.load(),
    history.load(),
    favorites.load(),
    customUnits.load(),
    fx.load(),
    metals.load(),
  ]);

  DateTime? _lastUpdate;

  /// Brings every downloaded rate up to date. Called when the app opens or
  /// returns to the front; it asks each service only when its rates are due,
  /// and at most once every 30 minutes if a service cannot be reached.
  Future<void> updateRates() async {
    if (!settings.autoRefreshRates) return;
    final last = _lastUpdate;
    if (last != null && now().difference(last).inMinutes < 30) return;
    _lastUpdate = now();
    await Future.wait([
      if (fx.isDue) fx.refresh(),
      if (metals.isStale) metals.refresh(),
    ]);
  }

  DateTime get today {
    final n = now();
    return DateTime.utc(n.year, n.month, n.day);
  }

  Future<void> remember(
    String moduleId,
    String summary,
    Map<String, Object?> inputs,
  ) async {
    if (!settings.keepHistory) return;
    await history.add(
      HistoryEntry(
        moduleId: moduleId,
        summary: summary,
        inputs: inputs,
        at: now(),
      ),
    );
  }
}

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.services,
    required this.formatter,
    required super.child,
  });
  final AppServices services;
  final NumberFormatter formatter;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.services;

  static NumberFormatter formatterOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.formatter;

  @override
  bool updateShouldNotify(AppScope old) =>
      formatter.currencySymbol != old.formatter.currencySymbol ||
      formatter.grouping != old.formatter.grouping;
}
