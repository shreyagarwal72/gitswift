import 'package:flutter/widgets.dart';
import '../models/github_models.dart';
import '../screens/account_tools_screen.dart';
import '../screens/code_search_screen.dart';
import '../screens/code_viewer_screen.dart';
import '../screens/compare_screen.dart';
import '../screens/review_screen.dart';
import '../screens/discussions_screen.dart';
import '../screens/insights_screen.dart';
import '../screens/repo_tools_screen.dart';
import '../screens/commit_screen.dart';
import '../screens/detail_screen.dart' show openUrl;
import '../screens/gist_screen.dart';
import '../screens/issue_screen.dart';
import '../screens/link_loader.dart';
import '../screens/pr_detail_screen.dart';
import '../screens/release_screen.dart';
import '../screens/repo_detail_screen.dart';
import '../screens/repo_search_screen.dart';
import '../screens/run_logs_screen.dart';
import '../screens/user_screen.dart';
import '../screens/wiki_screen.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/github_link.dart';
import 'github_service.dart';

/// The single place that turns a GitHub address into a screen. App links,
/// notification taps, shared text and links inside the app all come here.
class LinkRouter {
  LinkRouter._();
  static final instance = LinkRouter._();

  GlobalKey<NavigatorState>? navKey;
  GitHubService? github;

  /// Switches the dock tab. Set by the main shell while it is on screen.
  void Function(int index)? selectTab;

  bool get ready => navKey?.currentState != null && github != null;

  /// Web hosts of a GitHub Enterprise server, taken from the API address.
  Set<String> get _extraHosts {
    final base = github?.apiBase;
    final host = base == null ? null : Uri.tryParse(base)?.host;
    if (host == null || host.isEmpty || host == 'api.github.com') {
      return const {};
    }
    return {host, if (host.startsWith('api.')) host.substring(4)};
  }

  /// Auth & browser-only GitHub paths that require live web session cookies,
  /// 2FA/passkeys, or OAuth consent and should open directly in the browser.
  bool _isBrowserOnlyAuthPath(Uri uri) {
    final p = uri.path.toLowerCase();
    return p == '/login' ||
        p.startsWith('/login/') ||
        p == '/logout' ||
        p == '/signup' ||
        p.startsWith('/sessions/') ||
        p.startsWith('/password_reset') ||
        p.startsWith('/settings/tokens');
  }

  /// Opens [uri] in the app. Returns false when it could not be handled yet
  /// (no navigator or not signed in), so the caller keeps it for later.
  /// [external] marks links that arrived from outside the app.
  bool open(Uri uri, {bool external = false}) {
    if (_isBrowserOnlyAuthPath(uri)) {
      openUrl(uri.toString());
      return true;
    }
    final nav = navKey?.currentState;
    final gh = github;
    if (nav == null || gh == null) return false;
    final target = parseGithubUrl(uri, extraHosts: _extraHosts);
    if (target == null) {
      openUrl(uri.toString());
      return true;
    }
    if (target.kind == GhKind.notifications) {
      nav.popUntil((r) => r.isFirst);
      selectTab?.call(2);
      return true;
    }
    if (target.kind == GhKind.explore) {
      nav.popUntil((r) => r.isFirst);
      selectTab?.call(1);
      return true;
    }
    final page = _page(target, gh);
    if (page == null) {
      _unsupported(nav, target, external);
      return true;
    }
    nav.push(gsRoute(page));
    return true;
  }

  static RepoItem repoItem(Map<String, dynamic> raw) => RepoItem(
        name: (raw['name'] ?? '').toString(),
        owner: (raw['owner']?['login'] ?? '').toString(),
        description: (raw['description'] ?? 'No description').toString(),
        language: (raw['language'] ?? 'Code').toString(),
        stars: (raw['stargazers_count'] ?? 0) as int,
        forks: (raw['forks_count'] ?? 0) as int,
      );

  Widget _repoPage(GhTarget t, GitHubService gh,
          {int tab = 0, String? branch, String path = ''}) =>
      LinkLoader<Map<String, dynamic>>(
        title: t.fullName,
        load: () => gh.getRepo(t.owner, t.repo),
        builder: (raw) => RepoDetailScreen(
          repo: repoItem(raw),
          github: gh,
          initialTab: tab,
          initialBranch: branch,
          initialPath: path,
        ),
      );

