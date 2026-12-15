import 'package:flutter/widgets.dart';
import '../services/device_prefs.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/extra_components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/text_input.dart';
import '../ui/theme.dart';
import '../widgets/common.dart';

class CollaboratorsScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  const CollaboratorsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
  });

  @override
  State<CollaboratorsScreen> createState() => _CollaboratorsScreenState();
}

class _CollaboratorsScreenState extends State<CollaboratorsScreen> {
  List<Map<String, dynamic>> _collaborators = [];
  List<Map<String, dynamic>> _invitations = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.github.getCollaborators(widget.owner, widget.repo),
        widget.github.getPendingInvitations(widget.owner, widget.repo)
            .catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (mounted) {
        setState(() {
          _collaborators = results[0];
          _invitations = results[1];
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not load collaborators';
          _loading = false;
        });
      }
    }
  }

  Future<void> _addCollaborator() async {
    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> results = [];
    String selectedPerm = 'push';
    bool searching = false;

    await showGsSheet<void>(
      context,
      title: 'Add collaborator',
      child: StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> doSearch() async {
            final q = searchCtrl.text.trim();
            if (q.isEmpty) return;
            setSheet(() => searching = true);
            try {
              final users = await widget.github.searchUsers(q);
              setSheet(() {
                results = users.take(8).toList();
                searching = false;
              });
            } catch (_) {
              setSheet(() => searching = false);
            }
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: GsTextField(
                        controller: searchCtrl,
                        hint: 'Search GitHub username...',
                        onSubmitted: (_) => doSearch(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GsButton(label: 'Search', size: GsButtonSize.sm, onPressed: doSearch),
                  ],
                ),
                const SizedBox(height: 10),
                GsSegmented<String>(
                  value: selectedPerm,
                  onChanged: (v) => setSheet(() => selectedPerm = v),
                  items: const [
                    GsSegment(value: 'pull', label: 'Read'),
                    GsSegment(value: 'push', label: 'Write'),
                    GsSegment(value: 'maintain', label: 'Maintain'),
                    GsSegment(value: 'admin', label: 'Admin'),
                  ],
                ),
                const SizedBox(height: 12),
                if (searching)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: GsSpinner()),
                  )
                else
                  ...results.map((u) {
                    final login = (u['login'] ?? '').toString();
                    final avatar = (u['avatar_url'] ?? '').toString();
                    return GsTap(
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        GsHaptics.tap();
                        final ok = await runAction(
                          context,
                          'Invited $login ($selectedPerm)',
                          () => widget.github.addCollaborator(
                            widget.owner,
                            widget.repo,
                            login,
                            permission: selectedPerm,
                          ),
                        );
                        if (ok) _load();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            GsAvatar(url: avatar, name: login, size: 32),
                            const SizedBox(width: 10),
                            Expanded(child: Text(login, style: GsText.bodyStrong)),
                            GsIcon(GsIcons.plus, size: 16, color: AppTheme.accentColor(ctx)),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
  }

  Future<void> _remove(String login) async {
    final sure = await gsConfirm(
      context,
      'Remove $login?',
      message: 'They will lose access to ${widget.owner}/${widget.repo}.',
      confirm: 'Remove',
    );
    if (!sure || !mounted) return;
    final ok = await runAction(
      context,
      'Removed $login',
      () => widget.github.removeCollaborator(widget.owner, widget.repo, login),
    );
    if (ok) _load();
  }

  String _roleOf(Map<String, dynamic> c) {
    final role = (c['role_name'] ?? '').toString();
    if (role.isNotEmpty) return role;
    final perms = c['permissions'] as Map?;
    if (perms?['admin'] == true) return 'admin';
    if (perms?['maintain'] == true) return 'maintain';
    if (perms?['push'] == true) return 'write';
    return 'read';
  }

  @override
  Widget build(BuildContext context) {
    return GsScaffold(
      title: 'Collaborators',
      actions: [
        GsButton(
          label: 'Add',
          size: GsButtonSize.sm,
          onPressed: _addCollaborator,
        ),
      ],
      body: _loading
          ? const Center(child: GsSpinner())
          : _error != null
              ? GsEmptyState(
                  icon: GsIcons.alert,
                  title: _error!,
                  actionLabel: 'Retry',
                  onAction: _load,
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    if (_invitations.isNotEmpty) ...[
                      Text('Pending Invitations',
                          style: GsText.label.copyWith(color: GsColors.mutedOf(context))),
                      const SizedBox(height: 8),
                      GsCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < _invitations.length; i++) ...[
                              if (i > 0) const GsDivider(),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                child: Row(
                                  children: [
                                    GsAvatar(
                                      url: (_invitations[i]['invitee']?['avatar_url'] ?? '').toString(),
                                      name: (_invitations[i]['invitee']?['login'] ?? '?').toString(),
                                      size: 32,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (_invitations[i]['invitee']?['login'] ?? 'User').toString(),
                                            style: GsText.bodyStrong,
                                          ),
                                          Text(
                                            'Invited (${_invitations[i]['permissions'] ?? 'write'})',
                                            style: GsText.caption.copyWith(color: GsColors.mutedOf(context)),
                                          ),
                                        ],
                                      ),
                                    ),
                                    GsIconButton(
                                      icon: GsIcons.close,
                                      onPressed: () async {
                                        final id = _invitations[i]['id'] as int?;
                                        if (id == null) return;
                                        final ok = await runAction(
                                          context,
                                          'Invitation cancelled',
                                          () => widget.github.cancelInvitation(widget.owner, widget.repo, id),
                                        );
                                        if (ok) _load();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Text('Collaborators (${_collaborators.length})',
                        style: GsText.label.copyWith(color: GsColors.mutedOf(context))),
                    const SizedBox(height: 8),
                    if (_collaborators.isEmpty)
                      const GsEmptyState(
                        icon: GsIcons.user,
                        title: 'No collaborators yet',
                        subtitle: 'Tap Add to invite contributors to this repository.',
                      )
                    else
                      GsCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < _collaborators.length; i++) ...[
                              if (i > 0) const GsDivider(),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                child: Row(
                                  children: [
                                    GsAvatar(
                                      url: (_collaborators[i]['avatar_url'] ?? '').toString(),
                                      name: (_collaborators[i]['login'] ?? '?').toString(),
                                      size: 34,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        (_collaborators[i]['login'] ?? '').toString(),
                                        style: GsText.bodyStrong,
                                      ),
                                    ),
                                    GsStatusPill(label: _roleOf(_collaborators[i])),
                                    const SizedBox(width: 6),
                                    GsIconButton(
                                      icon: GsIcons.trash,
                                      onPressed: () => _remove(
                                          (_collaborators[i]['login'] ?? '').toString()),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}
