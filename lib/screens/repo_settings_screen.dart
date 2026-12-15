import 'package:flutter/widgets.dart';
import '../services/device_prefs.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/text_input.dart';
import '../ui/theme.dart';
import '../widgets/common.dart';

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
    final ok = await runAction(context, 'Repository settings saved', () async {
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
    });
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
      title: 'Delete $full',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This permanently deletes the repository, issues, and all code. Type $full to confirm.',
              style: GsText.body.copyWith(color: GsColors.mutedOf(context)),
            ),
            const SizedBox(height: 12),
            GsTextField(controller: confirmCtrl, hint: full),
            const SizedBox(height: 14),
            GsButton(
              label: 'Delete repository',
              tone: GsButtonTone.danger,
              onPressed: () {
                if (confirmCtrl.text.trim() == full) {
                  Navigator.of(context).pop(true);
                } else {
                  gsSnack(context, 'Type $full exactly to confirm', isError: true);
                }
              },
            ),
          ],
        ),
      ),
    );
    confirmCtrl.dispose();
    if (confirmed != true || !mounted) return;
    final ok = await runAction(context, 'Repository deleted', () async {
      await widget.github.deleteRepo(_owner, _name);
    });
    if (ok && mounted) {
      Navigator.of(context).pop('deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor(context);
    return GsScaffold(
      title: 'Repository Settings',
      actions: [
        GsButton(
          label: _saving ? 'Saving...' : 'Save',
          size: GsButtonSize.sm,
          onPressed: _saving ? null : _save,
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text('General', style: GsText.label.copyWith(color: GsColors.mutedOf(context))),
          const SizedBox(height: 8),
          GsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Description', style: GsText.caption),
                const SizedBox(height: 6),
                GsTextField(controller: _desc, hint: 'Short repository description', maxLines: 2),
                const SizedBox(height: 12),
                Text('Website / Homepage', style: GsText.caption),
                const SizedBox(height: 6),
                GsTextField(controller: _homepage, hint: 'https://...'),
                const SizedBox(height: 12),
                Text('Topics (comma separated)', style: GsText.caption),
                const SizedBox(height: 6),
                GsTextField(controller: _topics, hint: 'flutter, android, gitswift'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Visibility & Features', style: GsText.label.copyWith(color: GsColors.mutedOf(context))),
          const SizedBox(height: 8),
          GsCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SwitchRow(
                  icon: GsIcons.lock,
                  title: 'Private repository',
                  subtitle: _isPrivate ? 'Only visible to collaborators' : 'Publicly visible on GitHub',
                  value: _isPrivate,
                  onChanged: _toggleVisibility,
                ),
                const GsDivider(),
                _SwitchRow(
                  icon: GsIcons.issue,
                  title: 'Issues',
                  subtitle: 'Enable issue tracking',
                  value: _hasIssues,
                  onChanged: (v) => setState(() => _hasIssues = v),
                ),
                const GsDivider(),
                _SwitchRow(
                  icon: GsIcons.book,
                  title: 'Wiki',
                  subtitle: 'Enable repository wiki',
                  value: _hasWiki,
                  onChanged: (v) => setState(() => _hasWiki = v),
                ),
                const GsDivider(),
                _SwitchRow(
                  icon: GsIcons.grid,
                  title: 'Projects',
                  subtitle: 'Enable repository projects',
                  value: _hasProjects,
                  onChanged: (v) => setState(() => _hasProjects = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Danger Zone', style: GsText.label.copyWith(color: GsColors.danger)),
          const SizedBox(height: 8),
          GsCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SwitchRow(
                  icon: GsIcons.archive,
                  title: 'Archive repository',
                  subtitle: 'Mark as read-only',
                  value: _archived,
                  onChanged: (v) => setState(() => _archived = v),
                ),
                const GsDivider(),
                GsTap(
                  onTap: _deleteRepo,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    child: Row(
                      children: [
                        GsIcon(GsIcons.trash, color: GsColors.danger, size: 18),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Delete this repository',
                                  style: GsText.bodyStrong.copyWith(color: GsColors.danger)),
                              Text('Permanently delete $_owner/$_name',
                                  style: GsText.caption.copyWith(color: GsColors.mutedOf(context))),
                            ],
                          ),
                        ),
                        GsIcon(GsIcons.chevronRight, color: accent, size: 16),
                      ],
                    ),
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

class _SwitchRow extends StatelessWidget {
  final GsIconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          GsIcon(icon, size: 18, color: GsColors.mutedOf(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GsText.bodyStrong),
                Text(subtitle, style: GsText.caption.copyWith(color: GsColors.mutedOf(context))),
              ],
            ),
          ),
          GsToggle(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
