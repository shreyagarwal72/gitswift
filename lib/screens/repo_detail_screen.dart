import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../utils/markdown_helper.dart';
import '../widgets/common.dart';
import 'actions_screen.dart';
import 'code_viewer_screen.dart';
import 'pr_detail_screen.dart';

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
  late Future<List<Map<String, dynamic>>> _contents;
  late Future<String> _readme;
  late Future<List<Map<String, dynamic>>> _issues;
  late Future<List<Map<String, dynamic>>> _commits;
  late Future<List<Map<String, dynamic>>> _releases;

  String get _owner => widget.repo.owner;
  String get _name => widget.repo.name;

  void _loadAll() {
    _openPath(_currentPath);
    _readme = _gh.getRepoReadme(_owner, _name)..ignore();
    _issues = _gh.getIssues(_owner, _name)..ignore();
    _commits = _gh.getCommits(_owner, _name)..ignore();
    _releases = _gh.getReleases(_owner, _name)..ignore();
  }

  void _openPath(String path) {
    _currentPath = path;
    _contents = _gh.getRepoContents(_owner, _name, path: path)..ignore();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _gh = widget.github ?? GitHubService();
    _loadAll();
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
            onPressed: _uploadFile,
            icon: const Icon(Icons.upload_file_rounded),
          ),
          IconButton(
            tooltip: 'Star',
            onPressed: () => runAction(
              context,
              () => _gh.starRepo(_owner, _name),
              success: 'Starred repository',
            ),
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
                ...files.map((f) {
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
                        : () => _openFile(name, path, sha),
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

  Future<void> _openFile(String name, String path, String sha) async {
    String? content;
    final ok = await runAction(context, () async {
      content = await _gh.getFileContent(_owner, _name, path);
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
        ),
      ),
    );
    if (mounted) setState(_loadAll);
  }

  Future<void> _uploadFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result == null || result.files.single.path == null) return;
    if (!mounted) return;
    final file = File(result.files.single.path!);
    final name = result.files.single.name;
    final targetPath = _currentPath.isEmpty ? name : '$_currentPath/$name';

    final ok = await runAction(context, () async {
      final String content;
      try {
        content = utf8.decode(await file.readAsBytes());
      } on FormatException {
        throw const FormatException('Only UTF-8 text files can be uploaded.');
      }
      // No sha: GitHub rejects the upload if the file already exists.
      await _gh.updateFileContent(
        owner: _owner,
        repo: _name,
        path: targetPath,
        content: content,
        message: 'Upload $name via GitSwift',
      );
    }, success: 'Uploaded $name!');
    if (ok && mounted) setState(_loadAll);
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
                  : null,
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