  Widget? _page(GhTarget t, GitHubService gh) {
    switch (t.kind) {
      case GhKind.repo:
        return _repoPage(t, gh);
      case GhKind.issues:
        return _repoPage(t, gh, tab: 1);
      case GhKind.commits:
        return _repoPage(t, gh, tab: 2, branch: t.ref);
      case GhKind.releases:
        return _repoPage(t, gh, tab: 3);
      case GhKind.actions:
        return _repoPage(t, gh, tab: 4);
      case GhKind.tree:
        return _repoPage(t, gh, branch: t.ref, path: t.path);
      case GhKind.issue:
        return IssueScreen(
            github: gh, owner: t.owner, repo: t.repo, number: t.number!);
      case GhKind.pull:
        return PrDetailScreen(
            github: gh,
            owner: t.owner,
            repo: t.repo,
            number: t.number!,
            title: 'Pull request #${t.number}');
      case GhKind.blob:
        if (t.path.isEmpty) return _repoPage(t, gh, branch: t.ref);
        return LinkLoader<String>(
          title: t.path.split('/').last,
          load: () => gh.getFileContent(t.owner, t.repo, t.path, ref: t.ref),
          builder: (content) => CodeViewerScreen(
            fileName: t.path.split('/').last,
            content: content,
            github: gh,
            owner: t.owner,
            repo: t.repo,
            path: t.path,
            branch: t.ref,
          ),
        );
      case GhKind.run:
        return LinkLoader<Map<String, dynamic>>(
          title: 'Workflow run',
          load: () => gh.getRun(t.owner, t.repo, t.id!),
          builder: (run) => RunLogsScreen(
              github: gh, owner: t.owner, repo: t.repo, run: run),
        );
      case GhKind.commit:
        return CommitScreen(
            github: gh, owner: t.owner, repo: t.repo, sha: t.id!);
      case GhKind.release:
        return ReleaseScreen(
            github: gh, owner: t.owner, repo: t.repo, tag: t.id!);
      case GhKind.gist:
        return GistScreen(github: gh, id: t.id!);
      case GhKind.user:
        return UserScreen(github: gh, login: t.owner);
      case GhKind.search:
        return RepoSearchScreen(github: gh, query: t.query);
      case GhKind.discussions:
        return DiscussionsScreen(github: gh, owner: t.owner, repo: t.repo);
      case GhKind.discussion:
        return DiscussionScreen(
            github: gh, owner: t.owner, repo: t.repo, number: t.number!);
      case GhKind.insights:
        return InsightsScreen(github: gh, owner: t.owner, repo: t.repo);
      case GhKind.tools:
        return RepoToolsScreen(github: gh, owner: t.owner, repo: t.repo);
      case GhKind.account:
        return AccountToolsScreen(github: gh);
      case GhKind.reviews:
        return ReviewInboxScreen(github: gh);
      case GhKind.codeSearch:
        return CodeSearchScreen(github: gh, query: t.query);
      case GhKind.wiki:
        return WikiScreen(
            github: gh,
            owner: t.owner,
            repo: t.repo,
            page: t.path.isEmpty ? 'Home' : t.path);
      case GhKind.compare:
        // "base...head", "base..head" or only "head".
        final refs = (t.ref ?? '').split(RegExp(r'\.{2,3}'));
        return CompareScreen(
            github: gh,
            owner: t.owner,
            repo: t.repo,
            base: refs.length > 1 ? refs.first : '',
            head: refs.last);
      case GhKind.notifications:
      case GhKind.explore:
      case GhKind.unsupported:
        return null;
    }
  }

  void _unsupported(NavigatorState nav, GhTarget t, bool external) {
    final context = nav.context;
    showGsSheet<void>(
      context,
      Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('This page is not in GitSwift yet',
                style: Gs.of(sheet).heading),
            const SizedBox(height: Gs.s),
            Text(t.uri.toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Gs.of(sheet).caption),
            const SizedBox(height: Gs.m),
            if (t.owner.isNotEmpty && t.repo.isNotEmpty) ...[
              GsButton('Open ${t.fullName}', onTap: () {
                Navigator.pop(sheet);
                nav.push(gsRoute(_repoPage(
                    GhTarget(GhKind.repo, t.uri, owner: t.owner, repo: t.repo),
                    github!)));
              }),
              const SizedBox(height: Gs.s),
            ],
            GsButton('Open in browser', primary: false, onTap: () {
              Navigator.pop(sheet);
              openUrl(t.uri.toString());
            }),
          ],
        ),
      ),
    );
  }
}

/// Opens any link the way the app should: GitHub addresses in the app,
/// everything else in the browser.
void openLink(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  if (!LinkRouter.instance.open(uri)) openUrl(url);
}
