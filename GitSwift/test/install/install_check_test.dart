import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/install/data/tracked_apps.dart';
import 'package:gitswift/install/domain/asset_selector.dart';
import 'package:gitswift/install/domain/install_check.dart';

void main() {
  ApkInfo apk({
    String pkg = 'dev.example.app',
    String name = '2.0.0',
    int code = 20,
    String? key = 'aaaa',
  }) =>
      ApkInfo(
          packageName: pkg, versionName: name, versionCode: code, fingerprint: key);

  InstalledApp installed({
    String name = '1.0.0',
    int code = 10,
    String? key = 'aaaa',
  }) =>
      InstalledApp(
          packageName: 'dev.example.app',
          label: 'Example',
          versionName: name,
          versionCode: code,
          fingerprint: key);

  group('InstallCheck', () {
    test('a new app is a fresh install without warnings', () {
      final v = InstallCheck.evaluate(apk(), null);
      expect(v.kind, InstallKind.fresh);
      expect(v.hasWarning, isFalse);
    });

    test('a newer version signed with the same key is a clean update', () {
      final v = InstallCheck.evaluate(apk(), installed());
      expect(v.kind, InstallKind.update);
      expect(v.hasWarning, isFalse);
    });

    test('a different signing key is flagged', () {
      final v = InstallCheck.evaluate(apk(key: 'bbbb'), installed());
      expect(v.signatureMismatch, isTrue);
      expect(v.hasWarning, isTrue);
      expect(v.warnings.first, contains('different key'));
    });

    test('an older version is a downgrade with a warning', () {
      final v = InstallCheck.evaluate(apk(code: 5, name: '0.5.0'), installed());
      expect(v.kind, InstallKind.downgrade);
      expect(v.hasWarning, isTrue);
    });

    test('the same version is a reinstall', () {
      final v = InstallCheck.evaluate(
          apk(code: 10, name: '1.0.0'), installed());
      expect(v.kind, InstallKind.reinstall);
      expect(v.hasWarning, isFalse);
    });

    test('an unexpected package name is flagged', () {
      final v = InstallCheck.evaluate(apk(), installed(),
          expectedPackage: 'dev.other.app');
      expect(v.packageMismatch, isTrue);
    });

    test('an unsigned APK is flagged', () {
      final v = InstallCheck.evaluate(apk(key: null), null);
      expect(v.unsigned, isTrue);
      expect(v.hasWarning, isTrue);
    });
  });

  group('ReleaseAsset.listFrom', () {
    test('reads the GitHub asset shape and skips junk', () {
      final assets = ReleaseAsset.listFrom([
        {
          'id': 7,
          'name': 'app.apk',
          'size': 1234,
          'browser_download_url': 'https://github.com/o/r/releases/a.apk',
          'digest': 'sha256:abc',
        },
        'junk',
      ]);
      expect(assets, hasLength(1));
      expect(assets.first.id, 7);
      expect(assets.first.digest, 'sha256:abc');
      expect(ReleaseAsset.listFrom(null), isEmpty);
    });
  });

  group('TrackedAppsCodec', () {
    test('round-trips apps', () {
      const app = TrackedApp(
          packageName: 'dev.example.app',
          owner: 'o',
          repo: 'r',
          tag: 'v1.0.0',
          label: 'Example');
      final back = TrackedAppsCodec.decode(TrackedAppsCodec.encode([app]));
      expect(back, hasLength(1));
      expect(back.first.fullName, 'o/r');
      expect(back.first.tag, 'v1.0.0');
    });

    test('damaged or incomplete data reads as empty', () {
      expect(TrackedAppsCodec.decode('not json'), isEmpty);
      expect(TrackedAppsCodec.decode('{"a":1}'), isEmpty);
      expect(TrackedAppsCodec.decode('[{"owner":"o"}]'), isEmpty);
    });
  });
}
