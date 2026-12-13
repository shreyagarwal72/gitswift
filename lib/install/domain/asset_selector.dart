// Ported from komi-store (Apache-2.0): core/domain AssetSelector
import 'asset_arch_matcher.dart';

class ReleaseAsset {
  final int id;
  final String name;
  final int size;
  final String downloadUrl;
  final String? digest;

  const ReleaseAsset({
    required this.id,
    required this.name,
    required this.size,
    required this.downloadUrl,
    this.digest,
  });

  /// One entry of the `assets` list GitHub returns for a release.
  factory ReleaseAsset.fromJson(Map<dynamic, dynamic> a) => ReleaseAsset(
        id: (a['id'] as num? ?? 0).toInt(),
        name: (a['name'] ?? '').toString(),
        size: (a['size'] as num? ?? 0).toInt(),
        downloadUrl: (a['browser_download_url'] ?? '').toString(),
        digest: a['digest']?.toString(),
      );

  static List<ReleaseAsset> listFrom(Object? raw) => [
        if (raw is List)
          for (final a in raw)
            if (a is Map) ReleaseAsset.fromJson(a),
      ];
}

class AssetSelector {
  static bool isInstallableApk(String name) =>
      name.toLowerCase().endsWith('.apk');

  static int _flavorRank(String name) {
    final n = name.toLowerCase();
    if (n.contains('debug')) return 0;
    if (n.contains('nightly') || n.contains('canary') || n.contains('snapshot')) {
      return 1;
    }
    if (n.contains('rc') || n.contains('beta') || n.contains('alpha') || n.contains('pre')) {
      return 2;
    }
    return 3; // stable
  }

  static int _formFactorRank(String name) {
    final n = name.toLowerCase();
    if (n.contains('leanback') || n.contains('android-tv') || n.contains('_tv')) {
      return 0;
    }
    return 1;
  }

  static ReleaseAsset? selectBest(
    List<ReleaseAsset> assets,
    List<String> supportedAbis,
  ) {
    final apks = assets.where((a) {
      if (!isInstallableApk(a.name)) return false;
      return AssetArchMatcher.match(a.name, supportedAbis) !=
          ArchMatch.incompatible;
    }).toList();

    if (apks.isEmpty) return null;

    apks.sort((a, b) {
      final flavorCmp = _flavorRank(b.name).compareTo(_flavorRank(a.name));
      if (flavorCmp != 0) return flavorCmp;

      final archA = AssetArchMatcher.rank(
          AssetArchMatcher.match(a.name, supportedAbis));
      final archB = AssetArchMatcher.rank(
          AssetArchMatcher.match(b.name, supportedAbis));
      if (archA != archB) return archB.compareTo(archA);

      final ffCmp =
          _formFactorRank(b.name).compareTo(_formFactorRank(a.name));
      if (ffCmp != 0) return ffCmp;

      final sizeCmp = b.size.compareTo(a.size);
      if (sizeCmp != 0) return sizeCmp;

      return a.name.compareTo(b.name);
    });

    return apks.first;
  }
}
