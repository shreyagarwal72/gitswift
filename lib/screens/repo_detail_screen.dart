import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import 'actions_screen.dart';
import 'code_viewer_screen.dart';
import 'pr_detail_screen.dart';

class RepoDetailScreen extends StatefulWidget {
  final RepoItem repo;
  final GitHubService? github;

  const RepoDetailScreen({super.key, required this.repo, this.github  Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
});

  @override
  State<RepoDetailScreen> createState() => _RepoDetailScreenState();
  Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}

class _RepoDetailScreenState extends State<RepoDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late GitHubService _gh;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _gh = widget.github ?? GitHubService();
    Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
    Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        title: Text(
          widget.repo.fullName,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Star',
            onPressed: () async {
              await _gh.starRepo(widget.repo.owner, widget.repo.name);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Starred repository')),
                );
                Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}
              Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
},
            icon: const Icon(Icons.star_border_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: AppColors.orange,
          labelColor: AppColors.white,
          unselectedLabelColor: const Color(0xFF9CA3AF),
          tabs: const [
            Tab(text: 'Code'),
            Tab(text: 'PRs & Issues'),
            Tab(text: 'Commits'),
            Tab(text: 'Releases'),
            Tab(text: 'Actions'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildCodeTab(),
          _buildIssuesPrsTab(),
          _buildCommitsTab(),
          _buildReleasesTab(),
          ActionsScreen(
            github: _gh,
            owner: widget.repo.owner,
            repo: widget.repo.name,
          ),
        ],
      ),
    );
    Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}

  Widget _buildCodeTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.repo.description,
          style: const TextStyle(
            fontSize: 15,
            color: AppColors.textPrimary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Files',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _gh.getRepoContents(widget.repo.owner, widget.repo.name),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.orange),
                ),
              );
              Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}
            final files = snapshot.data ?? [];
            if (files.isEmpty) {
              return const Text('No files loaded.',
                  style: TextStyle(color: AppColors.textSecondary));
              Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}
            return Column(
              children: files.take(15).map((f) {
                final isDir = f['type'] == 'dir';
                final name = (f['name'] ?? '').toString();
                final path = (f['path'] ?? '').toString();
                return ListTile(
                  dense: true,
                  leading: Icon(
                    isDir ? Icons.folder_rounded : Icons.insert_drive_file_outlined,
                    color: isDir ? AppColors.orange : AppColors.textSecondary,
                    size: 20,
                  ),
                  title: Text(
                    name,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  onTap: isDir
                      ? null
                      : () async {
                          final content = await _gh.getFileContent(
                            widget.repo.owner,
                            widget.repo.name,
                            path,
                          );
                          if (!mounted) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CodeViewerScreen(
                                fileName: name,
                                content: content,
                              ),
                            ),
                          );
                          Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
},
                );
                Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}).toList(),
            );
            Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
},
        ),
        const SizedBox(height: 20),
        const Text(
          'README.md',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        FutureBuilder<String>(
          future: _gh.getRepoReadme(widget.repo.owner, widget.repo.name),
          builder: (context, snapshot) {
            final md = snapshot.data ?? '# ${widget.repo.name  Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}\n\n${widget.repo.description  Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}';
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: MarkdownBody(data: md),
            );
            Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
},
        ),
      ],
    );
    Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}

  Widget _buildIssuesPrsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getIssues(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
          Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}
        final items = snapshot.data ?? [];
        if (items.isEmpty) {
          return const Center(
            child: Text('No open issues or PRs',
                style: TextStyle(color: AppColors.textSecondary)),
          );
          Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            final isPr = item['pull_request'] != null;
            return ListTile(
              tileColor: AppColors.cardSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: Icon(
                isPr ? Icons.call_split_rounded : Icons.adjust_rounded,
                color: isPr ? AppColors.orange : AppColors.issuePurple,
              ),
              title: Text(
                (item['title'] ?? '').toString(),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Text(
                '#${item['number']  Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
} • ${item['state']  Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              onTap: isPr
                  ? () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PrDetailScreen(
                            github: _gh,
                            owner: widget.repo.owner,
                            repo: widget.repo.name,
                            number: item['number'] as int,
                            title: (item['title'] ?? '').toString(),
                          ),
                        ),
                      );
                      Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}
                  : null,
            );
            Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
},
        );
        Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
},
    );
    Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}
  Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getCommits(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return const Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg = (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.commit_rounded, color: AppColors.orange),
              title: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                shortSha,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReleasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _gh.getReleases(widget.repo.owner, widget.repo.name),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return const Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.new_releases_rounded,
                  color: AppColors.mergedGreen),
              title: Text((r['name'] ?? r['tag_name'] ?? 'Release').toString()),
              subtitle: Text((r['tag_name'] ?? '').toString()),
            );
          },
        );
      },
    );
  }
}
