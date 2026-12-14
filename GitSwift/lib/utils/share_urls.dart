/// Every web and download address the app hands out is built here.
class GitHubUrls {
  /// Web root, without a trailing slash.
  final String web;

  const GitHubUrls._(this.web);

  /// Derives the web root from the API address, so GitHub Enterprise links
  /// point at the server the user is signed in to.
  factory GitHubUrls([String apiBase = 'https://api.github.com']) {
    final api = Uri.parse(apiBase);
    if (api.host == 'api.github.com') {
      return const GitHubUrls._('https://github.com');
    }
    final host = api.host.startsWith('api.') ? api.host.substring(4) : api.host;
    final port = api.hasPort ? ':${api.port}' : '';
    return GitHubUrls._('${api.scheme}://$host$port');
  }

  /// Encodes each segment and keeps the slashes (branch names, file paths).
  static String encodePath(String path) =>
      path.split('/').map(Uri.encodeComponent).join('/');

  String user(String login) => '$web/${encodePath(login)}';

  String repo(String owner, String repo) =>
      '$web/${encodePath(owner)}/${encodePath(repo)}';

  String issue(String owner, String name, int number) =>
      '${repo(owner, name)}/issues/$number';

  String pull(String owner, String name, int number) =>
      '${repo(owner, name)}/pull/$number';

  String commit(String owner, String name, String sha) =>
      '${repo(owner, name)}/commit/${Uri.encodeComponent(sha)}';

  String release(String owner, String name, String tag) => tag == 'latest'
      ? '${repo(owner, name)}/releases/latest'
      : '${repo(owner, name)}/releases/tag/${encodePath(tag)}';

  /// A file, optionally anchored to one line or a range of lines. [ref] is a
  /// branch, tag or sha; null means the default branch.
  String file(String owner, String name, String path,
      {String? ref, int? line, int? endLine}) {
    final base = '${repo(owner, name)}/blob/${encodePath(ref ?? 'HEAD')}'
        '/${encodePath(path)}';
    if (line == null) return base;
    var from = line, to = endLine ?? line;
    if (to < from) (from, to) = (to, from);
    final anchor = from == to ? 'L$from' : 'L$from-L$to';
    // Rendered Markdown has no line numbers, so ask for the source view.
    final plain = RegExp(r'\.(md|markdown)$', caseSensitive: false)
            .hasMatch(path)
        ? '?plain=1'
        : '';
    return '$base$plain#$anchor';
  }
}
