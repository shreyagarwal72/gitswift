import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

/// Small JSON cache on disk so recently opened repos, READMEs and issues
/// still load in airplane mode. Values must be JSON encodable.
class DiskCache {
  DiskCache._();
  static final DiskCache instance = DiskCache._();

  /// Oldest files are deleted once the cache grows past this.
  static const maxBytes = 30 * 1024 * 1024;

  /// Saved copies older than this are not served.
  static const maxAge = Duration(days: 7);

  Directory? _dir;

  @visibleForTesting
  set directory(Directory dir) => _dir = dir;

  /// A key of the form `scope/rest` keeps its scope in the file name, so one
  /// account's copies can be deleted without touching the others.
  static String _fileName(String key) {
    final slash = key.indexOf('/');
    final prefix = slash < 0 ? '' : '${key.substring(0, slash)}-';
    return '$prefix${_name(key)}.json';
  }

  Future<Directory> _root() async {
    final existing = _dir;
    if (existing != null) return existing;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/gs_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    return _dir = dir;
  }

  /// FNV-1a, so any key becomes a safe, fixed length file name.
  static String _name(String key) {
    var h = 0xcbf29ce484222325;
    for (final b in utf8.encode(key)) {
      h ^= b;
      h = (h * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return h.toUnsigned(64).toRadixString(16).padLeft(16, '0');
  }

  /// Stable short id for scoping keys to one account's token.
  static String scopeOf(String? token) => _name(token ?? 'anon');

  Future<void> write(String key, Object? value) async {
    try {
      final dir = await _root();
      final file = File('${dir.path}/${_fileName(key)}');
      await file.writeAsString(jsonEncode(value), flush: true);
      _trimLater();
    } catch (_) {
      // Caching is best effort and must never break a request.
    }
  }

  Future<dynamic> read(String key) async {
    try {
      final dir = await _root();
      final file = File('${dir.path}/${_fileName(key)}');
      if (!await file.exists()) return null;
      final age = DateTime.now().difference(await file.lastModified());
      if (age > maxAge) return null;
      return jsonDecode(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  bool _trimming = false;

  void _trimLater() {
    if (_trimming) return;
    _trimming = true;
    Future<void>(() async {
      try {
        final dir = await _root();
        final files = await dir
            .list()
            .where((e) => e is File)
            .cast<File>()
            .toList();
        final stats = <File, FileStat>{};
        var total = 0;
        for (final f in files) {
          final st = await f.stat();
          stats[f] = st;
          total += st.size;
        }
        if (total <= maxBytes) return;
        files.sort((a, b) => stats[a]!.modified.compareTo(stats[b]!.modified));
        for (final f in files) {
          if (total <= maxBytes * 0.8) break;
          total -= stats[f]!.size;
          await f.delete();
        }
      } catch (_) {
      } finally {
        _trimming = false;
      }
    });
  }

  Future<int> sizeBytes() async {
    try {
      final dir = await _root();
      var total = 0;
      await for (final e in dir.list()) {
        if (e is File) total += await e.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// Deletes one account's copies, and unscoped ones left by older versions.
  Future<void> clearScope(String scope) async {
    try {
      final dir = await _root();
      await for (final e in dir.list()) {
        if (e is! File) continue;
        final name = e.uri.pathSegments.last;
        if (name.startsWith('$scope-') || !name.contains('-')) {
          await e.delete();
        }
      }
    } catch (_) {}
  }

  Future<void> clear() async {
    try {
      final dir = await _root();
      await for (final e in dir.list()) {
        if (e is File) await e.delete();
      }
    } catch (_) {}
  }
}
