/// First github.com link in shared text, if any.
Uri? githubLink(String text) {
  final match =
      RegExp(r'https://(?:www\.)?github\.com/[\w.-]+/[\w.-]+[^\s]*')
          .firstMatch(text);
  if (match == null) return null;
  return Uri.tryParse(match[0]!.replaceFirst(RegExp(r'[.,;:!?)\]]+$'), ''));
}

/// What a GitHub web address points at.
enum GhKind {
  repo,
  issues,
  issue,
  pull,
  commits,
  commit,
  releases,
  release,
  tree,
  blob,
  actions,
  run,
  user,
  gist,
  search,
  notifications,
  discussions,
  discussion,
  insights,
  tools,
  account,
  reviews,
  codeSearch,
  wiki,
  compare,
  explore,
  unsupported,
}

class GhTarget {
  final GhKind kind;
  final String owner;
  final String repo;

  /// Issue or pull request number.
  final int? number;

  /// Commit sha, release tag, gist id or workflow run id.
  final String? id;

  /// Branch, tag or sha for [GhKind.tree], [GhKind.blob] and commit lists.
  final String? ref;
  final String path;
  final String query;

  /// The address this target came from.
  final Uri uri;

  const GhTarget(
    this.kind,
    this.uri, {
    this.owner = '',
    this.repo = '',
    this.number,
    this.id,
    this.ref,
    this.path = '',
    this.query = '',
  });

  String get fullName => '$owner/$repo';
}

const _webHosts = {'github.com', 'www.github.com'};

/// Top-level paths that are not user or organisation names.
const _reserved = {
  'about', 'account', 'apps', 'codespaces', 'collections', 'contact',
  'customer-stories', 'dashboard', 'enterprise', 'events', 'explore',
  'features', 'git-guides', 'issues', 'join', 'login', 'logout',
  'marketplace', 'mobile', 'new', 'notifications', 'organizations', 'orgs',
  'pricing', 'pulls', 'readme', 'search', 'security', 'sessions', 'settings',
  'signup', 'site', 'sponsors', 'stars', 'topics', 'trending', 'users',
  'watching',
};

/// True for the GitHub web hosts, plus [extraHosts] for GitHub Enterprise.
bool isGithubHost(String host, [Set<String> extraHosts = const {}]) =>
    _webHosts.contains(host) ||
    host == 'gist.github.com' ||
    host == 'raw.githubusercontent.com' ||
    extraHosts.contains(host);

