import 'package:flutter/material.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'open_notification.dart';
import 'repo_detail_screen.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: RefreshIndicator(
        color: AppColors.orange,
        onRefresh: () async {
          setState(() => _loadAll(refresh: true));
          try {
            await Future.wait<Object>([_reposFuture, _notifsFuture]);
          } catch (_) {
            // Each section shows its own error.
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildCurvedHeader()),
            SliverToBoxAdapter(child: _buildCategoryPills()),
            SliverToBoxAdapter(child: _buildActivePrHeroCard()),
            SliverToBoxAdapter(child: _buildReposSection()),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: Text(
                  'Recent Activity',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text(context),
                  ),
                ),
              ),
            ),
            _buildActivitySliver(),
          ],
        ),
      ),
    );
  }

  Widget _buildCurvedHeader() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _userFuture,
      builder: (context, snapshot) {
        final login = (snapshot.data?['login'] ?? 'Dev').toString();
        return Container(
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.of(context).padding.top + 14,
            20,
            22,
          ),
          decoration: const BoxDecoration(
            color: AppColors.obsidian,
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(28),
              bottomRight: Radius.circular(28),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.orange,
                    child: Text(
                      login.isNotEmpty ? login[0].toUpperCase() : 'D',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hello, $login',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Text(
                          'GitSwift Workspace',
                          style: TextStyle(
                            color: Color(0xFF9CA3AF),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCategoryPills() {
    return SizedBox(
      height: 58,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final isSelected = _selectedCategory == index;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = index),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.obsidian : AppColors.surface(context),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _categories[index],
                style: TextStyle(
                  color: isSelected ? AppColors.white : AppColors.subtext(context),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActivePrHeroCard() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _notifsFuture,
      builder: (context, snapshot) {
        final count = snapshot.data?.length ?? 0;
        return Container(
          margin: const EdgeInsets.fromLTRB(20, 10, 20, 4),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.orange,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'INBOX & ACTIVITY',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                snapshot.hasError
                    ? 'Notifications unavailable'
                    : '$count Active Notifications',
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReposSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Text(
            'Your Repositories',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.text(context),
            ),
          ),
        ),
        SizedBox(
          height: 112,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _reposFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.orange),
                );
              }
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() => _loadAll(refresh: true)),
                    child: Text(friendlyError(snapshot.error),
                        textAlign: TextAlign.center),
                  ),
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
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: repos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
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
                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RepoDetailScreen(
                            repo: repo,
                            github: widget.github,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: 185,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface(context),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.borderCol(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            repo.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppColors.text(context),
                            ),
                          ),
                          Text(
                            repo.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.subtext(context),
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                repo.language,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.subtext(context),
                                ),
                              ),
                              const Spacer(),
                              const Icon(Icons.star_rounded,
                                  size: 15, color: AppColors.orange),
                              const SizedBox(width: 3),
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
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildActivitySliver() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _notifsFuture,
      builder: (context, snapshot) {
        const types = ['', 'PullRequest', 'Issue'];
        final items = (snapshot.data ?? [])
            .where((n) =>
                _selectedCategory == 0 ||
                n['subject']?['type'] == types[_selectedCategory])
            .toList();
        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 110),
              child: Text(friendlyError(snapshot.error),
                  textAlign: TextAlign.center),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.orange),
              ),
            ),
          );
        }
        if (items.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No recent activity',
                    style: TextStyle(color: AppColors.subtext(context))),
              ),
            ),
          );
        }
        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
          sliver: SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              final title = (item['subject']?['title'] ?? '').toString();
              final repo = (item['repository']?['full_name'] ?? '').toString();
              return InkWell(
                onTap: () => openNotification(context, widget.github, item),
                child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface(context),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: AppColors.text(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      repo,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: AppColors.subtext(context),
                      ),
                    ),
                  ],
                ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
