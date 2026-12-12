import 'package:flutter/material.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'repo_detail_screen.dart';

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
  final List<String> _filters = ['stars:>5000', 'language:dart', 'language:rust', 'topic:android'];
  final List<String> _filterLabels = ['Trending', 'Dart', 'Rust', 'Android'];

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
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: Column(
        children: [
          _buildOrangeHeader(),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _reposFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.orange),
                  );
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    error: snapshot.error,
                    onRetry: () => _runSearch(_searchController.text),
                  );
                }
                final repos = snapshot.data ?? [];
                if (repos.isEmpty) {
                  return Center(
                    child: Text('No repositories found',
                        style: TextStyle(color: AppColors.subtext(context))),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                  itemCount: repos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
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
                    return _buildRepoCard(repo);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrangeHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 14,
        20,
        18,
      ),
      decoration: const BoxDecoration(
        color: AppColors.orange,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Explore Repos',
            style: TextStyle(
              color: AppColors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: _runSearch,
              style: const TextStyle(color: AppColors.obsidian),
              decoration: InputDecoration(
                icon: Icon(Icons.search_rounded, color: AppColors.subtext(context)),
                hintText: 'Search GitHub repositories...',
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filterLabels.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final selected = _selectedFilter == index;
                return GestureDetector(
                  onTap: () {
                    _searchController.clear();
                    setState(() => _selectedFilter = index);
                    _runSearch(_filters[index]);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.obsidian
                          : AppColors.white.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      _filterLabels[index],
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRepoCard(RepoItem repo) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderCol(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  repo.fullName,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: AppColors.text(context),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RepoDetailScreen(repo: repo, github: _gh),
                    ),
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.obsidian,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'View',
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            repo.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.subtext(context),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                repo.language,
                style: TextStyle(
                    fontSize: 12, color: AppColors.subtext(context)),
              ),
              const SizedBox(width: 16),
              const Icon(Icons.star_rounded, size: 16, color: AppColors.orange),
              const SizedBox(width: 4),
              Text(
                '${repo.stars}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
