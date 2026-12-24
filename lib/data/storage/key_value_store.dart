/// Small offline JSON store. One file per key, inside the app's private folder.
library;

import 'dart:convert';
import 'dart:io';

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

class FileStore implements KeyValueStore {
  FileStore(this.directory);
  final Directory directory;
  static const int _maxBytes = 5 * 1024 * 1024;

  /// Writes are queued so two quick saves can never interleave.
  Future<void> _queue = Future.value();

  File _file(String key) {
    if (!RegExp(r'^[a-z_]+$').hasMatch(key)) {
      throw ArgumentError.value(key, 'key');
    }
    return File('${directory.path}${Platform.pathSeparator}$key.json');
  }

  @override
  Future<Object?> read(String key) async {
    final f = _file(key);
    try {
      if (!await f.exists() || await f.length() > _maxBytes) return null;
      return jsonDecode(await f.readAsString());
    } on FormatException {
      // Keep the damaged file for diagnosis and carry on with defaults.
      await f.rename('${f.path}.bad').catchError((Object _) => f);
      return null;
    } on FileSystemException {
      return null;
    }
  }

  /// Writes a temp file, then renames it: a crash or power cut mid-write
  /// leaves the previous version intact.
  @override
  Future<void> write(String key, Object json) {
    final text = jsonEncode(json);
    return _enqueue(() async {
      await directory.create(recursive: true);
      final f = _file(key);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(f.path);
    });
  }

  @override
  Future<void> delete(String key) => _enqueue(() async {
    final f = _file(key);
    if (await f.exists()) await f.delete();
  });

  Future<void> _enqueue(Future<void> Function() job) =>
      _queue = _queue.then((_) => job()).catchError((Object _) {
        // A full or read-only disk must not break calculating.
      });
}
