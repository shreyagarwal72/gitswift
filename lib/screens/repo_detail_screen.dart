import 'discussions_screen.dart';
import 'compare_screen.dart';
import 'create_pr_screen.dart';
import 'create_release_screen.dart';
import '../workspace/workspace_controller.dart';
import '../workspace/workspace_screen.dart';
import '../workspace/workspace_tab.dart';
import 'workflow_permissions_screen.dart';
import 'release_screen.dart';
import '../install/presentation/install_sheet.dart';
import 'repo_tools_screen.dart';
import 'package:flutter/widgets.dart';
import 'collaborators_screen.dart';
import 'repo_settings_screen.dart';
import '../ui/surface.dart';
import '../ui/colors.dart';
import '../ui/readme_view.dart';
import '../models/github_models.dart';
import '../services/downloads.dart';
import '../services/github_pr.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import 'link_list_screen.dart';
import '../ui/header.dart';
import '../ui/icons.dart';
import '../ui/net_image.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/share_urls.dart';
import '../widgets/common.dart';
import '../widgets/download_sheet.dart';
import '../widgets/file_menu.dart';
import '../widgets/share_actions.dart';
import '../widgets/dialogs.dart';
import 'issue_screen.dart';
import 'actions_screen.dart';
import 'code_viewer_screen.dart';
import 'pr_detail_screen.dart';
import 'upload_screen.dart';
import 'commit_screen.dart';
import '../ui/controls.dart';
import '../utils/time_ago.dart';
import '../widgets/paged_list.dart';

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
  late final PageController _pages;
  int _tab = 0;
  late GitHubService _gh;
  String _currentPath = '';
  String? _branch;
  bool _starred = false;
  String _filter = '';
  late Future<List<Map<String, dynamic>>> _contents;
  late Future<String> _readme;
  /// Raised to make the paged tabs load again.
  int _generation = 0;

  /// 0 Files, 1 README.
  int _codeView = 0;

  /// 0 All, 1 pull requests, 2 issues.
  int _kind = 0;

  /// 0 Open, 1 closed.
  int _state = 0;

  String? _defaultBranch;

  /// CI state per open PR number, filled in after the list shows.
  Map<int, String> _rollups = {};

  String get _owner => widget.repo.owner;
  String get _name => widget.repo.name;

  void _loadAll() {
    _openPath(_currentPath);
    _readme = _gh.getRepoReadme(_owner, _name, ref: _branch)..ignore();
    _generation++;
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
    _tab = widget.initialTab.clamp(0, 4);
    _pages = PageController(initialPage: _tab);
    _gh = widget.github ?? GitHubService();
    _loadAll();
    _gh.getRepo(_owner, _name).then((info) {
      if (mounted) {
        setState(() => _defaultBranch = info['default_branch']?.toString());
      }
    }).ignore();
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

  Future<void> _showFileFinder() async {
    var paths = <String>[];
    final ok = await runAction(context, () async {
      paths = await _gh.getRepoTree(_owner, _name,
          ref: _branch ?? _defaultBranch ?? 'HEAD');
    });
    if (!ok || !mounted) return;
    var query = '';
    final picked = await showGsSheet<String>(
      context,
      StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = query.trim().toLowerCase();
          final matches = (q.isEmpty
                  ? paths
                  : paths.where((p) => p.toLowerCase().contains(q)))
              .take(40)
              .toList();
          return ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.65),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GsInput(
                  hint: 'Filter files by path...',
                  onChanged: (v) => setSheet(() => query = v),
                ),
                const SizedBox(height: Gs.s),
                Flexible(
                  child: SingleChildScrollView(
                    child: GsGroup(
                      children: [
                        for (final p in matches)
                          GsRow(
                            glyph: GsGlyph.file,
                            title: p.split('/').last,
                            subtitle: p,
                            onTap: () => Navigator.pop(ctx, p),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      title: 'Find file',
    );
    if (picked == null || !mounted) return;
    await _openFile(picked.split('/').last, picked, '');
  }

  Future<void> _newIssue() async {
    final templates = await _gh.getIssueTemplates(_owner, _name);
    if (!mounted) return;
    Map<String, String>? picked;
    if (templates.isNotEmpty) {
      final g = Gs.of(context);
      picked = await showGsSheet<Map<String, String>>(
        context,
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Choose issue template', style: g.title),
              const SizedBox(height: 10),
              for (final t in templates)
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(t),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t['name'] ?? 'Template',
                            style: g.body.copyWith(fontWeight: FontWeight.w600)),
                        if ((t['about'] ?? '').isNotEmpty)
                          Text(
                            t['about']!,
                            style: g.caption.copyWith(color: g.muted),
                          ),
                      ],
                    ),
                  ),
                ),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(<String, String>{}),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text('Blank issue',
                      style: g.body.copyWith(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      );
      if (picked == null || !mounted) return;
    }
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
      base = _defaultBranch ??
          (await _gh.getRepo(_owner, _name))['default_branch'].toString();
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


  @override
  void dispose() {
    _pages.dispose();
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
            glyph: GsGlyph.upload,
            title: 'Upload file',
            onTap: () {
              Navigator.pop(context);
              _openUpload();
            },
          ),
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
          GsRow(
            glyph: GsGlyph.pr,
            title: 'New Pull Request',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                this.context,
                gsRoute(CreatePrScreen(
                  github: _gh,
                  owner: _owner,
                  repo: _name,
                  defaultBranch: _defaultBranch ?? '',
                  head: _branch == _defaultBranch ? '' : _branch ?? '',
                )),
              );
            },
          ),
          GsRow(
            glyph: GsGlyph.branch,
            title: 'Compare Branches',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                this.context,
                gsRoute(CompareScreen(
                  github: _gh,
                  owner: _owner,
                  repo: _name,
                  base: _defaultBranch ?? '',
                  head: _branch == _defaultBranch ? '' : _branch ?? '',
                )),
              );
            },
          ),
          GsRow(
            glyph: GsGlyph.release,
            title: 'New Release',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                this.context,
                gsRoute(CreateReleaseScreen(
                  github: _gh,
                  owner: _owner,
                  repo: _name,
                )),
              );
            },
          ),
          GsRow(
            glyph: GsGlyph.repo,
            title: 'Open in Workspace',
            onTap: () {
              Navigator.pop(context);
              final controller = WorkspaceController()
                ..openTab(
                  WorkspaceTab(
                    id: '$_owner/$_name:code',
                    title: _name,
                    kind: WorkspaceTabKind.code,
                    owner: _owner,
                    repo: _name,
                  ),
                );
              Navigator.push(
                this.context,
                gsRoute(WorkspaceScreen(
                  github: _gh,
                  controller: controller,
                )),
              );
            },
          ),
          GsRow(
            glyph: GsGlyph.branch,
            title: 'Workflow permissions',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                this.context,
                gsRoute(WorkflowPermissionsScreen(
                  github: _gh,
                  owner: _owner,
                  repo: _name,
                )),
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
    return GsPage(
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
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GsIconButton(GsGlyph.star,
                      label: _starred ? 'Unstar' : 'Star',
                      color: _starred ? Gs.accent : Colors.white,
                      onTap: _toggleStar),
                  GsIconButton(GsGlyph.more,
                      label: 'More', color: Colors.white, onTap: _showMenu),
                ],
              ),
              bottom: Align(
                alignment: Alignment.centerLeft,
                child: _branchChip(),
              ),
            ),
            const SizedBox(height: Gs.s),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gs.l),
              child: GsTabs(
                labels: tabs,
                selected: _tab,
                onChanged: (i) => _pages.animateToPage(i,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic),
              ),
            ),
            const SizedBox(height: Gs.s),
            Expanded(child: PageView(
        controller: _pages,
        onPageChanged: (i) => setState(() => _tab = i),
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

  /// Shows the branch being read; tap to switch, plus quick file finder.
  Widget _branchChip() => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(
            label: 'Switch branch',
            onTap: _pickBranch,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: Gs.m, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(Gs.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GsIcon(GsGlyph.branch, size: 18, color: Colors.white),
              const SizedBox(width: Gs.s),
              Flexible(
                child: Text(_branch ?? _defaultBranch ?? 'Default branch',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 4),
              const GsIcon(GsGlyph.chevronDown, size: 18, color: Colors.white),
            ],
          ),
        ),
          ),
          const SizedBox(width: Gs.s),
          GsIconButton(
            GsGlyph.search,
            label: 'Find file',
            color: Colors.white,
            onTap: _showFileFinder,
          ),
          GsIconButton(
            GsGlyph.person,
            label: 'Collaborators',
            color: Colors.white,
            onTap: () => Navigator.push(
              context,
              gsRoute(CollaboratorsScreen(
                github: _gh,
                owner: _owner,
                repo: _name,
              )),
            ),
          ),
          GsIconButton(
            GsGlyph.more,
            label: 'Repository settings',
            color: Colors.white,
            onTap: () async {
              final res = await Navigator.push(
                context,
                gsRoute(RepoSettingsScreen(
                  github: _gh,
                  repo: {
                    'owner': {'login': _owner},
                    'name': _name,
                    'description': widget.repo.description,
                    'private': false,
                  },
                )),
              );
              if (res == 'deleted' && mounted) {
                Navigator.of(context).pop();
              } else if (res == true && mounted) {
                setState(_loadAll);
              }
            },
          ),
        ],
      );

  Widget _buildCodeTab() {
    final g = Gs.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gs.l, Gs.s, Gs.l, Gs.l),
      children: [
        if (widget.repo.description.isNotEmpty)
          Text(widget.repo.description,
              style: g.body.copyWith(fontSize: Gs.fsLead, height: 1.4)),
        const SizedBox(height: Gs.m),
        GsSegmented(
          options: const ['Files', 'README'],
          selectedIndex: _codeView,
          onChanged: (i) => setState(() {
            _codeView = i;
            _filter = '';
          }),
        ),
        const SizedBox(height: Gs.s),
        if (_codeView == 0) ...[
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
          key: ValueKey('$_branch/$_currentPath/$_codeView'),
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
                  onRetry: () => setState(() => _openPath(_currentPath)));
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
        ] else
        FutureBuilder<String>(
          future: _readme,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const GsSkeleton(height: 160);
            }
            final md = snapshot.data ?? '';
            if (snapshot.hasError || md.isEmpty) {
              return const GsState('No README to show');
            }
            return RepaintBoundary(
              child: GsCard(
                child: ReadmeView(
                  markdown: md,
                  owner: _owner,
                  repo: _name,
                  branch: _branch ?? 'main',
                ),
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
          body: StatefulBuilder(
            builder: (ctx, setBox) {
              var dragY = 0.0;
              return GestureDetector(
                onVerticalDragUpdate: (d) => setBox(() {
                  dragY = (dragY + d.delta.dy).clamp(-400.0, 400.0);
                }),
                onVerticalDragEnd: (d) {
                  if (dragY.abs() > 90 ||
                      (d.primaryVelocity?.abs() ?? 0) > 600) {
                    Navigator.pop(ctx);
                  } else {
                    setBox(() => dragY = 0.0);
                  }
                },
                child: Transform.translate(
                  offset: Offset(0, dragY),
                  child: Transform.scale(
                    scale: (1.0 - (dragY.abs() / 600.0)).clamp(0.75, 1.0),
                    child: InteractiveViewer(
                      maxScale: 8,
                      child: Center(
                        child: GsNetImage(
                          (url ?? '').toString(),
                          fit: BoxFit.contain,
                          fallback: const Text('Could not load image'),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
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

  static Color _ciColor(String? s) => switch (s) {
        'SUCCESS' => Gs.success,
        'FAILURE' || 'ERROR' => Gs.danger,
        _ => Gs.accent,
      };

  static String _ciLabel(String s) => switch (s) {
        'SUCCESS' => 'checks passing',
        'FAILURE' || 'ERROR' => 'checks failing',
        _ => 'checks running',
      };

  Widget _buildIssuesPrsTab() {
    final state = const ['open', 'closed'][_state];
    return PagedList<Map<String, dynamic>>(
      key: ValueKey('issues/$state/$_generation'),
      pageSize: 30,
      fetch: (page, _) =>
          _gh.getIssues(_owner, _name, state: state, page: page),
      where: (item) =>
          _kind == 0 || (item['pull_request'] != null) == (_kind == 1),
      empty: 'Nothing here',
      header: [
        GsSegmented(
          options: const ['All', 'PRs', 'Issues'],
          selectedIndex: _kind,
          onChanged: (i) => setState(() => _kind = i),
        ),
        const SizedBox(height: Gs.s),
        GsSegmented(
          options: const ['Open', 'Closed'],
          selectedIndex: _state,
          onChanged: (i) => setState(() => _state = i),
        ),
        const SizedBox(height: Gs.m),
      ],
      itemBuilder: _issueRow,
    );
  }

  Widget _issueRow(BuildContext context, Map<String, dynamic> item) {
    final isPr = item['pull_request'] != null;
    final number = (item['number'] as num).toInt();
    // CI results are only fetched for open pull requests.
    final ci = isPr && _state == 0 ? _rollups[number] : null;
    final author = (item['user']?['login'] ?? '').toString();
    final age = timeAgo(item['created_at']);
    return GsRow(
      card: true,
      glyph: isPr ? GsGlyph.pr : GsGlyph.issue,
      iconColor: isPr ? _ciColor(ci) : Gs.purple,
      title: (item['title'] ?? '').toString(),
      subtitle: [
        '#$number',
        if (author.isNotEmpty) author,
        if (age.isNotEmpty) age,
        if (ci != null) _ciLabel(ci),
      ].join(' • '),
      onTap: () async {
        await Navigator.push(
          context,
          gsRoute(isPr
              ? PrDetailScreen(
                  github: _gh,
                  owner: _owner,
                  repo: _name,
                  number: number,
                  title: (item['title'] ?? '').toString(),
                )
              : IssueScreen(
                  github: _gh, owner: _owner, repo: _name, number: number)),
        );
        if (mounted) setState(_loadAll);
      },
    );
  }

  Widget _buildCommitsTab() => PagedList<Map<String, dynamic>>(
        key: ValueKey('commits/$_branch/$_generation'),
        pageSize: 30,
        fetch: (page, _) =>
            _gh.getCommits(_owner, _name, sha: _branch, page: page),
        empty: 'No commits found',
        itemBuilder: (context, c) {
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
            onTap: () => Navigator.push(
              context,
              gsRoute(CommitScreen(
                  github: _gh, owner: _owner, repo: _name, sha: sha)),
            ),
          );
        },
      );

  Widget _buildReleasesTab() => PagedList<Map<String, dynamic>>(
        key: ValueKey('releases/$_generation'),
        pageSize: 30,
        fetch: (page, _) => _gh.getReleases(_owner, _name, page: page),
        empty: 'No releases published',
        itemBuilder: (context, r) {
          final tag = (r['tag_name'] ?? '').toString();
          final title = (r['name'] ?? '').toString();
          final assets = (r['assets'] as List? ?? const []);
          final hasApk = assets.any((a) =>
              a is Map &&
              (a['name'] ?? '').toString().toLowerCase().endsWith('.apk'));
          return GsCard(
            onTap: () => Navigator.of(context).push(gsRoute(ReleaseScreen(
              github: _gh,
              owner: _owner,
              repo: _name,
              tag: tag.isEmpty ? 'latest' : tag,
            ))),
            child: Row(
              children: [
                const GsIcon(GsGlyph.release, color: Gs.success),
                const SizedBox(width: Gs.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.isEmpty ? (tag.isEmpty ? 'Release' : tag) : title,
                        style: Gs.of(context).title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (tag.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(tag, style: Gs.of(context).caption),
                      ],
                    ],
                  ),
                ),
                if (hasApk) ...[
                  const SizedBox(width: Gs.s),
                  GsButton(
                    'Install',
                    onTap: () => installFromRelease(
                      context,
                      github: _gh,
                      owner: _owner,
                      repo: _name,
                      release: r,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
}
