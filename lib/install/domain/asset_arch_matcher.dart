// Ported from komi-store (Apache-2.0): core/domain AssetArchitectureMatcher
enum ArchMatch { exact, universal, fallback, incompatible }

class AssetArchMatcher {
  static final _universalRe =
      RegExp(r'(^|[^a-z0-9])(universal|noarch|all)([^a-z0-9]|$)', caseSensitive: false);
  static final _arm64Re =
      RegExp(r'(^|[^a-z0-9])(arm64|aarch64|arm64-v8a)([^a-z0-9]|$)', caseSensitive: false);
  static final _arm32Re =
      RegExp(r'(^|[^a-z0-9])(arm|armeabi|armeabi-v7a|armv7)([^a-z0-9]|$)', caseSensitive: false);
  static final _x8664Re =
      RegExp(r'(^|[^a-z0-9])(x86_64|x64|amd64)([^a-z0-9]|$)', caseSensitive: false);
  static final _x86Re =
      RegExp(r'(^|[^a-z0-9])(x86|i386|i686)([^a-z0-9]|$)', caseSensitive: false);
  static final _foreignRe =
      RegExp(r'(^|[^a-z0-9])(riscv|riscv64|ppc|ppc64|s390x|mips|loong|loongarch64)([^a-z0-9]|$)', caseSensitive: false);

  /// Returns the normalized ABI token detected in [assetName], or null if universal/unknown.
  static String? detectAbi(String assetName) {
    if (_foreignRe.hasMatch(assetName)) return 'foreign';
    if (_universalRe.hasMatch(assetName)) return null;
    if (_arm64Re.hasMatch(assetName)) return 'arm64-v8a';
    if (_x8664Re.hasMatch(assetName)) return 'x86_64';
    if (_arm32Re.hasMatch(assetName)) return 'armeabi-v7a';
    if (_x86Re.hasMatch(assetName)) return 'x86';
    return null;
  }

  static ArchMatch match(String assetName, List<String> supportedAbis) {
    final abi = detectAbi(assetName);
    if (abi == 'foreign') return ArchMatch.incompatible;
    if (abi == null) return ArchMatch.universal;
    if (supportedAbis.isEmpty) return ArchMatch.universal;
    if (supportedAbis.first == abi) return ArchMatch.exact;
    if (supportedAbis.contains(abi)) return ArchMatch.fallback;
    return ArchMatch.incompatible;
  }

  static int rank(ArchMatch m) => switch (m) {
        ArchMatch.exact => 3,
        ArchMatch.universal => 2,
        ArchMatch.fallback => 1,
        ArchMatch.incompatible => 0,
      };
}
