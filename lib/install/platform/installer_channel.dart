import 'package:flutter/services.dart';

enum InstallOutcome {
  success,
  cancelled,
  blocked,
  conflict,
  storage,
  incompatible,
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

  Future<void> openUnknownSourcesSettings() async {
    await _channel.invokeMethod<void>('openUnknownSourcesSettings');
  }
}
