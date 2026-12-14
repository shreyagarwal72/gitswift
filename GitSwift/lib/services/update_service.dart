import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../install/data/download_manager.dart';
import '../install/domain/asset_selector.dart';
import '../install/domain/version_math.dart';
import '../install/platform/installer_channel.dart';
import 'github_service.dart';

class UpdateInfo {
  final String tag;
  final String notes;
  final String pageUrl;
  final ReleaseAsset asset;
  const UpdateInfo({
    required this.tag,
    required this.notes,
    required this.pageUrl,
    required this.asset,
  });
}

/// Checks the GitSwift GitHub Releases and installs a newer build with the
/// Android package installer. No backend is involved.
class UpdateService {
  static const owner = 'shreyagarwal72';
  static const repo = 'gitswift';
  static const _lastCheckKey = 'gitswift_update_check';
  static const _storage = FlutterSecureStorage();

  final InstallerChannel _installer;
  final DownloadManager downloads;

  UpdateService({InstallerChannel? installer, DownloadManager? downloads})
      : _installer = installer ?? InstallerChannel(),
        downloads = downloads ?? DownloadManager();

  static Future<String> installedVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  /// Newest release that is newer than this build and has an APK for this
  /// phone. Null when up to date. Throws when GitHub cannot be reached.
  Future<UpdateInfo?> check(GitHubService github) async {
    final rel = await github.fetchLatestRelease(owner, repo);
    await _storage.write(
        key: _lastCheckKey, value: DateTime.now().toIso8601String());
    if (rel == null) return null;
    if (rel['draft'] == true || rel['prerelease'] == true) return null;
    final tag = (rel['tag_name'] ?? '').toString();
    if (tag.isEmpty) return null;
    if (!VersionMath.isUpdate(await installedVersion(), tag)) return null;

    final assets = <ReleaseAsset>[
      for (final a in (rel['assets'] as List? ?? []))
        ReleaseAsset(
          id: (a['id'] ?? 0) as int,
          name: (a['name'] ?? '').toString(),
          size: (a['size'] ?? 0) as int,
          downloadUrl: (a['browser_download_url'] ?? '').toString(),
          digest: a['digest']?.toString(),
        ),
    ];
    final best = AssetSelector.selectBest(assets, await _installer.getSupportedAbis());
    if (best == null) return null;
    return UpdateInfo(
      tag: tag,
      notes: (rel['body'] ?? '').toString(),
      pageUrl: (rel['html_url'] ?? '').toString(),
      asset: best,
    );
  }

  /// Background-friendly check: at most once a day, never throws.
  Future<UpdateInfo?> checkIfDue(GitHubService github) async {
    try {
      final last = DateTime.tryParse(
          await _storage.read(key: _lastCheckKey) ?? '');
      if (last != null &&
          DateTime.now().difference(last) < const Duration(hours: 24)) {
        return null;
      }
      return await check(github);
    } catch (_) {
      return null;
    }
  }

  /// Downloads the APK, verifies its checksum and hands it to Android.
  Future<DownloadTask> download(UpdateInfo info,
      {void Function(DownloadTask)? onUpdate}) async {
    final dir = await getTemporaryDirectory();
    final folder = Directory('${dir.path}/updates');
    if (await folder.exists()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
    final task = DownloadTask(
      id: info.tag,
      url: info.asset.downloadUrl,
      savePath: '${folder.path}/gitswift-${info.tag}.apk',
      expectedDigest: info.asset.digest,
    );
    await downloads.start(task, onUpdate: onUpdate);
    return task;
  }

  Future<InstallOutcome> install(DownloadTask task) =>
      _installer.installApk(task.savePath);

  Future<void> openUnknownSourcesSettings() =>
      _installer.openUnknownSourcesSettings();
}
