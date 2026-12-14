import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/install/domain/asset_arch_matcher.dart';
import 'package:gitswift/install/domain/asset_selector.dart';
import 'package:gitswift/install/domain/version_math.dart';

void main() {
  const abis = ['arm64-v8a', 'armeabi-v7a', 'x86_64'];

  test('AssetArchMatcher detects exact, universal, fallback, incompatible', () {
    expect(AssetArchMatcher.match('app-arm64-v8a-release.apk', abis),
        ArchMatch.exact);
    expect(AssetArchMatcher.match('app-universal-release.apk', abis),
        ArchMatch.universal);
    expect(AssetArchMatcher.match('app-armeabi-v7a-release.apk', abis),
        ArchMatch.fallback);
    expect(AssetArchMatcher.match('app-riscv64-release.apk', abis),
        ArchMatch.incompatible);
  });

  test('AssetSelector prefers stable exact-ABI mobile APK and ignores zip/aab', () {
    final assets = [
      const ReleaseAsset(id: 1, name: 'app.aab', size: 500, downloadUrl: 'u1'),
      const ReleaseAsset(id: 2, name: 'source.zip', size: 900, downloadUrl: 'u2'),
      const ReleaseAsset(id: 3, name: 'app-arm64-v8a-debug.apk', size: 400, downloadUrl: 'u3'),
      const ReleaseAsset(id: 4, name: 'app-universal-release.apk', size: 600, downloadUrl: 'u4'),
      const ReleaseAsset(id: 5, name: 'app-arm64-v8a-leanback.apk', size: 500, downloadUrl: 'u5'),
      const ReleaseAsset(id: 6, name: 'app-arm64-v8a-release.apk', size: 350, downloadUrl: 'u6'),
    ];
    final best = AssetSelector.selectBest(assets, abis);
    expect(best?.id, 6);
  });

  test('VersionMath compares semver, v-prefix, and pre-releases', () {
    expect(VersionMath.isUpdate('v1.2.0', '1.2.1'), isTrue);
    expect(VersionMath.isUpdate('1.2.0-beta.1', '1.2.0'), isTrue);
    expect(VersionMath.isDowngrade('2.0.0', '1.9.9'), isTrue);
  });
}
