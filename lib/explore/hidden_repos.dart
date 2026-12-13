import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Repositories the user hid from Explore, kept in one JSON file.
class HiddenRepos {
  final Future<File> Function() _locate;

  HiddenRepos({Future<File> Function()? locate})
      : _locate = locate ?? _defaultFile;

  static Future<File> _defaultFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/hidden_repos.json');
  }

  static String key(String fullName) => fullName.toLowerCase();

  static Set<String> decode(String source) {
    try {
      final data = jsonDecode(source);
      if (data is! List) return {};
      return {for (final e in data) if (e is String) key(e)};
    } catch (_) {
      return {};
    }
  }

  Future<Set<String>> load() async {
    try {
      final file = await _locate();
      if (!await file.exists()) return {};
      return decode(await file.readAsString());
    } catch (_) {
      return {};
    }
  }

  Future<void> save(Set<String> names) async {
    final file = await _locate();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(names.toList()..sort()));
  }
}
