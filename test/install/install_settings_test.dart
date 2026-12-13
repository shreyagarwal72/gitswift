import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/install/data/install_settings.dart';

void main() {
  test('defaults to the normal installer and the system installer name', () {
    const s = InstallSettings();
    expect(s.mode, InstallMode.normal);
    expect(s.installerPackage, isNull);
  });

  test('installed-by choices map to package names', () {
    const base = InstallSettings(mode: InstallMode.shizuku);
    expect(base.copyWith(installedBy: InstalledBy.playStore).installerPackage,
        'com.android.vending');
    expect(base.copyWith(installedBy: InstalledBy.fdroid).installerPackage,
        'org.fdroid.fdroid');
    expect(base.copyWith(installedBy: InstalledBy.obtainium).installerPackage,
        'dev.imranr.obtainium');
  });

  test('a custom package must be a real package name', () {
    const custom = InstallSettings(installedBy: InstalledBy.custom);
    expect(custom.copyWith(customPackage: 'com.example.store').installerPackage,
        'com.example.store');
    for (final bad in [
      '',
      'nodots',
      'a.b; rm -rf /',
      'com.example store',
      r'com.$(id)',
      '1com.example',
      'com..example',
    ]) {
      expect(InstallSettings.isValidPackage(bad), isFalse, reason: bad);
      expect(custom.copyWith(customPackage: bad).installerPackage, isNull,
          reason: bad);
    }
  });

  test('settings survive encode/decode and bad data falls back', () {
    const s = InstallSettings(
        mode: InstallMode.shizuku,
        installedBy: InstalledBy.custom,
        customPackage: 'com.example.store');
    final back = InstallSettings.decode(s.encode());
    expect(back.mode, InstallMode.shizuku);
    expect(back.installedBy, InstalledBy.custom);
    expect(back.customPackage, 'com.example.store');
    expect(InstallSettings.decode('garbage').mode, InstallMode.normal);
    expect(InstallSettings.decode('{"mode":"nope"}').mode, InstallMode.normal);
  });
}
