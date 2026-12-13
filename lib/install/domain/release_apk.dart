import 'asset_selector.dart';

/// The files of a GitHub release, in the form [AssetSelector] reads.
List<ReleaseAsset> releaseAssets(Map<String, dynamic> release) => [
      for (final a in (release['assets'] as List? ?? const []))
        ReleaseAsset(
          id: (a['id'] ?? 0) as int,
          name: (a['name'] ?? '').toString(),
          size: (a['size'] ?? 0) as int,
          downloadUrl: (a['browser_download_url'] ?? '').toString(),
          digest: a['digest']?.toString(),
        ),
    ];
