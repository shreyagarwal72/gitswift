import 'package:flutter/services.dart';

/// What Android reports about an APK file or an installed app.
class ApkInfo {
  final String package;
  final String label;
  final String versionName;
  final int versionCode;

  /// SHA-256 of the signing certificate, when Android can read it.
  final String? signer;

  const ApkInfo({
    required this.package,
    required this.label,
    required this.versionName,
    required this.versionCode,
    this.signer,
  });

  static ApkInfo? from(Map<String, dynamic>? m) => m == null
      ? null
      : ApkInfo(
          package: (m['package'] ?? '').toString(),
          label: (m['label'] ?? '').toString(),
          versionName: (m['versionName'] ?? '').toString(),
          versionCode: (m['versionCode'] as num?)?.toInt() ?? 0,
          signer: m['signer']?.toString(),
        );
}

enum ShizukuState { unavailable, denied, ready }

class ApkTools {
  static const _channel = MethodChannel('dev.gitswift.app/apk');

  Future<ApkInfo?> apkInfo(String path) async => ApkInfo.from(
      await _channel.invokeMapMethod<String, dynamic>('apkInfo', {'path': path}));

  Future<ApkInfo?> installedInfo(String package) async =>
      ApkInfo.from(await _channel.invokeMapMethod<String, dynamic>(
          'installedInfo', {'package': package}));

  Future<bool> openApp(String package) async =>
      await _channel.invokeMethod<bool>('openApp', {'package': package}) ??
      false;

  Future<ShizukuState> shizukuStatus() => _state('shizukuStatus');

  /// Shows Shizuku's permission prompt when needed.
  Future<ShizukuState> shizukuRequest() => _state('shizukuRequest');

  Future<ShizukuState> _state(String method) async {
    final name = await _channel.invokeMethod<String>(method);
    return ShizukuState.values.firstWhere((s) => s.name == name,
        orElse: () => ShizukuState.unavailable);
  }

  /// "Success", or the error from the package manager.
  Future<String> shizukuInstall(String path, String? installer) async =>
      await _channel.invokeMethod<String>(
          'shizukuInstall', {'path': path, 'installer': installer}) ??
      'Install failed';
}
