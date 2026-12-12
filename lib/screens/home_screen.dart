import 'package:flutter/material.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/header.dart';
import '../ui/controls.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'open_notification.dart';
import 'repo_detail_screen.dart';
import '../ui/shell.dart';

class HomeScreen extends StatefulWidget {
  final GitHubService github;

  const HomeScreen({super.key, required this.github});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedCategory = 0;
  final List<String> _categories = ['All', 'PRs', 'Issues'];

  late Future<Map<String, dynamic>> _userFuture;
  late Future<List<Map<String, dynamic>>> _reposFuture;
  late Future<List<Map<String, dynamic>>> _notifsFuture;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  void _loadAll({bool refresh = false}) {
    _userFuture = widget.github.getAuthenticatedUser(refresh: refresh);
    _reposFuture = widget.github.getUserRepos(perPage: 15, refresh: refresh);
    _notifsFuture = widget.github.getNotifications(refresh: refresh);
  }

  Future<void> _refresh() async {
    setState(() => _loadAll(refresh: true));
    try {
      await Future.wait<Object>([_reposFuture, _notifsFuture]);
    } catch (_) {
      // Each section shows its own error.
    }
  }

  void _retry() => setState(() => _loadAll(refresh: true));

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Scaffold(
      backgroundColor: g.bg,
      body: Column(
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _userFuture,
            builder: (context, snap) => GsHeader(
              title: 'Hello, ${snap.data?['login'] ?? 'Dev'}',
              titleSize: 32,
            ),
          ),
          Expanded(
            child: GsRefresh(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gs.l, Gs.l, Gs.l, 120),
            children: [
              Text('Your repositories', style: g.heading),
              const SizedBox(height: Gs.m),
              _buildRepos(),
              const SizedBox(height: Gs.l),
              Text('Recent activity', style: g.heading),
              const SizedBox(height: Gs.m),
              GsSegmented(
                options: _categories,
                selectedIndex: _selectedCategory,
                onChanged: (i) => setState(() => _selectedCategory = i),
              ),
              const SizedBox(height: Gs.m),
              _buildActivity(),
            ],
          ),
        ),
      ),
        ],
      ),
    );
  }

  Widget _buildRepos() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _reposFuture,
      builder: (context, snap) {
        final g = Gs.of(context);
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
                  child: SizedBox(
                    width: 200,
                    child: _repoCard(g, raw),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _repoCard(Gs g, Map<String, dynamic> raw) {
    final repo = RepoItem(
      name: (raw['name'] ?? '').toString(),
      owner: (raw['owner']?['login'] ?? '').toString(),
      description: (raw['description'] ?? 'No description').toString(),
      language: (raw['language'] ?? 'Code').toString(),
      stars: (raw['stargazers_count'] ?? 0) as int,
      forks: (raw['forks_count'] ?? 0) as int,
    );
    return GsCard(
      onTap: () => Navigator.push(
        context,
        gsRoute(RepoDetailScreen(repo: repo, github: widget.github),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(repo.name,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: g.heading),
          const SizedBox(height: Gs.s),
          Text(repo.description,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: g.caption),
          const SizedBox(height: Gs.m),
          Text('${repo.language}  ★ ${repo.stars}', style: g.code),
        ],
      ),
    );
  }

  Widget _buildActivity() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _notifsFuture,
      builder: (context, snap) {
        final g = Gs.of(context);
        if (snap.connectionState == ConnectionState.waiting) {
          return const GsSkeleton();
        }
        if (snap.hasError) {
          return GsState(friendlyError(snap.error), onRetry: _retry);
        }
        const types = ['', 'PullRequest', 'Issue'];
        final items = (snap.data ?? [])
            .where((n) =>
                _selectedCategory == 0 ||
                n['subject']?['type'] == types[_selectedCategory])
            .toList();
        if (items.isEmpty) return const GsState('No recent activity');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: Gs.s),
                child: GsCard(
                  onTap: () =>
                      openNotification(context, widget.github, item),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((item['subject']?['title'] ?? '').toString(),
                          style: g.body),
                      const SizedBox(height: 4),
                      Text(
                          (item['repository']?['full_name'] ?? '').toString(),
                          style: g.caption),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
