import 'package:flutter/widgets.dart';
import '../ui/surface.dart';
import '../ui/colors.dart';
import '../ui/motion.dart';
import '../explore/explore_query.dart';
import '../explore/hidden_repos.dart';
import '../install/presentation/install_sheet.dart';
import '../models/github_models.dart';
import '../services/error_log.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/header.dart';
import '../ui/icons.dart';
import '../ui/net_image.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/share_urls.dart';
import '../widgets/common.dart';
import '../widgets/share_actions.dart';
import 'repo_detail_screen.dart';
import 'search_screen.dart';

class ExploreScreen extends StatefulWidget {
  final GitHubService? github;

  const ExploreScreen({super.key, this.github});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const _perPage = 20;
  static const _tabLabels = ['Trending', 'New releases', 'Most popular'];

  late final GitHubService _gh = widget.github ?? GitHubService();
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  final _hiddenStore = HiddenRepos();

  ExploreTab _tab = ExploreTab.trending;
  ExploreFilters _filters = const ExploreFilters();
  bool _grid = false;

  final List<Map<String, dynamic>> _items = [];
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  Object? _error;
  int _generation = 0;

  Set<String> _hidden = {};

  /// Latest release per repository, found one request at a time.
  final Map<String, ReleaseBrief?> _briefs = {};
  final Set<String> _briefsDone = {};
  final List<String> _queue = [];
  int _workers = 0;

  /// Pages fetched without the person asking. Capped to spare the rate limit.
  int _autoFills = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _hiddenStore.load().then((h) {
      if (mounted) setState(() => _hidden = h);
    });
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- loading

