/// Unit model: every unit converts through its dimension's canonical base.
library;

import '../math_engine/dec.dart';

/// Exact when the factor is a decimal; [divisor] keeps ratios such as
/// 1 km/h = 1/3.6 m/s exact until the final division.
class Unit {
  const Unit({
    required this.id,
    required this.name,
    required this.symbol,
    required this.factor,
    this.divisor,
    this.offset,
    this.reciprocal = false,
    this.group = 'Common',
    this.editable = false,
    this.isCustom = false,
    this.note,
  });

  final String id;
  final String name;
  final String symbol;

  /// base = (value + offset) × factor ÷ divisor.
  final Dec factor;
  final Dec? divisor;
  final Dec? offset;

  /// For pace-like units (min/km): base = factor ÷ value.
  final bool reciprocal;
  final String group;

  /// Regional units vary by district, so the user may override the factor.
  final bool editable;
  final bool isCustom;
  final String? note;

  Dec toBase(Dec v) {
    if (reciprocal) return factor / v;
    final r = (offset == null ? v : v + offset!) * factor;
    return divisor == null ? r : r / divisor!;
  }

  Dec fromBase(Dec b) {
    if (reciprocal) return factor / b;
    final r = (divisor == null ? b : b * divisor!) / factor;
    return offset == null ? r : r - offset!;
  }

  Unit withFactor(Dec f) => Unit(
    id: id,
    name: name,
    symbol: symbol,
    factor: f,
    group: group,
    editable: editable,
    isCustom: isCustom,
    note: note,
  );
}

class UnitDimension {
  const UnitDimension({
    required this.id,
    required this.name,
    required this.baseSymbol,
    required this.units,
    required this.defaultFrom,
    required this.defaultTo,
    this.allowsNegative = false,
    this.allowsCustomUnits = true,
  });

  final String id;
  final String name;
  final String baseSymbol;
  final List<Unit> units;
  final String defaultFrom;
  final String defaultTo;
  final bool allowsNegative;
  final bool allowsCustomUnits;
}

/// A user's change to the catalogue, persisted by `CustomUnitRepository`.
class UnitOverride {
  const UnitOverride({
    required this.dimensionId,
    required this.unitId,
    required this.factor,
    this.name,
    this.symbol,
  });

  final String dimensionId;
  final String unitId;
  final Dec factor;

  /// Set only for units the user created.
  final String? name;
  final String? symbol;
  bool get isNewUnit => name != null;
}

/// Built-in dimensions plus the user's overrides and custom units.
class UnitRegistry {
  UnitRegistry(Iterable<UnitDimension> dimensions) {
    for (final d in dimensions) {
      register(d);
    }
  }

  final Map<String, UnitDimension> _dimensions = {};
  List<UnitOverride> _overrides = const [];

  void register(UnitDimension d) {
    if (_dimensions.containsKey(d.id)) {
      throw StateError('Duplicate unit dimension "${d.id}"');
    }
    if (d.units.map((u) => u.id).toSet().length != d.units.length) {
      throw StateError('Duplicate unit id in "${d.id}"');
    }
    _dimensions[d.id] = d;
  }

  void applyOverrides(List<UnitOverride> overrides) => _overrides = overrides;

  Iterable<UnitDimension> get dimensions => _dimensions.values;

  UnitDimension dimension(String id) =>
      _dimensions[id] ?? (throw StateError('Unknown unit dimension "$id"'));

  List<Unit> unitsOf(String dimensionId) {
    final mine = _overrides.where((o) => o.dimensionId == dimensionId);
    return [
      for (final u in dimension(dimensionId).units)
        mine
                .where((o) => !o.isNewUnit && o.unitId == u.id && u.editable)
                .map((o) => u.withFactor(o.factor))
                .firstOrNull ??
            u,
      for (final o in mine.where((o) => o.isNewUnit))
        Unit(
          id: o.unitId,
          name: o.name!,
          symbol: o.symbol ?? o.name!,
          factor: o.factor,
          group: 'My units',
          editable: true,
          isCustom: true,
        ),
    ];
  }

  Unit unit(String dimensionId, String unitId) =>
      unitsOf(dimensionId).firstWhere(
        (u) => u.id == unitId,
        orElse: () => throw CalcException('Unit "$unitId" no longer exists'),
      );

  Dec convert(Dec value, Unit from, Unit to) =>
      from.id == to.id ? value : to.fromBase(from.toBase(value));
}
