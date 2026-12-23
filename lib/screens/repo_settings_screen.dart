import 'package:flutter/widgets.dart';
import '../services/device_prefs.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'workflow_permissions_screen.dart';

class RepoSettingsScreen extends StatefulWidget {
  final GitHubService github;
  final Map<String, dynamic> repo;
  const RepoSettingsScreen({super.key, required this.github, required this.repo});

  @override
  State<RepoSettingsScreen> createState() => _RepoSettingsScreenState();
}

class _RepoSettingsScreenState extends State<RepoSettingsScreen> {
  late TextEditingController _desc;
  late TextEditingController _homepage;
  late TextEditingController _topics;
  late bool _isPrivate;
  late bool _hasIssues;
  late bool _hasWiki;
  late bool _hasProjects;
  late bool _archived;
  bool _saving = false;

  String get _owner => widget.repo['owner']?['login'] ?? '';
  String get _name => widget.repo['name'] ?? '';

  @override
  void initState() {
    super.initState();
    _desc = TextEditingController(text: (widget.repo['description'] ?? '').toString());
    _homepage = TextEditingController(text: (widget.repo['homepage'] ?? '').toString());
    final rawTopics = (widget.repo['topics'] as List?)?.join(', ') ?? '';
    _topics = TextEditingController(text: rawTopics);
    _isPrivate = widget.repo['private'] == true;
    _hasIssues = widget.repo['has_issues'] != false;
    _hasWiki = widget.repo['has_wiki'] != false;
    _hasProjects = widget.repo['has_projects'] != false;
    _archived = widget.repo['archived'] == true;
  }

  @override
  void dispose() {
    _desc.dispose();
    _homepage.dispose();
    _topics.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    GsHaptics.tap();
    final ok = await runAction(context, () async {
      await widget.github.updateRepo(_owner, _name, {
        'description': _desc.text.trim(),
        'homepage': _homepage.text.trim(),
        'private': _isPrivate,
        'has_issues': _hasIssues,
        'has_wiki': _hasWiki,
        'has_projects': _hasProjects,
        'archived': _archived,
      });
      final topicList = _topics.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList();
      await widget.github.replaceTopics(_owner, _name, topicList);
    }, success: 'Repository settings saved');
    if (mounted) {
      setState(() => _saving = false);
      if (ok) Navigator.of(context).pop(true);
    }
  }

  Future<void> _toggleVisibility(bool v) async {
    final label = v ? 'Private' : 'Public';
    final sure = await gsConfirm(
      context,
      'Make $_owner/$_name $label?',
      message: v
          ? 'Only you and collaborators with access will be able to see this repository.'
          : 'Anyone on the internet will be able to see this repository.',
      confirm: 'Make $label',
    );
    if (sure && mounted) {
      GsHaptics.tap();
      setState(() => _isPrivate = v);
    }
  }

  Future<void> _deleteRepo() async {
    final confirmCtrl = TextEditingController();
    final full = '$_owner/$_name';
    final confirmed = await showGsSheet<bool>(
      context,
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Delete $full', style: Gs.of(context).title),
            const SizedBox(height: 8),
            Text(
              'This permanently deletes the repository, issues, and all code. Type $full to confirm.',
              style: Gs.of(context).body.copyWith(color: Gs.of(context).muted),
            ),
            const SizedBox(height: 12),
            GsInput(controller: confirmCtrl, hint: full),
            const SizedBox(height: 14),
            GsButton(
              'Delete repository',
              onTap: () {
                if (confirmCtrl.text.trim() == full) {
                  Navigator.of(context).pop(true);
                } else {
                  showGsToast(context, 'Type $full exactly to confirm');
                }
              },
            ),
          ],
        ),
      ),
    );
    confirmCtrl.dispose();
    if (confirmed != true || !mounted) return;
    final ok = await runAction(context, () async {
      await widget.github.deleteRepo(_owner, _name);
    }, success: 'Repository deleted');
    if (ok && mounted) {
      Navigator.of(context).pop('deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'Repository Settings',
      actions: [
        GsButton(
          _saving ? 'Saving...' : 'Save',
          onTap: _saving ? null : _save,
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text('General', style: g.caption.copyWith(color: g.muted)),
          const SizedBox(height: 8),
          GsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Description', style: g.caption),
                const SizedBox(height: 6),
                GsInput(controller: _desc, hint: 'Short repository description', maxLines: 2),
                const SizedBox(height: 12),
                Text('Website / Homepage', style: g.caption),
                const SizedBox(height: 6),
                GsInput(controller: _homepage, hint: 'https://...'),
                const SizedBox(height: 12),
                Text('Topics (comma separated)', style: g.caption),
                const SizedBox(height: 6),
                GsInput(controller: _topics, hint: 'flutter, android, gitswift'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Visibility & Features', style: g.caption.copyWith(color: g.muted)),
          const SizedBox(height: 8),
          GsGroupCard(
            children: [
              GsToggleRow(
                title: 'Private repository',
                value: _isPrivate,
                onChanged: _toggleVisibility,
              ),
              GsToggleRow(
                title: 'Issues',
                value: _hasIssues,
                onChanged: (v) => setState(() => _hasIssues = v),
              ),
              GsToggleRow(
                title: 'Wiki',
                value: _hasWiki,
                onChanged: (v) => setState(() => _hasWiki = v),
              ),
              GsToggleRow(
                title: 'Projects',
                value: _hasProjects,
                onChanged: (v) => setState(() => _hasProjects = v),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).push(
                  gsRoute(
                    WorkflowPermissionsScreen(
                      github: widget.github,
                      owner: _owner,
                      repo: _name,
                    ),
                  ),
                ),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  child: Row(
                    children: [
                      const GsIcon(GsGlyph.actions, size: 18),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Workflow permissions', style: g.body),
                            Text('GITHUB_TOKEN read/write & PR approvals',
                                style: g.caption.copyWith(color: g.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('Danger Zone', style: g.caption.copyWith(color: const Color(0xFFE53935))),
          const SizedBox(height: 8),
          GsGroupCard(
            children: [
              GsToggleRow(
                title: 'Archive repository',
                value: _archived,
                onChanged: (v) => setState(() => _archived = v),
              ),
              GestureDetector(
                onTap: _deleteRepo,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  child: Row(
                    children: [
                      const GsIcon(GsGlyph.close, color: Color(0xFFE53935), size: 18),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Delete this repository',
                                style: g.body.copyWith(color: const Color(0xFFE53935), fontWeight: FontWeight.w600)),
                            Text('Permanently delete $_owner/$_name',
                                style: g.caption.copyWith(color: g.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
