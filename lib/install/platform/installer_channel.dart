import 'dart:typed_data';
import 'package:flutter/services.dart';
import '../domain/install_check.dart';

enum InstallOutcome {
  success,
  cancelled,
  blocked,
  conflict,
  storage,
  incompatible,
}

/// State of the Shizuku service on this phone.
enum ShizukuStatus { unavailable, needsPermission, ready }

/// Result of a silent install through Shizuku.
class ShizukuResult {
  final bool success;

  /// What Shizuku or the package manager said when it failed.
  final String message;
  const ShizukuResult(this.success, [this.message = '']);
}

class InstallerChannel {
  static const _channel = MethodChannel('dev.gitswift.app/installer');

  Future<List<String>> getSupportedAbis() async {
    final res = await _channel.invokeListMethod<String>('getSupportedAbis');
    return res ?? ['arm64-v8a'];
  }

  Future<InstallOutcome> installApk(String filePath) async {
    final res = await _channel.invokeMethod<String>(
      'installApk',
      {'path': filePath},
    );
    return InstallOutcome.values.firstWhere(
      (e) => e.name == res,
      orElse: () => InstallOutcome.cancelled,
    );
  }

  Future<String?> getSigningFingerprint(String packageName) async {
    return _channel.invokeMethod<String>(
      'getSigningFingerprint',
      {'packageName': packageName},
    );
  }

  /// Package name, version and signing key of an APK file. Null when Android
  /// cannot read the file.
  Future<ApkInfo?> getApkInfo(String filePath) async {
    final res = await _channel
        .invokeMapMethod<dynamic, dynamic>('getApkInfo', {'path': filePath});
    return res == null ? null : ApkInfo.fromMap(res);
  }

  /// The app with this package name, or null when it is not installed.
  Future<InstalledApp?> getInstalledApp(String packageName) async {
    final res = await _channel.invokeMapMethod<dynamic, dynamic>(
        'getInstalledApp', {'packageName': packageName});
    return res == null ? null : InstalledApp.fromMap(res);
  }

  /// PNG bytes of the app's launcher icon, or null.
  Future<Uint8List?> getAppIcon(String packageName) =>
      _channel.invokeMethod<Uint8List>('getAppIcon', {'packageName': packageName});

  Future<ShizukuStatus> shizukuStatus() async {
    try {
      final res = await _channel.invokeMethod<String>('shizukuStatus');
      return ShizukuStatus.values.firstWhere(
        (e) => e.name == res,
        orElse: () => ShizukuStatus.unavailable,
      );
    } catch (_) {
      return ShizukuStatus.unavailable;
    }
  }

  /// Shows Shizuku's permission prompt. True when it was granted.
  Future<bool> requestShizukuPermission() async {
    try {
      return await _channel.invokeMethod<bool>('shizukuRequestPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Installs without the system confirmation. [installer] is the package
  /// recorded as the installer, or null for the default.
  Future<ShizukuResult> shizukuInstall(String filePath,
      {String? installer}) async {
    try {
      final res = await _channel.invokeMethod<String>(
          'shizukuInstall', {'path': filePath, 'installer': installer});
      if (res == 'success') return const ShizukuResult(true);
      return ShizukuResult(
          false, (res ?? '').replaceFirst(RegExp(r'^failed:'), ''));
    } catch (e) {
      return ShizukuResult(false, e.toString());
    }
  }

  Future<void> openUnknownSourcesSettings() async {
    await _channel.invokeMethod<void>('openUnknownSourcesSettings');
  }
}