/// Reads a GitHub web address. Null when it is not a GitHub address;
/// [GhKind.unsupported] when it is one the app has no screen for.
GhTarget? parseGithubUrl(Uri uri, {Set<String> extraHosts = const {}}) {
  if (uri.scheme != 'https' && uri.scheme != 'http') return null;
  final host = uri.host.toLowerCase();
  if (!isGithubHost(host, extraHosts)) return null;
  final segs = [
    for (final s in uri.pathSegments)
      if (s.isNotEmpty) s
  ];

  if (host == 'gist.github.com') {
    if (segs.isEmpty) return GhTarget(GhKind.unsupported, uri);
    return GhTarget(GhKind.gist, uri, id: segs.last);
  }
  if (host == 'raw.githubusercontent.com') {
    if (segs.length < 4) return GhTarget(GhKind.unsupported, uri);
    return GhTarget(
      GhKind.blob,
      uri,
      owner: segs[0],
      repo: segs[1],
      ref: segs[2],
      path: segs.sublist(3).join('/'),
    );
  }
  if (segs.isEmpty) return GhTarget(GhKind.unsupported, uri);

  final first = segs.first;
  if (_reserved.contains(first.toLowerCase())) {
    switch (first.toLowerCase()) {
      case 'pulls':
        return segs.length > 1 && segs[1] == 'review-requested'
            ? GhTarget(GhKind.reviews, uri)
            : GhTarget(GhKind.unsupported, uri);
      case 'search':
        final q = uri.queryParameters['q'] ?? '';
        if (uri.queryParameters['type'] == 'code') {
          return GhTarget(GhKind.codeSearch, uri, query: q);
        }
        return q.isEmpty
            ? GhTarget(GhKind.unsupported, uri)
            : GhTarget(GhKind.search, uri, query: q);
      case 'topics':
        return segs.length > 1
            ? GhTarget(GhKind.search, uri, query: 'topic:${segs[1]}')
            : GhTarget(GhKind.unsupported, uri);
      case 'notifications':
        return GhTarget(GhKind.notifications, uri);
      case 'explore':
      case 'trending':
        return GhTarget(GhKind.explore, uri);
      case 'settings':
        return GhTarget(GhKind.account, uri);
      case 'orgs':
        return segs.length > 1
            ? GhTarget(GhKind.user, uri, owner: segs[1])
            : GhTarget(GhKind.unsupported, uri);
      default:
        return GhTarget(GhKind.unsupported, uri);
    }
  }

  if (segs.length == 1) return GhTarget(GhKind.user, uri, owner: first);

  final owner = first;
  final repo = segs[1].replaceFirst(RegExp(r'\.git$'), '');
  GhTarget make(GhKind kind,
          {int? number, String? id, String? ref, String path = ''}) =>
      GhTarget(kind, uri,
          owner: owner,
          repo: repo,
          number: number,
          id: id,
          ref: ref,
          path: path);

  if (segs.length == 2) return make(GhKind.repo);
  final rest = segs.sublist(3);
  switch (segs[2]) {
    case 'issues':
      final n = rest.isEmpty ? null : int.tryParse(rest.first);
      return n != null ? make(GhKind.issue, number: n) : make(GhKind.issues);
    case 'pull':
      final n = rest.isEmpty ? null : int.tryParse(rest.first);
      return n != null ? make(GhKind.pull, number: n) : make(GhKind.issues);
    case 'pulls':
      return make(GhKind.issues);
    case 'commits':
      return make(GhKind.commits, ref: rest.isEmpty ? null : rest.first);
    case 'commit':
      return rest.isEmpty
          ? make(GhKind.commits)
          : make(GhKind.commit, id: rest.first);
    case 'releases':
      if (rest.length >= 2 && rest.first == 'tag') {
        return make(GhKind.release, id: rest.sublist(1).join('/'));
      }
      if (rest.isNotEmpty && rest.first == 'latest') {
        return make(GhKind.release, id: 'latest');
      }
      if (rest.isNotEmpty) return GhTarget(GhKind.unsupported, uri);
      return make(GhKind.releases);
    case 'tree':
    case 'blob':
    case 'raw':
      if (rest.isEmpty) return make(GhKind.repo);
      // A branch name with a slash cannot be told apart from a folder here;
      // the first segment is taken as the ref.
      final kind = segs[2] == 'tree' ? GhKind.tree : GhKind.blob;
      return make(kind, ref: rest.first, path: rest.sublist(1).join('/'));
    case 'discussions':
      final d = rest.isEmpty ? null : int.tryParse(rest.first);
      return d != null
          ? make(GhKind.discussion, number: d)
          : make(GhKind.discussions);
    case 'wiki':
      return make(GhKind.wiki, path: rest.isEmpty ? '' : rest.first);
    case 'compare':
      return make(GhKind.compare, ref: rest.isEmpty ? '' : rest.join('/'));
    case 'pulse':
    case 'graphs':
    case 'network':
    case 'community':
      return make(GhKind.insights);
    case 'settings':
    case 'labels':
    case 'branches':
    case 'tags':
    case 'security':
    case 'collaboration':
      return make(GhKind.tools);
    case 'actions':
      if (rest.length >= 2 && rest.first == 'runs') {
        return make(GhKind.run, id: rest[1]);
      }
      return make(GhKind.actions);
    default:
      return GhTarget(GhKind.unsupported, uri,
          owner: owner, repo: repo);
  }
}

/// The web address for a notification thread, from its API subject url.
String notificationWebUrl(Map<String, dynamic> n) {
  final full = (n['repository']?['full_name'] ?? '').toString();
  final api = Uri.tryParse((n['subject']?['url'] ?? '').toString());
  var base = 'https://github.com';
  if (api != null && api.host.isNotEmpty && api.host != 'api.github.com') {
    base = 'https://${api.host}';
  }
  final htmlRepo = n['repository']?['html_url']?.toString();
  final repoUrl = (htmlRepo != null && htmlRepo.isNotEmpty)
      ? htmlRepo
      : (full.contains('/') ? '$base/$full' : base);
  if (api == null) return repoUrl;
  final segs = [
    for (final s in api.pathSegments)
      if (s.isNotEmpty) s
  ];
  final at = segs.indexOf('repos');
  if (at < 0 || segs.length < at + 5) return repoUrl;
  final owner = segs[at + 1], repo = segs[at + 2];
  final what = segs[at + 3], id = segs[at + 4];
  final root = '$base/$owner/$repo';
  switch (what) {
    case 'pulls':
      return '$root/pull/$id';
    case 'issues':
      return '$root/issues/$id';
    case 'commits':
      return '$root/commit/$id';
    case 'releases':
      return '$root/releases';
    case 'check-suites':
    case 'check-runs':
      return '$root/actions';
    default:
      return repoUrl;
  }
}
