import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// An app GitSwift installed from a GitHub release, so it can look for
/// updates in that repository later.
class TrackedApp {
  final String packageName;
  final String owner;
  final String repo;

  /// Release tag that was installed last through GitSwift.
  final String tag;
  final String label;

  const TrackedApp({
    required this.packageName,
    required this.owner,
    required this.repo,
    required this.tag,
    this.label = '',
  });

  String get fullName => '$owner/$repo';

  TrackedApp copyWith({String? tag, String? label}) => TrackedApp(
        packageName: packageName,
        owner: owner,
        repo: repo,
        tag: tag ?? this.tag,
        label: label ?? this.label,
      );

  Map<String, dynamic> toJson() => {
        'packageName': packageName,
        'owner': owner,
        'repo': repo,
        'tag': tag,
        'label': label,
      };

  static TrackedApp? fromJson(Object? j) {
    if (j is! Map) return null;
    final pkg = j['packageName']?.toString() ?? '';
    final owner = j['owner']?.toString() ?? '';
    final repo = j['repo']?.toString() ?? '';
    if (pkg.isEmpty || owner.isEmpty || repo.isEmpty) return null;
    return TrackedApp(
      packageName: pkg,
      owner: owner,
      repo: repo,
      tag: j['tag']?.toString() ?? '',
      label: j['label']?.toString() ?? '',
    );
  }
}

/// Encodes and decodes the stored list. Kept separate so it can be tested
/// without a file system.
class TrackedAppsCodec {
  static String encode(List<TrackedApp> apps) =>
      jsonEncode([for (final a in apps) a.toJson()]);

  /// Never throws: a damaged file reads as an empty list.
  static List<TrackedApp> decode(String source) {
    try {
      final data = jsonDecode(source);
      if (data is! List) return [];
      return [
        for (final e in data)
          if (TrackedApp.fromJson(e) case final app?) app,
      ];
    } catch (_) {
      return [];
    }
  }
}

/// Apps installed through GitSwift, kept in one JSON file on the phone.
class TrackedApps {
  final Future<File> Function() _locate;

  TrackedApps({Future<File> Function()? locate})
      : _locate = locate ?? _defaultFile;

  static Future<File> _defaultFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/tracked_apps.json');
  }

  Future<List<TrackedApp>> load() async {
    try {
      final file = await _locate();
      if (!await file.exists()) return [];
      return TrackedAppsCodec.decode(await file.readAsString());
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(List<TrackedApp> apps) async {
    final file = await _locate();
    await file.parent.create(recursive: true);
    await file.writeAsString(TrackedAppsCodec.encode(apps));
  }

  /// Adds the app, or updates the entry with the same package name.
  Future<void> track(TrackedApp app) async {
    final apps = await load();
    final i = apps.indexWhere((a) => a.packageName == app.packageName);
    if (i == -1) {
      apps.add(app);
    } else {
      apps[i] = app;
    }
    await _save(apps);
  }

  Future<void> untrack(String packageName) async {
    final apps = await load();
    apps.removeWhere((a) => a.packageName == packageName);
    await _save(apps);
  }
}
