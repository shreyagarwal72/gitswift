import 'package:flutter/material.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../services/home_data.dart';
import '../ui/components.dart';
import '../ui/header.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import '../widgets/home_edit.dart';
import '../widgets/home_feed.dart';
import 'api_list_screen.dart';
import 'home_lists.dart';
import 'my_work_screen.dart';
import 'notifications_screen.dart';
import 'palette.dart';
import 'repo_detail_screen.dart';
import 'review_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  final GitHubService github;
  final VoidCallback onNewRepo;

  const HomeScreen({super.key, required this.github, required this.onNewRepo});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _feed = GlobalKey<HomeFeedState>();
  HomeLayout? _layout;

  late Future<Map<String, dynamic>> _userFuture;
  late Future<List<Json>> _reposFuture;
  late Future<NeedsYou> _needsFuture;
  late Future<List<Map<String, dynamic>>> _notifsFuture;

  @override
  void initState() {
    super.initState();
    _userFuture = widget.github.getAuthenticatedUser();
    _notifsFuture = widget.github.getNotifications()..ignore();
    _reposFuture = Future.value(const []);
    _needsFuture = Future.value(const NeedsYou(0, 0, []));
    loadHomeLayout(widget.github).then((layout) {
      if (!mounted) return;
      setState(() {
        _layout = layout;
        _loadWork();
      });
    });
  }

  /// Repositories and "Needs you" depend on the pins, so wait for the layout.
  void _loadWork({bool refresh = false}) {
    final pins = _layout?.pins ?? const <String>[];
    final recent =
        widget.github.getUserRepos(perPage: 15, refresh: refresh);
    _reposFuture = recent
        .then((list) => loadHomeRepos(widget.github, pins, list))
      ..ignore();
    // Failed builds: pinned repositories and the five updated last.
    final watched =
        _reposFuture.then((list) => list.take(pins.length + 5).toList());
    watched.ignore();
    _needsFuture =
        loadNeedsYou(widget.github, watched, refresh: refresh)..ignore();
  }

  Future<void> _refresh() async {
    setState(() {
      _userFuture = widget.github.getAuthenticatedUser(refresh: true);
      _notifsFuture = widget.github.getNotifications(refresh: true)..ignore();
      _loadWork(refresh: true);
    });
    final feed = _feed.currentState?.refresh();
    try {
      await Future.wait<Object>([_reposFuture, _needsFuture, _notifsFuture]);
    } catch (_) {
      // Each section shows its own error.
    }
    await feed;
  }

  void _retry() => setState(() => _loadWork(refresh: true));

  void _open(Widget screen) =>
      Navigator.push(context, gsRoute(screen));

  /// Comes back to a page whose pins may have changed.
  Future<void> _openRepos() async {
    await Navigator.push(
        context, gsRoute(MyReposScreen(github: widget.github)));
    final layout = await loadHomeLayout(widget.github);
    if (!mounted) return;
    setState(() {
      _layout = layout;
      _loadWork();
    });
  }

  void _edit() {
    final layout = _layout;
    if (layout == null) return;
    showHomeEditor(context, layout, (next) {
      if (!mounted) return;
      setState(() => _layout = next);
      runAction(context, () => saveHomeLayout(widget.github, next));
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final layout = _layout;
    return Scaffold(
      backgroundColor: g.bg,
      body: Column(
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _userFuture,
            builder: (context, snap) => GsHeader(
              title: 'Hello, ${snap.data?['login'] ?? 'Dev'}',
              titleSize: 28,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GsIconButton(
                    GsGlyph.search,
                    label: 'Search GitHub',
                    onTap: () => Navigator.push(
                      context,
                      gsRoute(SearchScreen(github: widget.github)),
                    ),
                  ),
                  const SizedBox(width: Gs.s),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _notifsFuture,
                    builder: (context, nSnap) {
                      final hasUnread = (nSnap.data ?? const []).any(
                        (n) => n['unread'] == true,
                      );
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          GsIconButton(
                            GsGlyph.bell,
                            label: 'Notifications',
                            onTap: () => Navigator.push(
                              context,
                              gsRoute(NotificationsScreen(github: widget.github)),
                            ),
                          ),
                          if (hasUnread)
                            Positioned(
                              right: 10,
                              top: 10,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Gs.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: GsRefresh(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Gs.l, Gs.l, Gs.l, 120),
                children: [
                  if (layout == null)
                    const GsSkeleton(height: 160)
                  else ...[
                    for (final section in layout.order)
                      if (!layout.hidden.contains(section))
                        Padding(
                          key: ValueKey(section),
                          padding: const EdgeInsets.only(bottom: Gs.l),
                          child: switch (section) {
                            HomeSection.needs => _buildNeeds(g),
                            HomeSection.repos => _buildRepos(g),
                            HomeSection.shortcuts => _buildShortcuts(g),
                            HomeSection.feed =>
                              HomeFeed(key: _feed, github: widget.github),
                          },
                        ),
                    Center(
                      child: TextButton(
                        onPressed: _edit,
                        child: Text('Edit home page', style: g.caption),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(Gs g, String text, String action, VoidCallback onTap) => Row(
        children: [
          Expanded(child: Text(text, style: g.heading)),
          TextButton(
            onPressed: onTap,
            child: Text(
              action,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: g.dark ? Gs.accent : const Color(0xFFC2410C),
              ),
            ),
          ),
        ],
      );

  Widget _buildNeeds(Gs g) {
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(g, 'Needs you', 'All my work',
            () => _open(MyWorkScreen(github: widget.github))),
        const SizedBox(height: Gs.s),
        FutureBuilder<NeedsYou>(
          future: _needsFuture,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const GsSkeleton(height: 64);
            }
            if (snap.hasError) {
              return GsState(friendlyError(snap.error), onRetry: _retry);
            }
            final needs = snap.data!;
            if (needs.isEmpty) return const GsState('Nothing waiting');
            return GsGroup(children: [
              if (needs.reviews > 0)
                GsRow(
                  glyph: GsGlyph.eye,
                  title: count(needs.reviews, 'review waiting',
                      'reviews waiting'),
                  onTap: () =>
                      _open(ReviewInboxScreen(github: widget.github)),
                ),
              if (needs.failed.isNotEmpty)
                GsRow(
                  glyph: GsGlyph.close,
                  title: count(
                      needs.failed.length, 'build failed', 'builds failed'),
                  subtitle: 'Pinned and recent repositories',
                  onTap: () => _open(failedBuildList(needs.failed)),
                ),
              if (needs.issues > 0)
                GsRow(
                  glyph: GsGlyph.issue,
                  title: count(needs.issues, 'issue assigned to you',
                      'issues assigned to you'),
                  onTap: () => _open(issueList(widget.github,
                      title: 'Assigned issues',
                      query: assignedQuery,
                      glyph: GsGlyph.issue)),
                ),
            ]);
          },
        ),
      ],
    );
  }

  Widget _buildShortcuts(Gs g) {
    final items = <(String, GsGlyph, VoidCallback)>[
      (
        'Starred',
        GsGlyph.star,
        () => _open(ApiListScreen(
          title: 'Starred repositories',
          empty: 'No starred repositories yet',
          load: () => widget.github.getStarred(),
          row: (context, r) => (
            title: (r['full_name'] ?? r['name'] ?? '').toString(),
            subtitle: (r['description'] ?? 'No description').toString(),
            glyph: GsGlyph.star,
            onTap: () => _open(RepoDetailScreen(
              github: widget.github,
              repo: RepoItem(
                name: (r['name'] ?? '').toString(),
                owner: (r['owner']?['login'] ?? '').toString(),
                description: (r['description'] ?? 'No description').toString(),
                language: (r['language'] ?? 'Code').toString(),
                stars: (r['stargazers_count'] as int?) ?? 0,
                forks: (r['forks_count'] as int?) ?? 0,
              ),
            )),
          ),
        )),
      ),
      (
        'My PRs',
        GsGlyph.pr,
        () => _open(issueList(widget.github,
            title: 'My open pull requests',
            query: myPrsQuery,
            glyph: GsGlyph.pr)),
      ),
      ('New repo', GsGlyph.add, widget.onNewRepo),
      (
        'Jump to',
        GsGlyph.external,
        () => showCommandPalette(context, widget.github),
      ),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (label, glyph, onTap)) in items.indexed) ...[
          if (i > 0) const SizedBox(width: Gs.s),
          Expanded(
            child: GsCard(
              onTap: onTap,
              child: Column(
                children: [
                  GsIcon(glyph, color: Gs.accent, size: 22),
                  const SizedBox(height: Gs.s),
                  // Shrinks instead of being cut off on narrow phones.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: g.caption),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRepos(Gs g) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(g, 'Your repositories', 'See all', _openRepos),
        const SizedBox(height: Gs.s),
        FutureBuilder<List<Json>>(
          future: _reposFuture,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const GsSkeleton(height: 120);
            }
            if (snap.hasError) {
              return GsState(friendlyError(snap.error), onRetry: _retry);
            }
            final repos = snap.data ?? [];
            if (repos.isEmpty) return const GsState('No repositories yet');
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final raw in repos)
                    Padding(
                      padding: const EdgeInsets.only(right: Gs.m),
                      child: SizedBox(width: 200, child: _repoCard(g, raw)),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _repoCard(Gs g, Json raw) {
    final repo = repoItemOf(raw);
    final pinned = _layout!.pins.contains(raw['full_name']);
    return GsCard(
      onTap: () =>
          _open(RepoDetailScreen(repo: repo, github: widget.github)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(repo.name,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: g.heading),
          const SizedBox(height: Gs.s),
          Text(repo.description,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: g.caption),
          const SizedBox(height: Gs.m),
          Text(
              '${pinned ? 'Pinned · ' : ''}${repo.language}  ★ ${repo.stars}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: g.code),
        ],
      ),
    );
  }
}
