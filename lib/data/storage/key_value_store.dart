/// Small offline JSON store. `FileStore` keeps one file per
/// key in the app's private folder; browsers use `BrowserStore`.
library;

import 'dart:convert';

abstract interface class KeyValueStore {
  /// Decoded JSON, or null when missing or unreadable.
  Future<Object?> read(String key);
  Future<void> write(String key, Object json);
  Future<void> delete(String key);
}

class MemoryStore implements KeyValueStore {
  final Map<String, String> data = {};
  @override
  Future<Object?> read(String key) async =>
      data[key] == null ? null : jsonDecode(data[key]!);
  @override
  Future<void> write(String key, Object json) async =>
      data[key] = jsonEncode(json);
  @override
  Future<void> delete(String key) async => data.remove(key);
}
