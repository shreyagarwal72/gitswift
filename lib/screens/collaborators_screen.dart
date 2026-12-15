import 'package:flutter/widgets.dart';
import '../services/device_prefs.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/extra_components.dart';
import '../ui/icons.dart';
import '../ui/net_image.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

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
    const perms = ['pull', 'push', 'maintain', 'admin'];
    const permLabels = ['Read', 'Write', 'Maintain', 'Admin'];
    var permIdx = 1;
    bool searching = false;

    await showGsSheet<void>(
      context,
      StatefulBuilder(
        builder: (ctx, setSheet) {
          final g = Gs.of(ctx);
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Add collaborator', style: g.title),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: GsInput(
                        controller: searchCtrl,
                        hint: 'Search GitHub username...',
                      ),
                    ),
                    const SizedBox(width: 8),
                    GsButton('Search', onTap: doSearch),
                  ],
                ),
                const SizedBox(height: 10),
                GsSegmented(
                  options: permLabels,
                  selectedIndex: permIdx,
                  onChanged: (i) => setSheet(() => permIdx = i),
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
                    final perm = perms[permIdx];
                    return GestureDetector(
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        GsHaptics.tap();
                        final ok = await runAction(
                          context,
                          () => widget.github.addCollaborator(
                            widget.owner,
                            widget.repo,
                            login,
                            permission: perm,
                          ),
                          success: 'Invited $login ($perm)',
                        );
                        if (ok) _load();
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            ClipOval(child: GsNetImage(avatar, width: 32, height: 32)),
                            const SizedBox(width: 10),
                            Expanded(child: Text(login, style: g.body.copyWith(fontWeight: FontWeight.w600))),
                            GsIcon(GsGlyph.add, size: 16, color: Gs.accent),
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
      () => widget.github.removeCollaborator(widget.owner, widget.repo, login),
      success: 'Removed $login',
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
    final g = Gs.of(context);
    return GsScaffold(
      title: 'Collaborators',
      actions: [
        GsButton('Add', onTap: _addCollaborator),
      ],
      body: _loading
          ? const Center(child: GsSpinner())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, style: g.body),
                      const SizedBox(height: 12),
                      GsButton('Retry', onTap: _load),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    if (_invitations.isNotEmpty) ...[
                      Text('Pending Invitations', style: g.caption.copyWith(color: g.muted)),
                      const SizedBox(height: 8),
                      GsGroupCard(
                        children: [
                          for (final inv in _invitations)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(
                                children: [
                                  ClipOval(
                                    child: GsNetImage(
                                      (inv['invitee']?['avatar_url'] ?? '').toString(),
                                      width: 32,
                                      height: 32,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (inv['invitee']?['login'] ?? 'User').toString(),
                                          style: g.body.copyWith(fontWeight: FontWeight.w600),
                                        ),
                                        Text(
                                          'Invited (${inv['permissions'] ?? 'write'})',
                                          style: g.caption.copyWith(color: g.muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  GsIconButton(
                                    GsGlyph.close,
                                    label: 'Cancel invitation',
                                    onTap: () async {
                                      final id = inv['id'] as int?;
                                      if (id == null) return;
                                      final ok = await runAction(
                                        context,
                                        () => widget.github.cancelInvitation(widget.owner, widget.repo, id),
                                        success: 'Invitation cancelled',
                                      );
                                      if (ok) _load();
                                    },
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],
                    Text('Collaborators (${_collaborators.length})',
                        style: g.caption.copyWith(color: g.muted)),
                    const SizedBox(height: 8),
                    if (_collaborators.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            'No collaborators yet. Tap Add to invite contributors.',
                            style: g.caption.copyWith(color: g.muted),
                          ),
                        ),
                      )
                    else
                      GsGroupCard(
                        children: [
                          for (final c in _collaborators)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(
                                children: [
                                  ClipOval(
                                    child: GsNetImage(
                                      (c['avatar_url'] ?? '').toString(),
                                      width: 34,
                                      height: 34,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      (c['login'] ?? '').toString(),
                                      style: g.body.copyWith(fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  Text(_roleOf(c), style: g.caption.copyWith(color: g.muted)),
                                  const SizedBox(width: 6),
                                  GsIconButton(
                                    GsGlyph.close,
                                    label: 'Remove collaborator',
                                    onTap: () => _remove((c['login'] ?? '').toString()),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
    );
  }
}
