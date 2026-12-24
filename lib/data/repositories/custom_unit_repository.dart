import 'package:flutter/foundation.dart';

import '../../core/converters/unit.dart';
import '../../core/math_engine/dec.dart';
import '../storage/key_value_store.dart';

/// Persists edited multipliers and user-made units, and feeds them to the
/// [UnitRegistry] that every converter reads.
class CustomUnitRepository extends ChangeNotifier {
  CustomUnitRepository(this._store, this.registry);
  static const _key = 'custom_units';
  final KeyValueStore _store;
  final UnitRegistry registry;
  List<UnitOverride> _items = const [];

  List<UnitOverride> get items => _items;

  bool isOverridden(String dimensionId, String unitId) =>
      _items.any((o) => o.dimensionId == dimensionId && o.unitId == unitId);

  Future<void> load() async {
    final j = await _store.read(_key);
    if (j is! List) return;
    final known = registry.dimensions.map((d) => d.id).toSet();
    final loaded = <UnitOverride>[];
    for (final e in j) {
      if (e is! Map) continue;
      final factor = Dec.tryParse('${e['factor']}');
      if (factor == null || !factor.isPositive) continue;
      if (!known.contains(e['dimension']) || e['unit'] is! String) continue;
      loaded.add(
        UnitOverride(
          dimensionId: e['dimension'] as String,
          unitId: e['unit'] as String,
          factor: factor,
          name: e['name'] as String?,
          symbol: e['symbol'] as String?,
        ),
      );
    }
    _apply(loaded);
  }

  /// Sets a new size for a built-in regional unit or one of the user's own.
  Future<void> setFactor(String dimensionId, String unitId, Dec factor) {
    _requirePositive(factor);
    final old = _items
        .where((o) => o.dimensionId == dimensionId && o.unitId == unitId)
        .firstOrNull;
    return _replace(
      UnitOverride(
        dimensionId: dimensionId,
        unitId: unitId,
        factor: factor,
        name: old?.name,
        symbol: old?.symbol,
      ),
    );
  }

  Future<void> addUnit(
    String dimensionId,
    String name,
    String symbol,
    Dec factor,
  ) {
    _requirePositive(factor);
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 40) {
      throw const CalcException('Enter a name of up to 40 characters');
    }
    var n = 1;
    while (_items.any((o) => o.unitId == 'custom_$n')) {
      n++;
    }
    return _replace(
      UnitOverride(
        dimensionId: dimensionId,
        unitId: 'custom_$n',
        factor: factor,
        name: clean,
        symbol: symbol.trim().isEmpty ? clean : symbol.trim(),
      ),
    );
  }

  /// Deletes a custom unit, or restores a built-in unit's default size.
  Future<void> reset(String dimensionId, String unitId) => _save([
    for (final o in _items)
      if (o.dimensionId != dimensionId || o.unitId != unitId) o,
  ]);

  static void _requirePositive(Dec factor) {
    if (!factor.isPositive) {
      throw const CalcException('The size must be more than zero');
    }
  }

  Future<void> _replace(UnitOverride next) => _save([
    for (final o in _items)
      if (o.dimensionId != next.dimensionId || o.unitId != next.unitId) o,
    next,
  ]);

  Future<void> _save(List<UnitOverride> next) {
    _apply(next);
    return _store.write(_key, [
      for (final o in next)
        {
          'dimension': o.dimensionId,
          'unit': o.unitId,
          'factor': o.factor.toString(),
          if (o.name != null) 'name': o.name,
          if (o.symbol != null) 'symbol': o.symbol,
        },
    ]);
  }

  void _apply(List<UnitOverride> next) {
    _items = next;
    registry.applyOverrides(next);
    notifyListeners();
  }
}
