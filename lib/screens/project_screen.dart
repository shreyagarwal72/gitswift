import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'api_list_screen.dart';

/// Your Projects (v2).
class ProjectsScreen extends StatelessWidget {
  final GitHubService github;

  const ProjectsScreen({super.key, required this.github});

  @override
  Widget build(BuildContext context) => ApiListScreen(
        title: 'Projects',
        empty: 'No projects',
        load: github.getProjectList,
        row: (c, p) => apiRow(p['title'].toString(),
            subtitle: [
              if (p['closed'] == true) 'Closed',
              if ((p['shortDescription'] ?? '').toString().isNotEmpty)
                p['shortDescription'].toString(),
            ].join(' · '),
            glyph: GsGlyph.work,
            onTap: () => Navigator.push(
                c,
                gsRoute(ProjectScreen(
                    github: github, id: p['id'].toString())))),
      );
}

/// A project board: items grouped by Status. Tap an item to move it.
class ProjectScreen extends StatefulWidget {
  final GitHubService github;
  final String id;

  const ProjectScreen({super.key, required this.github, required this.id});

  @override
  State<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends State<ProjectScreen> {
  late Future<Map<String, dynamic>> _future = widget.github.getProject(widget.id);

  void _reload() =>
      setState(() => _future = widget.github.getProject(widget.id));

  Future<void> _move(Map<String, dynamic> project, Map<String, dynamic> item) async {
    final field = project['field'];
    if (field is! Map || field['options'] is! List) {
      showGsToast(context, 'This project has no Status field to move items in.');
      return;
    }
    final options = [
      for (final o in field['options'] as List) Map<String, dynamic>.from(o as Map)
    ];
    final content = item['content'] as Map?;
    final url = content?['url']?.toString();
    final choice = await showGsSheet<Object>(
      context,
      Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Move to', style: Gs.of(sheet).heading),
            const SizedBox(height: Gs.m),
            for (final o in options) ...[
              GsButton(o['name'].toString(),
                  primary: false, onTap: () => Navigator.pop(sheet, o)),
              const SizedBox(height: Gs.s),
            ],
            if (url != null)
              GsButton('Open item', onTap: () => Navigator.pop(sheet, url)),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice is String) {
      openLink(choice);
      return;
    }
    final option = choice as Map<String, dynamic>;
    final ok = await runAction(
        context,
        () => widget.github.moveProjectItem(project['id'].toString(),
            item['id'].toString(), field['id'].toString(), option['id'].toString()),
        success: 'Moved to ${option['name']}');
    if (ok && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'Project',
        body: GsRefresh(
          onRefresh: () async => _reload(),
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snapshot) {
              const pad = EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40);
              if (snapshot.connectionState == ConnectionState.waiting) {
                return ListView(padding: pad, children: const [
                  GsSkeleton(height: 80),
                  SizedBox(height: Gs.s),
                  GsSkeleton(height: 80),
                ]);
              }
              if (snapshot.hasError) {
                return ListView(padding: pad, children: [
                  GsState(friendlyError(snapshot.error), onRetry: _reload),
                ]);
              }
              final p = snapshot.data!;
              final items = [
                for (final i in (p['items']['nodes'] as List))
                  Map<String, dynamic>.from(i as Map)
              ];
              final groups = <String, List<Map<String, dynamic>>>{};
              for (final o in (p['field']?['options'] as List? ?? const [])) {
                groups[o['name'].toString()] = [];
              }
              for (final i in items) {
                final status = (i['status']?['name'] ?? 'No status').toString();
                groups.putIfAbsent(status, () => []).add(i);
              }
              return ListView(padding: pad, children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: Gs.m),
                  child: Text(p['title'].toString(), style: Gs.of(context).heading),
                ),
                for (final e in groups.entries)
                  if (e.value.isNotEmpty) ...[
                    GsGroup(label: '${e.key} (${e.value.length})', children: [
                      for (final i in e.value)
                        GsRow(
                          glyph: GsGlyph.issue,
                          title: (i['content']?['title'] ?? 'Untitled').toString(),
                          subtitle: [
                            if (i['content']?['repository'] != null)
                              i['content']['repository']['nameWithOwner'],
                            if (i['content']?['number'] != null)
                              '#${i['content']['number']}',
                          ].join(' '),
                          onTap: () => _move(p, i),
                        ),
                    ]),
                    const SizedBox(height: Gs.l),
                  ],
              ]);
            },
          ),
        ),
      );
}
