import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../utils/log_and_backup.dart';

/// Local-only error log. Nothing is uploaded.
class ErrorLog {
  static const _max = 100;
  static Future<void> _queue = Future.value();

  static Future<File> _file() async => File(
      '${(await getApplicationSupportDirectory()).path}/gs_errors.log');

  static Future<List<String>> read() async {
    try {
      await _queue;
      final file = await _file();
      if (!await file.exists()) return [];
      return (await file.readAsString())
          .split('\u0000')
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static void add(Object error, [StackTrace? stack]) {
    final trace = stack?.toString().split('\n').take(8).join('\n') ?? '';
    final entry = redact(
        '${DateTime.now().toIso8601String()} $error\n$trace'.trim());
    // Writes run one at a time so entries are not lost.
    _queue = _queue.then((_) async {
      try {
        final file = await _file();
        final old = await file.exists()
            ? (await file.readAsString()).split('\u0000')
            : <String>[];
        final all = [...old.where((e) => e.isNotEmpty), entry];
        final keep = all.skip(all.length > _max ? all.length - _max : 0);
        await file.writeAsString(keep.join('\u0000'), flush: true);
      } catch (_) {
        // Logging must never cause another error.
      }
    });
  }

  static Future<void> clear() {
    return _queue = _queue.then((_) async {
      try {
        final file = await _file();
        if (await file.exists()) await file.delete();
      } catch (_) {}
    });
  }
}