  Future<void> _reload() async {
    _generation++;
    _queue.clear();
    _autoFills = 0;
    setState(() {
      _items.clear();
      _page = 1;
      _hasMore = true;
      _error = null;
      _loading = false;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final gen = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final query = ExploreQuery.build(_tab, _filters, DateTime.now());
      final page = await _gh.searchReposPage(query.q,
          sort: query.sort, page: _page, perPage: _perPage);
      if (!mounted || gen != _generation) return;
      final known = {for (final r in _items) _fullName(r)};
      final fresh = [
        for (final r in page)
          if (!known.contains(_fullName(r))) r,
      ];
      setState(() {
        _items.addAll(fresh);
        _hasMore = page.length >= _perPage && _page * _perPage < 1000;
        _page++;
        _loading = false;
      });
      for (final r in fresh) {
        final name = _fullName(r);
        if (!_briefsDone.contains(name)) _queue.add(name);
      }
      _pump();
      _fillIfShort();
    } catch (e, stack) {
      ErrorLog.add(e, stack);
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) {
      _loadMore();
    }
  }

  /// Filtering can leave a page nearly empty; keep fetching until the list
  /// has something to scroll.
  void _fillIfShort() {
    if (!mounted || _loading || !_hasMore || _error != null) return;
    if (_queue.isNotEmpty || _workers > 0) return;
    if (_visible.length < 8 && _autoFills < 3) {
      _autoFills++;
      _loadMore();
    }
  }

  static String _fullName(Map<String, dynamic> r) =>
      (r['full_name'] ??
              '${r['owner']?['login'] ?? ''}/${r['name'] ?? ''}')
          .toString();

  void _pump() {
    while (_workers < 4 && _queue.isNotEmpty) {
      final name = _queue.removeAt(0);
      _workers++;
      _fetchBrief(name).whenComplete(() {
        _workers--;
        _pump();
        _fillIfShort();
      });
    }
  }

  Future<void> _fetchBrief(String fullName) async {
    final slash = fullName.indexOf('/');
    if (slash < 1) return;
    ReleaseBrief? brief;
    try {
      brief = ReleaseBrief.from(await _gh.fetchLatestRelease(
          fullName.substring(0, slash), fullName.substring(slash + 1)));
    } catch (_) {
      // Rate limited or offline: the card simply shows no version.
    }
    if (!mounted) return;
    setState(() {
      _briefs[fullName] = brief;
      _briefsDone.add(fullName);
    });
  }

  List<Map<String, dynamic>> get _visible {
    final now = DateTime.now();
    return [
      for (final r in _items)
        if (!_hidden.contains(HiddenRepos.key(_fullName(r))) &&
            ExploreVisibility.visible(
              tab: _tab,
              androidOnly: _filters.androidOnly,
              brief: _briefs[_fullName(r)],
              loaded: _briefsDone.contains(_fullName(r)),
              now: now,
            ))
          r,
    ];
  }

  // ---------------------------------------------------------------- actions

  void _setTab(int i) {
    _tab = ExploreTab.values[i];
    _reload();
  }

  void _setFilters(ExploreFilters f) {
    _filters = f;
    _reload();
  }

  RepoItem _repoOf(Map<String, dynamic> raw) => RepoItem(
        name: (raw['name'] ?? '').toString(),
        owner: (raw['owner']?['login'] ?? '').toString(),
        description: (raw['description'] ?? 'No description').toString(),
        language: (raw['language'] ?? 'Code').toString(),
        stars: (raw['stargazers_count'] as num? ?? 0).toInt(),
        forks: (raw['forks_count'] as num? ?? 0).toInt(),
      );

  void _open(Map<String, dynamic> raw) => Navigator.push(
      context, gsRoute(RepoDetailScreen(repo: _repoOf(raw), github: _gh)));

  Future<void> _install(Map<String, dynamic> raw) async {
    final brief = _briefs[_fullName(raw)];
    if (brief == null) return;
    final repo = _repoOf(raw);
    await installFromRelease(
      context,
      github: _gh,
      owner: repo.owner,
      repo: repo.name,
      release: brief.release,
    );
  }

  Future<void> _hide(Map<String, dynamic> raw) async {
    final name = _fullName(raw);
    setState(() => _hidden = {..._hidden, HiddenRepos.key(name)});
    try {
      await _hiddenStore.save(_hidden);
    } catch (_) {}
    if (mounted) showGsToast(context, 'Hidden $name');
  }

  Future<void> _unhideAll() async {
    setState(() => _hidden = {});
    try {
      await _hiddenStore.save(_hidden);
    } catch (_) {}
  }

  void _star(Map<String, dynamic> raw) {
    final repo = _repoOf(raw);
    runQueued(
      context,
      'star',
      {'owner': repo.owner, 'repo': repo.name, 'star': true},
      () => _gh.starRepo(repo.owner, repo.name),
      success: 'Starred ${repo.fullName}',
    );
  }

  void _longPress(Map<String, dynamic> raw) {
    final repo = _repoOf(raw);
    final url = GitHubUrls(_gh.apiBase).repo(repo.owner, repo.name);
    showGsSheet<void>(
      context,
      Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(repo.fullName, style: Gs.of(context).heading),
            const SizedBox(height: Gs.s),
            GsGroup(children: [
              ...shareRows(context, sheet, url),
              GsRow(
                glyph: GsGlyph.star,
                title: 'Star',
                onTap: () {
                  Navigator.pop(sheet);
                  runQueued(
                    context,
                    'star',
                    {'owner': repo.owner, 'repo': repo.name, 'star': true},
                    () => _gh.starRepo(repo.owner, repo.name),
                    success: 'Starred ${repo.fullName}',
                  );
                },
              ),
              GsRow(
                glyph: GsGlyph.eye,
                title: 'Hide this repository',
                onTap: () {
                  Navigator.pop(sheet);
                  _hide(raw);
                },
              ),
            ]),
          ],
        ),
      ),
    );
  }

  void _openFilters() {
    showGsSheet<void>(
      context,
      _FilterSheet(
        filters: _filters,
        hiddenCount: _hidden.length,
        onChanged: _setFilters,
        onUnhide: _unhideAll,
      ),
    );
  }

  // ------------------------------------------------------------------- view

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsPage(
      backgroundColor: g.bg,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GsHeader(
            title: 'Explore',
            titleSize: 32,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GsIconButton(GsGlyph.filter,
                    label: 'Filters',
                    color: Colors.white,
                    onTap: _openFilters),
                GsIconButton(_grid ? GsGlyph.list : GsGlyph.apps,
                    label: _grid ? 'Show as list' : 'Show as grid',
                    color: Colors.white,
                    onTap: () => setState(() => _grid = !_grid)),
                GsIconButton(GsGlyph.search,
                    label: 'Search people, code and issues',
                    color: Colors.white,
                    onTap: () => Navigator.push(
                        context, gsRoute(SearchScreen(github: _gh)))),
              ],
            ),
            bottom: Column(
              children: [
                GsSearchField(
                  controller: _searchCtrl,
                  hint: 'Search GitHub repositories...',
                  onSubmitted: (v) => _setFilters(_filters.copyWith(text: v.trim())),
                ),
                const SizedBox(height: Gs.m),
                GsSegmented(
                  options: _tabLabels,
                  selectedIndex: _tab.index,
                  onChanged: _setTab,
                ),
              ],
            ),
          ),
          const SizedBox(height: Gs.m),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gs.l),
              children: [
                for (final c in ExploreCategories.list)
                  _Chip(
                    label: c.label,
                    selected: _filters.category.label == c.label,
                    onTap: () => _setFilters(_filters.copyWith(category: c)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Gs.s),
          Expanded(child: _body(g)),
        ],
      ),
    );
  }

  Widget _body(Gs g) {
    const pad = EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 120);
    final visible = _visible;

    if (_items.isEmpty && _loading) {
      return ListView(padding: pad, children: [
        for (var i = 0; i < 4; i++) ...[
          const GsSkeleton(height: 110),
          const SizedBox(height: Gs.s),
        ],
      ]);
    }
    if (_error != null && _items.isEmpty) {
      return ListView(padding: pad, children: [
        GsState(friendlyError(_error), onRetry: _reload),
      ]);
    }
    if (visible.isEmpty && !_loading && !_hasMore) {
      return ListView(padding: pad, children: const [
        GsState('No repositories found'),
      ]);
    }

    Widget card(Map<String, dynamic> raw) {
      final name = _fullName(raw);
      return Padding(
        padding: const EdgeInsets.only(bottom: Gs.s),
        child: GsRadialMenu(
          actions: [
            ('Star', () => _star(raw)),
            ('Share', () {
              final repo = _repoOf(raw);
              showShareSheet(
                  context, GitHubUrls(_gh.apiBase).repo(repo.owner, repo.name));
            }),
            ('More', () => _longPress(raw)),
          ],
          child: _RepoCard(
            raw: raw,
            brief: _briefs[name],
            briefLoaded: _briefsDone.contains(name),
            grid: _grid,
            onTap: () => _open(raw),
            onInstall: () => _install(raw),
          ),
        ),
      );
    }

    return GsRefresh(
      onRefresh: _reload,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 0),
            sliver: _grid
                ? SliverGrid(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => card(visible[i]),
                      childCount: visible.length,
                    ),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: Gs.s,
                      mainAxisExtent: 226,
                    ),
                  )
                : SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => card(visible[i]),
                      childCount: visible.length,
                    ),
                  ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gs.l, Gs.m, Gs.l, 120),
              child: Center(
                child: _loading
                    ? const GsSpinner()
                    : _error != null
                        ? GsButton('Retry', primary: false, onTap: _loadMore)
                        : _hasMore
                            ? GsButton('Load more',
                                primary: false, onTap: _loadMore)
                            : Text('That is everything GitHub returned.',
                                style: g.caption),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Category chip: a capsule that fills with the accent when chosen.
class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: Gs.s),
      child: Pressable(
        onTap: onTap,
        label: label,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? Gs.accent : g.sunken,
            borderRadius: BorderRadius.circular(Gs.pill),
          ),
          child: Text(label,
              style: g.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: selected ? Gs.onAccent : g.text)),
        ),
      ),
    );
  }
}

