import 'package:flutter/widgets.dart';
import '../screens/actions_screen.dart';
import '../screens/create_release_screen.dart';
import '../screens/detail_screen.dart' show openUrl;
import '../screens/insights_screen.dart';
import '../screens/project_screen.dart';
import '../screens/wiki_screen.dart';
import '../screens/workflow_permissions_screen.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import 'workspace_controller.dart';
import 'workspace_tab.dart';

/// 100% native, Gs-styled GitHub web-style multi-tab workspace.
/// Uses GitSwift's existing design system by default, with an optional
/// toggleable WebView/browser mode (off by default).
class WorkspaceScreen extends StatefulWidget {
  final GitHubService github;
  final WorkspaceController controller;

  const WorkspaceScreen({
    super.key,
    required this.github,
    required this.controller,
  });

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  static const _sections = <(String, WorkspaceTabKind)>[
    ('Code', WorkspaceTabKind.code),
    ('Issues', WorkspaceTabKind.issues),
    ('Pull requests', WorkspaceTabKind.pulls),
    ('Actions', WorkspaceTabKind.actions),
    ('Projects', WorkspaceTabKind.projects),
    ('Wiki', WorkspaceTabKind.wiki),
    ('Insights', WorkspaceTabKind.insights),
    ('Releases', WorkspaceTabKind.releases),
    ('Settings', WorkspaceTabKind.settings),
  ];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _openSection(WorkspaceTab tab) {
    final gh = widget.github;
    if (widget.controller.webViewEnabled) {
      openUrl(tab.toGithubUrl().toString());
      return;
    }
    Widget? page;
    switch (tab.kind) {
      case WorkspaceTabKind.actions:
        page = ActionsScreen(github: gh, owner: tab.owner, repo: tab.repo);
      case WorkspaceTabKind.insights:
        page = InsightsScreen(github: gh, owner: tab.owner, repo: tab.repo);
      case WorkspaceTabKind.wiki:
        page = WikiScreen(github: gh, owner: tab.owner, repo: tab.repo);
      case WorkspaceTabKind.projects:
        page = ProjectsScreen(github: gh);
      case WorkspaceTabKind.releases:
        page = CreateReleaseScreen(github: gh, owner: tab.owner, repo: tab.repo);
      case WorkspaceTabKind.settings:
        page = WorkflowPermissionsScreen(
          github: gh,
          owner: tab.owner,
          repo: tab.repo,
        );
      default:
        openUrl(tab.toGithubUrl().toString());
        return;
    }
    Navigator.of(context).push(gsRoute(page));
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final c = widget.controller;
    final active = c.activeTab;

    return GsScaffold(
      title: c.fullscreen
          ? ''
          : (active != null ? active.fullName : 'Workspace'),
      actions: [
        if (active != null)
          GestureDetector(
            onTap: () => c.toggleBookmark(active),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: GsIcon(
                GsGlyph.star,
                size: 18,
                color: c.isBookmarked(active) ? const Color(0xFFF59E0B) : g.muted,
              ),
            ),
          ),
        GestureDetector(
          onTap: () => c.setWebViewEnabled(!c.webViewEnabled),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              c.webViewEnabled ? 'Web' : 'Native',
              style: g.caption.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
      body: Column(
        children: [
          if (!c.fullscreen && c.tabs.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  for (var i = 0; i < c.tabs.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => c.selectTab(i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: i == c.activeIndex
                                ? g.surface
                                : const Color(0x00000000),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(c.tabs[i].title, style: g.caption),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => c.closeTab(i),
                                child: const GsIcon(GsGlyph.close, size: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (!c.fullscreen && active != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  for (final (label, kind) in _sections)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: GestureDetector(
                        onTap: () {
                          final next = active.copyWith(
                            id: '${active.fullName}:${kind.name}',
                            title: label,
                            kind: kind,
                          );
                          c.openTab(next);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            label,
                            style: g.caption.copyWith(
                              fontWeight: active.kind == kind
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: active.kind == kind ? g.text : g.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: active == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No workspace tabs open.\nOpen a repository to use the native GitHub layout.',
                        textAlign: TextAlign.center,
                        style: g.body.copyWith(color: g.muted),
                      ),
                    ),
                  )
                : ListView(
                    padding: EdgeInsets.all(c.desktopDensity ? 10 : 16),
                    children: [
                      GsCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(active.fullName, style: g.heading),
                            const SizedBox(height: 6),
                            Text(
                              'Mode: ${c.webViewEnabled ? "Optional WebView / Browser" : "Native GitHub Layout"}',
                              style: g.caption.copyWith(color: g.muted),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              active.toGithubUrl().toString(),
                              style: g.caption,
                            ),
                            const SizedBox(height: 12),
                            GsButton(
                              c.webViewEnabled
                                  ? 'Open ${active.title} in Browser'
                                  : 'Open ${active.title}',
                              onTap: () => _openSection(active),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Compact desktop density', style: g.body),
                                GsToggle(
                                  value: c.desktopDensity,
                                  onChanged: c.setDesktopDensity,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Fullscreen mode', style: g.body),
                                GsToggle(
                                  value: c.fullscreen,
                                  onChanged: (_) => c.toggleFullscreen(),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
