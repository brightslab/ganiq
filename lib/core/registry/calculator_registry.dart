/// Central catalogue of calculators. Dashboard, search, navigation, history
/// and favourites all read from here, so registering a module is enough to
/// make it appear everywhere.
library;

import 'calculator_module.dart';

class CalculatorRegistry {
  CalculatorRegistry([Iterable<CalculatorModule> modules = const []]) {
    registerAll(modules);
  }

  final Map<String, CalculatorModule> _modules = {};
  static final RegExp _validId = RegExp(r'^[a-z][a-z0-9_]*$');

  /// Fails fast on mistakes, so a bad module is caught by the first test run.
  void register(CalculatorModule m) {
    if (!_validId.hasMatch(m.id)) {
      throw ArgumentError('Module id "${m.id}" must be lower_snake_case');
    }
    if (_modules.containsKey(m.id)) {
      throw StateError('Duplicate calculator id "${m.id}"');
    }
    final ids = m.inputs?.map((i) => i.id).toList() ?? const [];
    if (ids.toSet().length != ids.length) {
      throw StateError('Duplicate input id in "${m.id}"');
    }
    _modules[m.id] = m;
  }

  void registerAll(Iterable<CalculatorModule> modules) =>
      modules.forEach(register);

  Iterable<CalculatorModule> get all => _modules.values;

  /// Null when a saved id belongs to a module that has been removed.
  CalculatorModule? find(String id) => _modules[id];

  List<CalculatorModule> inCategory(CalcCategory c) => [
    for (final m in all)
      if (m.category == c) m,
  ];

  List<CalculatorModule> search(String query) {
    final q = query.trim();
    if (q.isEmpty) return all.toList();
    final hits = [
      for (final m in all)
        if (m.matches(q)) m,
    ];
    final lower = q.toLowerCase();
    int rank(CalculatorModule m) =>
        m.title.toLowerCase().contains(lower) ? 0 : 1;
    return [
      ...hits.where((m) => rank(m) == 0),
      ...hits.where((m) => rank(m) == 1),
    ];
  }
}
