import 'package:flutter/material.dart';
import '../services/github_more.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'admin_screens.dart';
import 'api_list_screen.dart';

/// Your Projects (v2).
class ProjectsScreen extends StatelessWidget {
  final GitHubService github;

  const ProjectsScreen({super.key, required this.github});

  @override
  Widget build(BuildContext context) => ApiListScreen(
        onAdd: (c) async {
          final v =
              await askFields(c, 'New project', ['Title'], action: 'Create');
          if (v == null || v[0].isEmpty || !c.mounted) return;
          await runAction(c, () => github.createProject(v[0]),
              success: 'Project created');
        },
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

  Future<void> _add() async {
    final v = await askFields(context, 'Add to project',
        ['Draft title, or owner/repo#123 for an issue'],
        action: 'Add');
    if (v == null || v[0].isEmpty || !mounted) return;
    final m = RegExp(r'^([\w.-]+)/([\w.-]+)#(\d+)$').firstMatch(v[0]);
    final ok = await runAction(
        context,
        () => m == null
            ? widget.github.addDraftItem(widget.id, v[0])
            : widget.github
                .addIssueToProject(widget.id, m[1]!, m[2]!, int.parse(m[3]!)),
        success: 'Added');
    if (ok && mounted) _reload();
  }

  /// Edits any text, number, date or single select field of one item.
  Future<void> _editField(String itemId) async {
    List<Map<String, dynamic>> fields;
    try {
      fields = await widget.github.getProjectFields(widget.id);
    } catch (e) {
      if (mounted) showGsToast(context, friendlyError(e), error: true);
      return;
    }
    if (!mounted) return;
    final name = await pickOne(context, 'Edit field',
        [for (final f in fields) f['name'].toString()]);
    if (name == null || !mounted) return;
    final field = fields.firstWhere((f) => f['name'] == name);
    final Map<String, dynamic> value;
    if (field['dataType'] == 'SINGLE_SELECT') {
      final options = field['options'] as List;
      final pick = await pickOne(
          context, name, [for (final o in options) o['name'].toString()]);
      if (pick == null) return;
      value = {
        'singleSelectOptionId':
            options.firstWhere((o) => o['name'] == pick)['id']
      };
    } else {
      final type = field['dataType'];
      final v = await askFields(
          context, name, [type == 'DATE' ? 'YYYY-MM-DD' : 'Value']);
      if (v == null || v[0].isEmpty || !mounted) return;
      if (type == 'NUMBER') {
        final n = num.tryParse(v[0]);
        if (n == null) {
          showGsToast(context, 'Enter a number.', error: true);
          return;
        }
        value = {'number': n};
      } else {
        value = {type == 'DATE' ? 'date' : 'text': v[0]};
      }
    }
    if (!mounted) return;
    final ok = await runAction(context,
        () => widget.github.setProjectField(widget.id, itemId, field['id'], value),
        success: 'Saved');
    if (ok && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'Project',
        actions: [
          GsIconButton(GsGlyph.add, label: 'Add item', onTap: _add),
        ],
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
                    Text('Hold an item to edit its fields',
                        style: Gs.of(context).caption),
                    GsGroup(label: '${e.key} (${e.value.length})', children: [
                      for (final i in e.value)
                        GestureDetector(
                          onLongPress: () => _editField(i['id'].toString()),
                          child: GsRow(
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
