import 'package:flutter/material.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/header.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'release_screen.dart';
import 'repo_detail_screen.dart';
import 'search_screen.dart';
import '../ui/shell.dart';

class ExploreScreen extends StatefulWidget {
  final GitHubService? github;

  const ExploreScreen({super.key, this.github});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _searchController = TextEditingController();
  late GitHubService _gh;
  late Future<List<Map<String, dynamic>>> _reposFuture;
  int _selectedFilter = 0;
  final List<String> _filters = [
    'topic:android-app stars:>500',
    'stars:>5000',
    'topic:privacy topic:android',
    'topic:media topic:android',
    'topic:utilities topic:android',
  ];
  final List<String> _filterLabels = [
    'Apps',
    'Trending',
    'Privacy',
    'Media',
    'Utilities',
  ];

  @override
  void initState() {
    super.initState();
    _gh = widget.github ?? GitHubService();
    _reposFuture = _gh.searchRepos(_filters[0]);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _runSearch(String query) {
    final q = query.trim().isEmpty ? _filters[_selectedFilter] : query.trim();
    setState(() {
      _reposFuture = _gh.searchRepos(q, refresh: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Scaffold(
      backgroundColor: g.bg,
      body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: Gs.m),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _reposFuture,
                builder: (context, snapshot) {
                  const pad = EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 120);
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return ListView(
                      padding: pad,
                      children: [
                        for (var i = 0; i < 4; i++) ...[
                          const GsSkeleton(height: 110),
                          const SizedBox(height: Gs.s),
                        ],
                      ],
                    );
                  }
                  if (snapshot.hasError) {
                    return ListView(padding: pad, children: [
                      GsState(
                        friendlyError(snapshot.error),
                        onRetry: () => _runSearch(_searchController.text),
                      ),
                    ]);
                  }
                  final repos = snapshot.data ?? [];
                  if (repos.isEmpty) {
                    return ListView(
                      padding: pad,
                      children: const [GsState('No repositories found')],
                    );
                  }
                  return ListView.separated(
                    padding: pad,
                    itemCount: repos.length,
                    separatorBuilder: (_, __) => const SizedBox(height: Gs.s),
                    itemBuilder: (context, index) {
                      final raw = repos[index];
                      final repo = RepoItem(
                        name: (raw['name'] ?? '').toString(),
                        owner: (raw['owner']?['login'] ?? '').toString(),
                        description:
                            (raw['description'] ?? 'No description').toString(),
                        language: (raw['language'] ?? 'Code').toString(),
                        stars: (raw['stargazers_count'] ?? 0) as int,
                        forks: (raw['forks_count'] ?? 0) as int,
                      );
                      return Dismissible(
                        key: ValueKey(repo.fullName),
                        direction: DismissDirection.startToEnd,
                        background: Container(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.only(left: Gs.l),
                          decoration: BoxDecoration(
                            color: Gs.accent,
                            borderRadius: BorderRadius.circular(Gs.radius),
                          ),
                          child: const GsIcon(GsGlyph.star,
                              color: Gs.onAccent),
                        ),
                        // Star, then snap the card back into the list.
                        confirmDismiss: (_) async {
                          await runQueued(
                            context,
                            'star',
                            {'owner': repo.owner, 'repo': repo.name, 'star': true},
                            () => _gh.starRepo(repo.owner, repo.name),
                            success: 'Starred ${repo.fullName}',
                          );
                          return false;
                        },
                        child: _buildRepoCard(g, repo),
                      );
                    },
                  );
                },
              ),
            ),
          ],
      ),
    );
  }

  Widget _buildHeader() {
    return GsHeader(
      title: 'Explore Repos',
      titleSize: 32,
      trailing: Builder(
        builder: (context) => GsIconButton(
          GsGlyph.search,
          label: 'Search people, code and issues',
          onTap: () =>
              Navigator.push(context, gsRoute(SearchScreen(github: _gh))),
        ),
      ),
      bottom: Column(
        children: [
          GsSearchField(
            controller: _searchController,
            hint: 'Search GitHub repositories...',
            onSubmitted: _runSearch,
          ),
          const SizedBox(height: Gs.m),
          GsSegmented(
            options: _filterLabels,
            selectedIndex: _selectedFilter,
            onChanged: (index) {
              _searchController.clear();
              setState(() => _selectedFilter = index);
              _runSearch(_filters[index]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRepoCard(Gs g, RepoItem repo) {
    return GsCard(
      onTap: () {
        Navigator.push(
          context,
          gsRoute(RepoDetailScreen(repo: repo, github: _gh)),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GsIcon(GsGlyph.repo, color: g.muted),
              const SizedBox(width: Gs.s),
              Expanded(
                child: Text(repo.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: g.heading),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(repo.description,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: g.caption),
          const SizedBox(height: Gs.m),
          Row(
            children: [
              Text(repo.language, style: g.caption),
              const SizedBox(width: Gs.m),
              GsIcon(GsGlyph.star, size: 16, color: Gs.accent),
              const SizedBox(width: 4),
              Text('${repo.stars}',
                  style: g.caption
                      .copyWith(fontWeight: FontWeight.w600, color: g.text)),
            ],
          ),
        ],
      ),
    );
  }
}