class _RepoCard extends StatelessWidget {
  final Map<String, dynamic> raw;
  final ReleaseBrief? brief;
  final bool briefLoaded;
  final bool grid;
  final VoidCallback onTap;
  final VoidCallback onInstall;
  const _RepoCard({
    required this.raw,
    required this.brief,
    required this.briefLoaded,
    required this.grid,
    required this.onTap,
    required this.onInstall,
  });

  static String _count(int n) => n >= 1000000
      ? '${(n / 1000000).toStringAsFixed(1)}M'
      : n >= 1000
          ? '${(n / 1000).toStringAsFixed(1)}k'
          : '$n';

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final owner = (raw['owner']?['login'] ?? '').toString();
    final avatar = (raw['owner']?['avatar_url'] ?? '').toString();
    final name = (raw['name'] ?? '').toString();
    final description = (raw['description'] ?? 'No description').toString();
    final language = (raw['language'] ?? '').toString();
    final stars = (raw['stargazers_count'] as num? ?? 0).toInt();
    final canInstall = brief?.hasApk ?? false;

    final avatarView = ClipOval(
      child: SizedBox(
        width: 36,
        height: 36,
        child: avatar.isEmpty
            ? Center(child: GsIcon(GsGlyph.repo, color: g.muted))
            : GsNetImage(avatar,
                fit: BoxFit.cover,
                fallback:
                    Center(child: GsIcon(GsGlyph.repo, color: g.muted))),
      ),
    );

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: g.heading),
        Text(owner,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: g.caption),
      ],
    );

    final meta = Wrap(
      spacing: Gs.m,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (language.isNotEmpty) Text(language, style: g.caption),
        Row(mainAxisSize: MainAxisSize.min, children: [
          GsIcon(GsGlyph.star, size: 16, color: Gs.accent),
          const SizedBox(width: 4),
          Text(_count(stars),
              style: g.caption
                  .copyWith(fontWeight: FontWeight.w600, color: g.text)),
        ]),
        if (brief != null)
          Text(brief!.tag,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: g.caption.copyWith(color: g.accentText)),
      ],
    );

    final install = canInstall
        ? Pressable(
            onTap: onInstall,
            label: 'Install $name',
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                color: Gs.accent,
                borderRadius: BorderRadius.circular(Gs.pill),
              ),
              child: Text('Install',
                  style: g.body.copyWith(
                      fontWeight: FontWeight.w700, color: Gs.onAccent)),
            ),
          )
        : (!briefLoaded ? const GsSpinner(size: 16) : const SizedBox.shrink());

    if (grid) {
      return GsCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              avatarView,
              const SizedBox(width: Gs.s),
              Expanded(child: title),
            ]),
            const SizedBox(height: Gs.s),
            Expanded(
              child: Text(description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: g.caption),
            ),
            meta,
            const SizedBox(height: Gs.s),
            Align(alignment: Alignment.centerLeft, child: install),
          ],
        ),
      );
    }

    return GsCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            avatarView,
            const SizedBox(width: Gs.m),
            Expanded(child: title),
            install,
          ]),
          const SizedBox(height: Gs.s),
          Text(description,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: g.caption),
          const SizedBox(height: Gs.s),
          meta,
        ],
      ),
    );
  }
}

