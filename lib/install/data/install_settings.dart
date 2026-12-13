import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Names Android can be told installed an app. Shizuku only.
const installerPresets = <String, String>{
  'Play Store': 'com.android.vending',
  'F-Droid': 'org.fdroid.fdroid',
  'Obtainium': 'dev.imranr.obtainium.app',
};

bool isValidPackageName(String name) =>
    RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$').hasMatch(name);

class InstallSettings {
  final bool useShizuku;

  /// Package name to record as the installer; null is the system default.
  final String? installer;

  const InstallSettings({this.useShizuku = false, this.installer});

  static const _storage = FlutterSecureStorage();
  static const _method = 'gitswift_install_method';
  static const _installer = 'gitswift_install_attribution';

  static Future<InstallSettings> load() async {
    final method = await _storage.read(key: _method);
    final name = await _storage.read(key: _installer);
    return InstallSettings(
      useShizuku: method == 'shizuku',
      installer: name != null && isValidPackageName(name) ? name : null,
    );
  }

  Future<void> save() async {
    await _storage.write(key: _method, value: useShizuku ? 'shizuku' : 'normal');
    await _storage.write(key: _installer, value: installer ?? '');
  }
}
