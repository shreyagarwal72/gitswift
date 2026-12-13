import '../install/data/download_manager.dart';
import '../utils/share_urls.dart';
import 'github_service.dart';

/// What to fetch for "Download ZIP" and "Download raw".
class DownloadRequest {
  final String url;
  final String fileName;
  final Map<String, String> headers;
  const DownloadRequest(this.url, this.fileName, {this.headers = const {}});

  static String _safe(String name) =>
      name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');

  /// Source zipball of a branch, tag or sha; the default branch when null.
  factory DownloadRequest.zip(
      String apiBase, String owner, String repo, String? ref) {
    final suffix = ref == null ? '' : '/${GitHubUrls.encodePath(ref)}';
    return DownloadRequest(
      '$apiBase/repos/$owner/$repo/zipball$suffix',
      _safe('$repo-${ref ?? 'default'}.zip'),
    );
  }

  /// One file's bytes, unmodified, through the contents API.
  factory DownloadRequest.raw(
      String apiBase, String owner, String repo, String path, String? ref) {
    final query = ref == null ? '' : '?ref=${Uri.encodeQueryComponent(ref)}';
    return DownloadRequest(
      '$apiBase/repos/$owner/$repo/contents/${GitHubUrls.encodePath(path)}$query',
      _safe(path.split('/').last),
      headers: const {'Accept': 'application/vnd.github.raw+json'},
    );
  }

  DownloadTask task(String id, String savePath) =>
      DownloadTask(id: id, url: url, savePath: savePath, headers: headers);
}

/// The token the service signs its own requests with, or null.
String? tokenOf(GitHubService github) {
  final header = github.http.options.headers['Authorization']?.toString();
  return header?.replaceFirst('Bearer ', '');
}
