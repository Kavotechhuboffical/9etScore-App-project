import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Keeps the last feed answers on the phone, so a screen can show something
/// the moment it opens while fresh data loads in the background.
class DiskCache {
  Directory? _dir;

  Future<Directory?> _folder() async {
    if (_dir != null) return _dir;
    try {
      final base = await getApplicationSupportDirectory();
      final d = Directory('${base.path}/api_cache');
      if (!await d.exists()) await d.create(recursive: true);
      _dir = d;
    } catch (_) {
      _dir = null;
    }
    return _dir;
  }

  static String _name(String key) {
    var h = 5381;
    for (final c in key.codeUnits) {
      h = ((h * 33) ^ c) & 0x7fffffff;
    }
    return '${h.toRadixString(16)}_${key.length}.json';
  }

  Future<String?> read(String key) async {
    try {
      final d = await _folder();
      if (d == null) return null;
      final f = File('${d.path}/${_name(key)}');
      if (!await f.exists()) return null;
      return await f.readAsString();
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String key, String body) async {
    try {
      final d = await _folder();
      if (d == null) return;
      await File('${d.path}/${_name(key)}').writeAsString(body);
    } catch (_) {
      // Caching is a bonus, never an error.
    }
  }

  /// Removes every saved answer.
  Future<void> clear() async {
    try {
      final d = await _folder();
      if (d == null) return;
      await for (final e in d.list()) {
        if (e is File) await e.delete();
      }
    } catch (_) {}
  }

  /// Removes old files so the cache stays small.
  Future<void> prune(
      {Duration maxAge = const Duration(days: 3), int maxFiles = 80}) async {
    try {
      final d = await _folder();
      if (d == null) return;
      final now = DateTime.now();
      final files = <File>[];
      await for (final e in d.list()) {
        if (e is File) files.add(e);
      }
      final aged = <MapEntry<File, DateTime>>[];
      for (final f in files) {
        final at = await f.lastModified();
        if (now.difference(at) > maxAge) {
          await f.delete();
        } else {
          aged.add(MapEntry(f, at));
        }
      }
      if (aged.length > maxFiles) {
        aged.sort((a, b) => a.value.compareTo(b.value));
        for (final e in aged.take(aged.length - maxFiles)) {
          await e.key.delete();
        }
      }
    } catch (_) {}
  }
}
