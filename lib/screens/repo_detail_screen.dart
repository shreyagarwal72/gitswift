import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../utils/markdown_helper.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import 'detail_screen.dart';
import 'issue_screen.dart';
import 'actions_screen.dart';
import 'code_viewer_screen.dart';
import 'pr_detail_screen.dart';
import 'upload_screen.dart';

class RepoDetailScreen extends StatefulWidget {
  final RepoItem repo;
  final GitHubService? github;

  const RepoDetailScreen({super.key, required this.repo, this.github});

  @override
  State<RepoDetailScreen> createState() => _RepoDetailScreenState();
}

class _RepoDetailScreenState extends State<RepoDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late GitHubService _gh;
  String _currentPath = '';
  String? _branch;
  bool _starred = false;
  String _filter = '';
  late Future<List<Map<String, dynamic>>> _contents;
  late Future<String> _readme;
  late Future<List<Map<String, dynamic>>> _issues;
  late Future<List<Map<String, dynamic>>> _commits;
  late Future<List<Map<String, dynamic>>> _releases;

  String get _owner => widget.repo.owner;
  String get _name => widget.repo.name;

  void _loadAll() {
    _openPath(_currentPath);
    _readme = _gh.getRepoReadme(_owner, _name, ref: _branch)..ignore();
    _issues = _gh.getIssues(_owner, _name)..ignore();
    _commits = _gh.getCommits(_owner, _name, sha: _branch)..ignore();
    _releases = _gh.getReleases(_owner, _name)..ignore();
  }

  void _openPath(String path) {
    _currentPath = path;
    _filter = '';
    _contents = _gh.getRepoContents(_owner, _name, path: path, ref: _branch)
      ..ignore();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _gh = widget.github ?? GitHubService();
    _loadAll();
    _gh.isStarred(_owner, _name).then((v) {
      if (mounted) setState(() => _starred = v);
    }).ignore();
  }

  Future<void> _toggleStar() async {
    final next = !_starred;
    final ok = await runAction(
      context,
      () => next
          ? _gh.starRepo(_owner, _name)
          : _gh.unstarRepo(_owner, _name),
      success: next ? 'Starred repository' : 'Removed star',
    );
    if (ok && mounted) setState(() => _starred = next);
  }

  Future<void> _pickBranch() async {
    var branches = <Map<String, dynamic>>[];
    final ok = await runAction(context, () async {
      branches = await _gh.getBranches(_owner, _name);
    });
    if (!ok || !mounted) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => ListView(
        children: [
          for (final b in branches)
            ListTile(
              title: Text(b['name'].toString()),
              onTap: () => Navigator.pop(ctx, b['name'].toString()),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _branch = picked;
      _currentPath = '';
      _loadAll();
    });
  }

  Future<void> _newIssue() async {
    final input = await askTitleBody(context, 'New issue');
    if (input == null || !mounted) return;
    final ok = await runAction(
      context,
      () => _gh.createIssue(_owner, _name, input.title, input.body),
      success: 'Issue created',
    );
    if (ok && mounted) setState(_loadAll);
  }

  Future<void> _newPr() async {
    if (_branch == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Pick your source branch with the branch button first.')));
      return;
    }
    final head = _branch!;
    var base = 'main';
    final ok = await runAction(context, () async {
      final branches = await _gh.getBranches(_owner, _name);
      if (!branches.any((b) => b['name'] == 'main')) base = 'master';
    });
    if (!ok || !mounted) return;
    final input = await askTitleBody(context, 'Merge $head into $base');
    if (input == null || !mounted) return;
    final created = await runAction(
      context,
      () => _gh.createPullRequest(
        owner: _owner,
        repo: _name,
        title: input.title,
        body: input.body,
        head: head,
        base: base,
      ),
      success: 'Pull request created',
    );
    if (created && mounted) setState(_loadAll);
  }

  void _openDetail(String title, String body, Object? url) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailScreen(
            title: title, body: body, url: (url ?? '').toString()),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        title: Text(
          widget.repo.fullName,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Upload File',
            onPressed: _openUpload,
            icon: const Icon(Icons.upload_file_rounded),
          ),
          IconButton(
            tooltip: _starred ? 'Unstar' : 'Star',
            onPressed: _toggleStar,
            icon: Icon(
                _starred ? Icons.star_rounded : Icons.star_border_rounded),
          ),
          IconButton(
            tooltip: 'Branch',
            onPressed: _pickBranch,
            icon: const Icon(Icons.account_tree_rounded),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => switch (v) {
              'issue' => _newIssue(),
              'pr' => _newPr(),
              _ => _openUpload(newFile: true),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'file', child: Text('New file')),
              PopupMenuItem(value: 'issue', child: Text('New issue')),
              PopupMenuItem(value: 'pr', child: Text('New pull request')),
            ],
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
  }

  Widget _buildCodeTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.repo.description,
          style: TextStyle(
            fontSize: 15,
            color: AppColors.text(context),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Files',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.text(context),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              TextButton(
                onPressed: () => setState(() => _openPath('')),
                child: Text(_name),
              ),
              if (_currentPath.isNotEmpty)
                for (final (i, part) in _currentPath.split('/').indexed)
                  TextButton(
                    onPressed: () => setState(() => _openPath(
                        _currentPath.split('/').take(i + 1).join('/'))),
                    child: Text('/ $part'),
                  ),
            ],
          ),
        ),
        TextField(
          key: ValueKey('$_branch/$_currentPath'),
          onChanged: (v) => setState(() => _filter = v.toLowerCase()),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Filter this folder',
          ),
        ),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _contents,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.orange),
                ),
              );
            }
            if (snapshot.hasError) {
              return Column(
                children: [
                  Text(friendlyError(snapshot.error)),
                  TextButton(
                    onPressed: () => setState(() => _openPath('')),
                    child: const Text('Retry from root'),
                  ),
                ],
              );
            }
            final files = snapshot.data ?? [];
            if (files.isEmpty) {
              return Text('No files loaded.',
                  style: TextStyle(color: AppColors.subtext(context)));
            }
            return Column(
              children: [
                if (_currentPath.isNotEmpty)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.arrow_upward_rounded,
                        color: AppColors.orange, size: 20),
                    title: Text('.. ($_currentPath)',
                        style: const TextStyle(
                            fontFamily: 'monospace', fontSize: 13)),
                    onTap: () {
                      final parts = _currentPath.split('/');
                      parts.removeLast();
                      setState(() => _openPath(parts.join('/')));
                    },
                  ),
                ...files
                    .where((f) =>
                        f['name'].toString().toLowerCase().contains(_filter))
                    .map((f) {
                  final isDir = f['type'] == 'dir';
                  final name = (f['name'] ?? '').toString();
                  final path = (f['path'] ?? '').toString();
                  final sha = (f['sha'] ?? '').toString();
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      isDir
                          ? Icons.folder_rounded
                          : Icons.insert_drive_file_outlined,
                      color: isDir ? AppColors.orange : AppColors.subtext(context),
                      size: 20,
                    ),
                    title: Text(
                      name,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        color: AppColors.text(context),
                      ),
                    ),
                    onTap: isDir
                        ? () => setState(() => _openPath(path))
                        : () => RegExp(r'\.(png|jpe?g|gif|webp|bmp)$',
                                    caseSensitive: false)
                                .hasMatch(name)
                            ? _openImage(name, f['download_url'])
                            : _openFile(name, path, sha),
                  );
                }),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'README.md',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.text(context),
          ),
        ),
        const SizedBox(height: 10),
        FutureBuilder<String>(
          future: _readme,
          builder: (context, snapshot) {
            final md = snapshot.data ?? '# ${widget.repo.name}\n\n${widget.repo.description}';
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderCol(context)),
              ),
              child: MarkdownBody(
                data: cleanGitHubMarkdown(md),
                selectable: true,
              ),
            );
          },
        ),
      ],
    );
  }

  void _openImage(String name, Object? url) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(name)),
          body: InteractiveViewer(
            maxScale: 8,
            child: Center(
              child: Image.network(
                (url ?? '').toString(),
                errorBuilder: (_, __, ___) =>
                    const Text('Could not load image'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openFile(String name, String path, String sha) async {
    String? content;
    final ok = await runAction(context, () async {
      content = await _gh.getFileContent(_owner, _name, path, ref: _branch);
    });
    if (!ok || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CodeViewerScreen(
          fileName: name,
          content: content!,
          github: _gh,
          owner: _owner,
          repo: _name,
          path: path,
          sha: sha,
          branch: _branch,
        ),
      ),
    );
    if (mounted) setState(_loadAll);
  }

  Future<void> _openUpload({bool newFile = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UploadScreen(
          github: _gh,
          owner: _owner,
          repo: _name,
          folder: _currentPath,
          branch: _branch,
          newFile: newFile,
        ),
      ),
    );
    if (mounted) setState(_loadAll);
  }

  Widget _errorView(Object? error) =>
      ErrorView(error: error, onRetry: () => setState(_loadAll));

  Widget _buildIssuesPrsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _issues,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        if (snapshot.hasError) return _errorView(snapshot.error);
        final items = snapshot.data ?? [];
        if (items.isEmpty) {
          return Center(
            child: Text('No open issues or PRs',
                style: TextStyle(color: AppColors.subtext(context))),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            final isPr = item['pull_request'] != null;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: Icon(
                isPr ? Icons.call_split_rounded : Icons.adjust_rounded,
                color: isPr ? AppColors.orange : AppColors.issuePurple,
              ),
              title: Text(
                (item['title'] ?? '').toString(),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppColors.text(context),
                ),
              ),
              subtitle: Text(
                '#${item['number']} • ${item['state']}',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.subtext(context),
                ),
              ),
              onTap: isPr
                  ? () async {
                      await Navigator.push(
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
                      if (mounted) setState(_loadAll);
                    }
                  : () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => IssueScreen(
                            github: _gh,
                            owner: _owner,
                            repo: _name,
                            number: item['number'] as int,
                          ),
                        ),
                      );
                      if (mounted) setState(_loadAll);
                    },
            );
          },
        );
      },
    );
  }

  Widget _buildCommitsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _commits,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        if (snapshot.hasError) return _errorView(snapshot.error);
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return Center(
            child: Text('No commits found',
                style: TextStyle(color: AppColors.subtext(context))),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg =
                (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return ListTile(
              tileColor: AppColors.surface(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onTap: () => _openDetail(
                  shortSha,
                  (c['commit']?['message'] ?? '').toString(),
                  c['html_url']),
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
      future: _releases,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        if (snapshot.hasError) return _errorView(snapshot.error);
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return Center(
            child: Text('No releases published',
                style: TextStyle(color: AppColors.subtext(context))),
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
              onTap: () => _openDetail(
                  (r['tag_name'] ?? 'Release').toString(),
                  (r['body'] ?? 'No release notes').toString(),
                  r['html_url']),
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