/// Language, sort and "Android apps only".
class _FilterSheet extends StatefulWidget {
  final ExploreFilters filters;
  final int hiddenCount;
  final ValueChanged<ExploreFilters> onChanged;
  final VoidCallback onUnhide;
  const _FilterSheet({
    required this.filters,
    required this.hiddenCount,
    required this.onChanged,
    required this.onUnhide,
  });

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ExploreFilters _f = widget.filters;
  late int _hidden = widget.hiddenCount;

  static const _sortLabels = ['Default', 'Stars', 'Updated', 'Forks'];

  void _apply(ExploreFilters f) {
    setState(() => _f = f);
    widget.onChanged(f);
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Filters', style: g.heading),
        const SizedBox(height: Gs.m),
        GsToggleRow(
          title: 'Android apps only',
          value: _f.androidOnly,
          onChanged: (v) => _apply(_f.copyWith(androidOnly: v)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gs.m + 2),
          child: Text('Hides repositories with no APK in their latest release.',
              style: g.caption),
        ),
        const SizedBox(height: Gs.m),
        Text('Sort by', style: g.body.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: Gs.s),
        GsSegmented(
          options: _sortLabels,
          selectedIndex: _f.sort.index,
          onChanged: (i) => _apply(_f.copyWith(sort: ExploreSort.values[i])),
        ),
        const SizedBox(height: Gs.m),
        Text('Language', style: g.body.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: Gs.s),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _Chip(
                label: 'Any',
                selected: _f.language == null,
                onTap: () => _apply(_f.copyWith(clearLanguage: true)),
              ),
              for (final l in exploreLanguages)
                _Chip(
                  label: l,
                  selected: _f.language == l,
                  onTap: () => _apply(_f.copyWith(language: l)),
                ),
            ],
          ),
        ),
        if (_hidden > 0) ...[
          const SizedBox(height: Gs.m),
          GsButton('Show $_hidden hidden ${_hidden == 1 ? 'repository' : 'repositories'}',
              primary: false, onTap: () {
            widget.onUnhide();
            setState(() => _hidden = 0);
          }),
        ],
        const SizedBox(height: Gs.m),
        GsButton('Done', onTap: () => Navigator.pop(context)),
      ],
    );
  }
}
