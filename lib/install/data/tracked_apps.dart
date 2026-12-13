import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// An app installed through GitSwift, and where it came from.
class TrackedApp {
  final String package;
  final String label;
  final String owner;
  final String repo;
  final String tag;

  const TrackedApp({
    required this.package,
    required this.label,
    required this.owner,
    required this.repo,
    required this.tag,
  });

  Map<String, dynamic> toJson() => {
        'package': package,
        'label': label,
        'owner': owner,
        'repo': repo,
        'tag': tag,
      };

  static TrackedApp fromJson(Map m) => TrackedApp(
        package: '${m['package']}',
        label: '${m['label']}',
        owner: '${m['owner']}',
        repo: '${m['repo']}',
        tag: '${m['tag']}',
      );
}

class TrackedApps {
  static const _storage = FlutterSecureStorage();
  static const _key = 'gitswift_tracked_apps';

  static Future<List<TrackedApp>> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return [];
      return [
        for (final m in jsonDecode(raw) as List) TrackedApp.fromJson(m as Map)
      ];
    } catch (_) {
      return [];
    }
  }

  static Future<void> _save(List<TrackedApp> apps) => _storage.write(
      key: _key, value: jsonEncode([for (final a in apps) a.toJson()]));

  static Future<void> add(TrackedApp app) async => _save([
        app,
        ...(await load()).where((a) => a.package != app.package),
      ]);

  static Future<void> remove(String package) async =>
      _save((await load()).where((a) => a.package != package).toList());
}
