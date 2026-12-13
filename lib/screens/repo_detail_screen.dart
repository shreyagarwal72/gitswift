import 'discussions_screen.dart';
import 'repo_tools_screen.dart';
import 'package:flutter/material.dart';
import '../ui/readme_view.dart';
import '../models/github_models.dart';
import '../services/downloads.dart';
import '../services/github_pr.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import 'link_list_screen.dart';
import '../ui/header.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/share_urls.dart';
import '../widgets/common.dart';
import '../widgets/download_sheet.dart';
import '../widgets/file_menu.dart';
import '../widgets/share_actions.dart';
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

  /// 0 Code, 1 Issues and PRs, 2 Commits, 3 Releases, 4 Actions.
  final int initialTab;
  final String? initialBranch;
  final String initialPath;

  const RepoDetailScreen({
    super.key,
    required this.repo,
    this.github,
    this.initialTab = 0,
    this.initialBranch,
    this.initialPath = '',
  });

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

  /// CI state per open PR number, filled in after the list shows.
  Map<int, String> _rollups = {};

  String get _owner => widget.repo.owner;
  String get _name => widget.repo.name;

  void _loadAll() {
    _openPath(_currentPath);
    _readme = _gh.getRepoReadme(_owner, _name, ref: _branch)..ignore();
    _issues = _gh.getIssues(_owner, _name)..ignore();
    _commits = _gh.getCommits(_owner, _name, sha: _branch)..ignore();
    _releases = _gh.getReleases(_owner, _name)..ignore();
    _loadRollups();
  }

  /// Best effort: the list works without CI dots (no token, no checks).
  Future<void> _loadRollups() async {
    try {
      final r = await _gh.getOpenPrRollups(_owner, _name);
      if (mounted) setState(() => _rollups = r);
    } catch (_) {}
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
    _branch = widget.initialBranch;
    _currentPath = widget.initialPath;
    _tabController = TabController(
        length: 5,
        vsync: this,
        initialIndex: widget.initialTab.clamp(0, 4))
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _gh = widget.github ?? GitHubService();
    _loadAll();
    _gh.isStarred(_owner, _name).then((v) {
      if (mounted) setState(() => _starred = v);
    }).ignore();
  }

  Future<void> _toggleStar() async {
    final next = !_starred;
    final ok = await runQueued(
      context,
      'star',
      {'owner': _owner, 'repo': _name, 'star': next},
      () => next ? _gh.starRepo(_owner, _name) : _gh.unstarRepo(_owner, _name),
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
    final picked = await showGsSheet<String>(
      context,
      ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6),
        child: SingleChildScrollView(
          child: GsGroup(
            children: [
              for (final b in branches)
                GsRow(
                  glyph: GsGlyph.branch,
                  iconColor: b['name'] == _branch ? Gs.accent : null,
                  title: b['name'].toString(),
                  onTap: () => Navigator.pop(context, b['name'].toString()),
                ),
            ],
          ),
        ),
      ),
      title: 'Switch branch',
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
    final ok = await runQueued(
      context,
      'issue',
      {
        'owner': _owner,
        'repo': _name,
        'title': input.title,
        'body': input.body,
      },
      () => _gh.createIssue(_owner, _name, input.title, input.body),
      success: 'Issue created',
    );
    if (ok && mounted) setState(_loadAll);
  }

  Future<void> _newPr() async {
    if (_branch == null) {
      showGsToast(context, 'Pick your source branch with the branch button first.');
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
      gsRoute(
        DetailScreen(
            title: title, body: body, url: (url ?? '').toString()),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showMenu() {
    showGsSheet(
      context,
      ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.6),
          child: SingleChildScrollView(child: GsGroup(
        children: [
          GsRow(
            glyph: GsGlyph.northEast,
            title: 'Share',
            onTap: () {
              Navigator.pop(context);
              showShareSheet(
                  this.context, GitHubUrls(_gh.apiBase).repo(_owner, _name),
                  title: _name);
            },
          ),
          GsRow(
            glyph: GsGlyph.folder,
            title: 'Download ZIP',
            subtitle: _branch ?? 'Default branch',
            onTap: () {
              Navigator.pop(context);
              startDownload(this.context, _gh,
                  DownloadRequest.zip(_gh.apiBase, _owner, _name, _branch));
            },
          ),
          GsRow(
            glyph: GsGlyph.noteAdd,
            title: 'New file',
            onTap: () {
              Navigator.pop(context);
              _openUpload(newFile: true);
            },
          ),
          GsRow(
            glyph: GsGlyph.issue,
            title: 'New issue',
            onTap: () {
              Navigator.pop(context);
              _newIssue();
            },
          ),
          GsRow(
            glyph: GsGlyph.pr,
            title: 'New pull request',
            onTap: () {
              Navigator.pop(context);
              _newPr();
            },
          ),
          GsRow(
            glyph: GsGlyph.eye,
            title: 'Watch',
            onTap: () {
              Navigator.pop(context);
              runAction(this.context, () => _gh.watchRepo(_owner, _name),
                  success: 'Watching');
            },
          ),
          GsRow(
            glyph: GsGlyph.branch,
            title: 'Fork',
            onTap: () {
              Navigator.pop(context);
              runAction(this.context, () => _gh.forkRepo(_owner, _name),
                  success: 'Fork started');
            },
          ),
          GsRow(
            glyph: GsGlyph.check,
            title: 'Milestones',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                this.context,
                gsRoute(LinkListScreen(
                  title: 'Milestones',
                  glyph: GsGlyph.check,
                  items: _gh.getMilestones(_owner, _name),
                )),
              );
            },
          ),
          GsRow(
            glyph: GsGlyph.addComment,
            title: 'Discussions',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                this.context,
                gsRoute(DiscussionsScreen(
                    github: _gh, owner: _owner, repo: _name)),
              );
            },
          ),
          GsRow(
            glyph: GsGlyph.code,
            title: 'Repository tools',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                this.context,
                gsRoute(RepoToolsScreen(
                    github: _gh, owner: _owner, repo: _name)),
              );
            },
          ),
        ],
      ))),
      title: _name,
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    const tabs = ['Code', 'PRs & Issues', 'Commits', 'Releases', 'Actions'];
    return Scaffold(
      backgroundColor: g.bg,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            GsHeader(
              title: widget.repo.name,
              subtitle: widget.repo.owner,
              leading: GsIconButton(GsGlyph.back,
                  label: 'Back',
                  color: Colors.white,
                  onTap: () => Navigator.maybePop(context)),
              bottom: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  GsIconButton(GsGlyph.upload,
                      label: 'Upload file',
                      color: Colors.white,
                      onTap: _openUpload),
                  GsIconButton(GsGlyph.star,
                      label: _starred ? 'Unstar' : 'Star',
                      color: _starred ? Gs.accent : Colors.white,
                      onTap: _toggleStar),
                  GsIconButton(GsGlyph.branch,
                      label: 'Branch',
                      color: Colors.white,
                      onTap: _pickBranch),
                  GsIconButton(GsGlyph.more,
                      label: 'More', color: Colors.white, onTap: _showMenu),
                ],
              ),
            ),
            const SizedBox(height: Gs.s),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gs.l),
              child: GsTabs(
                labels: tabs,
                selected: _tabController.index,
                onChanged: _tabController.animateTo,
              ),
            ),
            const SizedBox(height: Gs.s),
            Expanded(child: TabBarView(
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
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildCodeTab() {
    final g = Gs.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gs.l, Gs.s, Gs.l, Gs.l),
      children: [
        if (widget.repo.description.isNotEmpty)
          Text(widget.repo.description,
              style: g.body.copyWith(fontSize: 15, height: 1.4)),
        const SizedBox(height: Gs.l),
        Text('Files', style: g.heading),
        const SizedBox(height: Gs.s),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Pressable(
                onTap: () => setState(() => _openPath('')),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_name,
                      style: g.caption.copyWith(
                          color: g.accentText, fontWeight: FontWeight.w700)),
                ),
              ),
              if (_currentPath.isNotEmpty)
                for (final (i, part) in _currentPath.split('/').indexed)
                  Pressable(
                    onTap: () => setState(() => _openPath(
                        _currentPath.split('/').take(i + 1).join('/'))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(' / $part', style: g.caption),
                    ),
                  ),
            ],
          ),
        ),
        GsInput(
          key: ValueKey('$_branch/$_currentPath'),
          hint: 'Filter this folder',
          onChanged: (v) => setState(() => _filter = v.toLowerCase()),
        ),
        const SizedBox(height: Gs.m),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _contents,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Column(children: const [
                GsSkeleton(height: 52),
                SizedBox(height: Gs.s),
                GsSkeleton(height: 52),
                SizedBox(height: Gs.s),
                GsSkeleton(height: 52),
              ]);
            }
            if (snapshot.hasError) {
              return GsState(friendlyError(snapshot.error),
                  onRetry: () => setState(() => _openPath('')));
            }
            final files = snapshot.data ?? [];
            if (files.isEmpty) return const GsState('No files loaded.');
            return GsCard(
              child: Column(
                children: [
                  if (_currentPath.isNotEmpty)
                    GsRow(
                      glyph: GsGlyph.arrowUp,
                      iconColor: Gs.accent,
                      title: '.. ($_currentPath)',
                      mono: true,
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
                    return GsRow(
                      glyph: isDir ? GsGlyph.folder : GsGlyph.file,
                      iconColor: isDir ? Gs.accent : null,
                      title: name,
                      mono: true,
                      onTap: isDir
                          ? () => setState(() => _openPath(path))
                          : () => RegExp(r'\.(png|jpe?g|gif|webp|bmp)$',
                                      caseSensitive: false)
                                  .hasMatch(name)
                              ? _openImage(name, path, f['download_url'])
                              : _openFile(name, path, sha),
                    );
                  }),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: Gs.l),
        Text('README.md', style: g.heading),
        const SizedBox(height: Gs.s + 2),
        FutureBuilder<String>(
          future: _readme,
          builder: (context, snapshot) {
            final md = snapshot.data ??
                '# ${widget.repo.name}\n\n${widget.repo.description}';
            return GsCard(
              child: ReadmeView(
                markdown: md,
                owner: _owner,
                repo: _name,
                branch: _branch ?? 'main',
              ),
            );
          },
        ),
      ],
    );
  }

  void _openImage(String name, String path, Object? url) {
    Navigator.push(
      context,
      gsRoute(
        GsScaffold(
          title: name,
          actions: [
            Builder(
              builder: (context) => GsIconButton(
                GsGlyph.more,
                label: 'Share and download',
                onTap: () => showFileMenu(context,
                    github: _gh,
                    owner: _owner,
                    repo: _name,
                    path: path,
                    ref: _branch),
              ),
            ),
          ],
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
      gsRoute(
        CodeViewerScreen(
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
      gsRoute(
        UploadScreen(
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

  static Color _ciColor(String? s) => switch (s) {
        'SUCCESS' => const Color(0xFF22C55E),
        'FAILURE' || 'ERROR' => Gs.danger,
        _ => Gs.accent,
      };

  static String _ciLabel(String s) => switch (s) {
        'SUCCESS' => 'checks passing',
        'FAILURE' || 'ERROR' => 'checks failing',
        _ => 'checks running',
      };

  Widget _buildIssuesPrsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _issues,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.all(Gs.l),
            children: const [
              GsSkeleton(height: 64),
              SizedBox(height: Gs.s + 2),
              GsSkeleton(height: 64),
              SizedBox(height: Gs.s + 2),
              GsSkeleton(height: 64),
            ],
          );
        }
        if (snapshot.hasError) return _errorView(snapshot.error);
        final items = snapshot.data ?? [];
        if (items.isEmpty) {
          return Padding(padding: const EdgeInsets.all(Gs.l), child: GsState('No open issues or PRs'));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(Gs.l),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            final isPr = item['pull_request'] != null;
            final ci = isPr ? _rollups[item['number']] : null;
            return GsRow(
              card: true,
              glyph: isPr ? GsGlyph.pr : GsGlyph.issue,
              iconColor: isPr ? _ciColor(ci) : const Color(0xFF8B5CF6),
              title: (item['title'] ?? '').toString(),
              subtitle: '#${item['number']} • ${item['state']}'
                  '${ci == null ? '' : ' • ${_ciLabel(ci)}'}',
              onTap: isPr
                  ? () async {
                      await Navigator.push(
                        context,
                        gsRoute(PrDetailScreen(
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
                        gsRoute(IssueScreen(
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
          return ListView(
            padding: const EdgeInsets.all(Gs.l),
            children: const [
              GsSkeleton(height: 64),
              SizedBox(height: Gs.s + 2),
              GsSkeleton(height: 64),
              SizedBox(height: Gs.s + 2),
              GsSkeleton(height: 64),
            ],
          );
        }
        if (snapshot.hasError) return _errorView(snapshot.error);
        final commits = snapshot.data ?? [];
        if (commits.isEmpty) {
          return Padding(padding: const EdgeInsets.all(Gs.l), child: GsState('No commits found'));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(Gs.l),
          itemCount: commits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final c = commits[index];
            final msg =
                (c['commit']?['message'] ?? '').toString().split('\n').first;
            final sha = (c['sha'] ?? '').toString();
            final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
            return GsRow(
              card: true,
              glyph: GsGlyph.commit,
              iconColor: Gs.accent,
              title: msg,
              subtitle: shortSha,
              mono: true,
              onTap: () => _openDetail(
                  shortSha,
                  (c['commit']?['message'] ?? '').toString(),
                  c['html_url']),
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
          return ListView(
            padding: const EdgeInsets.all(Gs.l),
            children: const [
              GsSkeleton(height: 64),
              SizedBox(height: Gs.s + 2),
              GsSkeleton(height: 64),
              SizedBox(height: Gs.s + 2),
              GsSkeleton(height: 64),
            ],
          );
        }
        if (snapshot.hasError) return _errorView(snapshot.error);
        final releases = snapshot.data ?? [];
        if (releases.isEmpty) {
          return Padding(padding: const EdgeInsets.all(Gs.l), child: GsState('No releases published'));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(Gs.l),
          itemCount: releases.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final r = releases[index];
            return GsRow(
              card: true,
              glyph: GsGlyph.release,
              iconColor: const Color(0xFF22C55E),
              title: (r['name'] ?? r['tag_name'] ?? 'Release').toString(),
              subtitle: (r['tag_name'] ?? '').toString(),
              onTap: () => _openDetail(
                  (r['tag_name'] ?? 'Release').toString(),
                  (r['body'] ?? 'No release notes').toString(),
                  r['html_url']),
            );
          },
        );
      },
    );
  }
}
