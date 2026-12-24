import 'package:flutter/foundation.dart';

import '../storage/key_value_store.dart';

class HistoryEntry {
  const HistoryEntry({
    required this.moduleId,
    required this.summary,
    required this.inputs,
    required this.at,
  });
  final String moduleId;
  final String summary;
  final Map<String, Object?> inputs;
  final DateTime at;

  Map<String, Object> toJson() => {
    'module': moduleId,
    'summary': summary,
    'inputs': inputs,
    'at': at.toIso8601String(),
  };

  static HistoryEntry? fromJson(Object? j) {
    if (j is! Map) return null;
    final at = DateTime.tryParse('${j['at']}');
    if (at == null ||
        j['module'] is! String ||
        j['summary'] is! String ||
        j['inputs'] is! Map) {
      return null;
    }
    return HistoryEntry(
      moduleId: j['module'] as String,
      summary: j['summary'] as String,
      inputs: (j['inputs'] as Map).map((k, v) => MapEntry('$k', v)),
      at: at,
    );
  }
}

class HistoryRepository extends ChangeNotifier {
  HistoryRepository(this._store);
  static const _key = 'history';
  static const maxEntries = 200;
  final KeyValueStore _store;
  List<HistoryEntry> _entries = const [];

  /// Newest first.
  List<HistoryEntry> get entries => _entries;

  Future<void> load() async {
    final j = await _store.read(_key);
    if (j is List) {
      _entries = [for (final e in j) ?HistoryEntry.fromJson(e)];
      notifyListeners();
    }
  }

  Future<void> add(HistoryEntry e) {
    final last = _entries.firstOrNull;
    if (last?.moduleId == e.moduleId && last?.summary == e.summary) {
      return Future.value(); // pressing "=" or Save twice
    }
    return _set([e, ..._entries.take(maxEntries - 1)]);
  }

  Future<void> remove(HistoryEntry e) => _set([
    for (final x in _entries)
      if (!identical(x, e)) x,
  ]);

  Future<void> clear() => _set(const []);

  Future<void> restore(List<HistoryEntry> entries) => _set(entries);

  Future<void> _set(List<HistoryEntry> next) {
    _entries = next;
    notifyListeners();
    return _store.write(_key, [for (final e in next) e.toJson()]);
  }
}

class FavoritesRepository extends ChangeNotifier {
  FavoritesRepository(this._store);
  static const _key = 'favorites';
  final KeyValueStore _store;
  List<String> _ids = const ['standard', 'home_loan', 'sip', 'currency'];

  List<String> get ids => _ids;
  bool contains(String id) => _ids.contains(id);

  Future<void> load() async {
    final j = await _store.read(_key);
    if (j is List) {
      _ids = j.whereType<String>().toSet().toList();
      notifyListeners();
    }
  }

  Future<void> toggle(String id) {
    _ids = contains(id) ? [..._ids.where((x) => x != id)] : [..._ids, id];
    notifyListeners();
    return _store.write(_key, _ids);
  }
}
