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
import 'discussions_screen.dart';
import 'editor_screen.dart';
import 'insights_screen.dart';
import 'wiki_screen.dart';

/// Everything about a repository that github.com offers beyond browsing it:
/// labels, branches, collaborators, Actions extras, security, insights, and
/// the settings and danger zone.
class RepoToolsScreen extends StatelessWidget {
  final GitHubService github;
  final String owner;
  final String repo;

  const RepoToolsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
  });

  static String _short(dynamic sha) {
    final s = (sha ?? '').toString();
    return s.length > 7 ? s.substring(0, 7) : s;
  }

  void _push(BuildContext context, Widget page) =>
      Navigator.push(context, gsRoute(page));

  GsRow _tile(BuildContext context, GsGlyph glyph, String title, Widget page) =>
      GsRow(glyph: glyph, title: title, onTap: () => _push(context, page));

  @override
  Widget build(BuildContext context) {
    final gh = github;
    final o = owner, r = repo;
    return GsScaffold(
      title: 'Tools · $r',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
        children: [
          GsGroup(label: 'Manage', children: [
            _tile(
              context,
              GsGlyph.issue,
              'Labels',
              ApiListScreen(
                title: 'Labels',
                load: () => gh.getLabels(o, r),
                row: (_, l) => apiRow(l['name'].toString(),
                    subtitle: (l['description'] ?? '').toString(),
                    glyph: GsGlyph.issue),
                onAdd: (c) async {
                  final v = await askFields(
                      c, 'New label', ['Name', 'Colour, e.g. d73a4a', 'Description']);
                  if (v == null || v[0].isEmpty || !c.mounted) return;
                  await runAction(c,
                      () => gh.createLabel(o, r, v[0], v[1].isEmpty ? 'ededed' : v[1], v[2]),
                      success: 'Label created');
                },
                onDelete: (l) => gh.deleteLabel(o, r, l['name'].toString()),
              ),
            ),
            _tile(
              context,
              GsGlyph.branch,
              'Branches and protection',
              ApiListScreen(
                title: 'Branches',
                load: () => gh.getBranches(o, r),
                row: (c, b) => apiRow(b['name'].toString(),
                    subtitle: b['protected'] == true ? 'Protected' : null,
                    glyph: GsGlyph.branch,
                    onTap: () => _branchSheet(c, b['name'].toString())),
                onAdd: (c) async {
                  final v = await askFields(c, 'New branch', ['Branch name'],
                      action: 'Create from default');
                  if (v == null || v[0].isEmpty || !c.mounted) return;
                  await runAction(c, () => gh.createBranchFromDefault(o, r, v[0]),
                      success: 'Branch created');
                },
                onDelete: (b) => gh.deleteBranch(o, r, b['name'].toString()),
              ),
            ),
            _tile(
              context,
              GsGlyph.release,
              'Tags',
              ApiListScreen(
                title: 'Tags',
                load: () => gh.getTags(o, r),
                row: (_, t) => apiRow(t['name'].toString(),
                    subtitle: _short(t['commit']?['sha']),
                    glyph: GsGlyph.release),
              ),
            ),
            _tile(
              context,
              GsGlyph.person,
              'Collaborators',
              ApiListScreen(
                title: 'Collaborators',
                load: () => gh.getCollaborators(o, r),
                row: (c, u) => apiRow(u['login'].toString(),
                    subtitle: (u['role_name'] ?? '').toString(),
                    glyph: GsGlyph.person,
                    onTap: () => openLink(u['html_url'].toString())),
                onAdd: (c) async {
                  final v = await askFields(c, 'Invite collaborator',
                      ['Username', 'Permission: pull, triage, push, maintain or admin'],
                      initial: ['', 'push'], action: 'Invite');
                  if (v == null || v[0].isEmpty || !c.mounted) return;
                  await runAction(c,
                      () => gh.addCollaborator(o, r, v[0],
                          permission: v[1].isEmpty ? 'push' : v[1]),
                      success: 'Invitation sent');
                },
                deleteWord: 'Remove',
                onDelete: (u) => gh.removeCollaborator(o, r, u['login'].toString()),
              ),
            ),
            _tile(
              context,
              GsGlyph.repo,
              'Forks',
              ApiListScreen(
                title: 'Forks',
                load: () => gh.getForks(o, r),
                row: (_, f) => apiRow(f['full_name'].toString(),
                    subtitle: '★ ${f['stargazers_count'] ?? 0}',
                    glyph: GsGlyph.repo,
                    onTap: () => openLink(f['html_url'].toString())),
              ),
            ),
            GsRow(
              glyph: GsGlyph.edit,
              title: 'Topics',
              onTap: () => _editTopics(context),
            ),
            GsRow(
              glyph: GsGlyph.edit,
              title: 'Description and website',
              onTap: () => _editDetails(context),
            ),
          ]),
          const SizedBox(height: Gs.l),
          GsGroup(label: 'Actions', children: [
            _tile(
              context,
              GsGlyph.timer,
              'Workflows',
              ApiListScreen(
                title: 'Workflows',
                load: () => gh.getWorkflows(o, r),
                row: (c, w) => apiRow(w['name'].toString(),
                    subtitle: w['state'].toString().replaceAll('_', ' '),
                    glyph: GsGlyph.timer,
                    onTap: () => _workflowSheet(c, w)),
              ),
            ),
            _tile(
              context,
              GsGlyph.upload,
              'Artifacts',
              ApiListScreen(
                title: 'Artifacts',
                load: () => gh.getArtifacts(o, r),
                row: (_, a) => apiRow(a['name'].toString(),
                    subtitle:
                        '${((a['size_in_bytes'] ?? 0) as num) ~/ 1024} KB · ${shortDate(a['created_at'])}'
                        '${a['expired'] == true ? ' · expired' : ''}',
                    glyph: GsGlyph.upload),
                onDelete: (a) => gh.deleteArtifact(o, r, a['id']),
              ),
            ),
            _tile(
              context,
              GsGlyph.key,
              'Secrets',
              ApiListScreen(
                title: 'Secrets',
                empty: 'No secrets',
                onAdd: (c) async {
                  final a = await askFields(
                      c, 'Create or update secret', ['Name', 'Value']);
                  if (a == null ||
                      a[0].isEmpty ||
                      a[1].isEmpty ||
                      !c.mounted) {
                    return;
                  }
                  await runAction(c, () => gh.saveSecret(o, r, a[0], a[1]),
                      success: 'Secret saved');
                },
                load: () => gh.getSecrets(o, r),
                row: (_, s) => apiRow(s['name'].toString(),
                    subtitle: 'Updated ${shortDate(s['updated_at'])}',
                    glyph: GsGlyph.key),
                onDelete: (s) => gh.deleteSecret(o, r, s['name'].toString()),
              ),
            ),
            _tile(
              context,
              GsGlyph.code,
              'Variables',
              ApiListScreen(
                title: 'Variables',
                load: () => gh.getVariables(o, r),
                row: (c, v) => apiRow(v['name'].toString(),
                    subtitle: (v['value'] ?? '').toString(),
                    glyph: GsGlyph.code,
                    onTap: () async {
                      final a = await askFields(c, v['name'].toString(), ['Value'],
                          initial: [(v['value'] ?? '').toString()]);
                      if (a == null || !c.mounted) return;
                      await runAction(c,
                          () => gh.saveVariable(o, r, v['name'].toString(), a[0],
                              exists: true),
                          success: 'Saved');
                    }),
                onAdd: (c) async {
                  final a = await askFields(c, 'New variable', ['Name', 'Value']);
                  if (a == null || a[0].isEmpty || !c.mounted) return;
                  await runAction(
                      c, () => gh.saveVariable(o, r, a[0], a[1], exists: false),
                      success: 'Created');
                },
                onDelete: (v) => gh.deleteVariable(o, r, v['name'].toString()),
              ),
            ),
          ]),
          const SizedBox(height: Gs.l),
          GsGroup(label: 'Security', children: [
            _tile(
              context,
              GsGlyph.error,
              'Dependabot alerts',
              ApiListScreen(
                title: 'Dependabot alerts',
                empty: 'No open alerts',
                load: () => gh.getDependabotAlerts(o, r),
                row: (_, a) => apiRow(
                    (a['security_advisory']?['summary'] ?? 'Alert').toString(),
                    subtitle:
                        '${a['dependency']?['package']?['name'] ?? ''} · ${a['security_advisory']?['severity'] ?? ''}',
                    glyph: GsGlyph.error,
                    onTap: () => openLink(a['html_url'].toString())),
              ),
            ),
            _tile(
              context,
              GsGlyph.code,
              'Code scanning alerts',
              ApiListScreen(
                title: 'Code scanning',
                empty: 'No open alerts',
                load: () => gh.getCodeScanningAlerts(o, r),
                row: (_, a) => apiRow(
                    (a['rule']?['description'] ?? 'Alert').toString(),
                    subtitle:
                        '${a['rule']?['severity'] ?? ''} · ${a['tool']?['name'] ?? ''}',
                    glyph: GsGlyph.code,
                    onTap: () => openLink(a['html_url'].toString())),
              ),
            ),
            _tile(
              context,
              GsGlyph.key,
              'Secret scanning alerts',
              ApiListScreen(
                title: 'Secret scanning',
                empty: 'No open alerts',
                load: () => gh.getSecretScanningAlerts(o, r),
                row: (_, a) => apiRow(
                    (a['secret_type_display_name'] ?? a['secret_type'] ?? 'Secret')
                        .toString(),
                    subtitle: shortDate(a['created_at']),
                    glyph: GsGlyph.key,
                    onTap: () => openLink(a['html_url'].toString())),
              ),
            ),
            _tile(
              context,
              GsGlyph.error,
              'Security advisories',
              ApiListScreen(
                title: 'Advisories',
                empty: 'No advisories',
                load: () => gh.getAdvisories(o, r),
                row: (_, a) => apiRow((a['summary'] ?? 'Advisory').toString(),
                    subtitle: (a['severity'] ?? '').toString(),
                    glyph: GsGlyph.error,
                    onTap: () => openLink(a['html_url'].toString())),
              ),
            ),
          ]),
          const SizedBox(height: Gs.l),
          GsGroup(label: 'More', children: [
            _tile(context, GsGlyph.edit, 'Edit files',
                EditorScreen(github: gh, owner: o, repo: r)),
            _tile(context, GsGlyph.file, 'Wiki',
                WikiScreen(github: gh, owner: o, repo: r)),
            _tile(context, GsGlyph.key, 'Rulesets',
                RulesetsScreen(github: gh, owner: o, repo: r)),
            _tile(context, GsGlyph.release, 'Environments and deployments',
                EnvironmentsScreen(github: gh, owner: o, repo: r)),
            _tile(context, GsGlyph.refresh, 'Insights',
                InsightsScreen(github: gh, owner: o, repo: r)),
            _tile(context, GsGlyph.issue, 'Discussions',
                DiscussionsScreen(github: gh, owner: o, repo: r)),
            GsRow(
              glyph: GsGlyph.external,
              title: 'Pages',
              onTap: () => _pages(context),
            ),
          ]),
          const SizedBox(height: Gs.l),
          GsGroup(
              label: 'Danger zone',
              labelColor: Gs.danger,
              children: [
                GsRow(
                    glyph: GsGlyph.edit,
                    title: 'Rename repository',
                    onTap: () => _rename(context)),
                GsRow(
                    glyph: GsGlyph.eye,
                    title: 'Change visibility',
                    onTap: () => _visibility(context)),
                GsRow(
                    glyph: GsGlyph.folder,
                    title: 'Archive or unarchive',
                    onTap: () => _archive(context)),
                GsRow(
                    glyph: GsGlyph.trash,
                    iconColor: Gs.danger,
                    title: 'Delete repository',
                    onTap: () => _delete(context)),
              ]),
        ],
      ),
    );
  }

  Future<void> _branchSheet(BuildContext context, String branch) async {
    final protection = await github.getBranchProtection(owner, repo, branch);
    if (!context.mounted) return;
    await showGsSheet<void>(
      context,
      Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(branch, style: Gs.of(sheet).heading),
            const SizedBox(height: Gs.s),
            Text(
                protection == null
                    ? 'Not protected'
                    : 'Protected. Pull request reviews are required.',
                style: Gs.of(sheet).caption),
            const SizedBox(height: Gs.m),
            if (protection == null)
              GsButton('Require 1 approving review', onTap: () {
                Navigator.pop(sheet);
                runAction(context,
                    () => github.protectBranch(owner, repo, branch),
                    success: 'Branch protected');
              })
            else
              GsButton('Remove protection', onTap: () {
                Navigator.pop(sheet);
                runAction(context,
                    () => github.unprotectBranch(owner, repo, branch),
                    success: 'Protection removed');
              }),
          ],
        ),
      ),
    );
  }

  Future<void> _workflowSheet(BuildContext context, Map<String, dynamic> w) {
    final enabled = w['state'] == 'active';
    return showGsSheet<void>(
      context,
      Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(w['name'].toString(), style: Gs.of(sheet).heading),
            const SizedBox(height: Gs.m),
            GsButton('Run workflow', onTap: () async {
              Navigator.pop(sheet);
              final repoInfo = await github.getRepo(owner, repo);
              if (!context.mounted) return;
              final v = await askFields(context, 'Run on branch', ['Branch'],
                  initial: [(repoInfo['default_branch'] ?? 'main').toString()],
                  action: 'Run');
              if (v == null || v[0].isEmpty || !context.mounted) return;
              await runAction(context,
                  () => github.dispatchWorkflow(owner, repo, w['id'], v[0]),
                  success: 'Workflow started');
            }),
            const SizedBox(height: Gs.s),
            GsButton(enabled ? 'Disable' : 'Enable', primary: false,
                onTap: () {
              Navigator.pop(sheet);
              runAction(context,
                  () => github.setWorkflowEnabled(owner, repo, w['id'], !enabled),
                  success: enabled ? 'Disabled' : 'Enabled');
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _editTopics(BuildContext context) async {
    List<String> topics;
    try {
      topics = await github.getTopics(owner, repo);
    } catch (e) {
      if (context.mounted) showGsToast(context, friendlyError(e), error: true);
      return;
    }
    if (!context.mounted) return;
    final v = await askFields(context, 'Topics', ['Comma separated'],
        initial: [topics.join(', ')]);
    if (v == null || !context.mounted) return;
    final names = [
      for (final t in v[0].split(','))
        if (t.trim().isNotEmpty) t.trim().toLowerCase().replaceAll(' ', '-')
    ];
    await runAction(context, () => github.setTopics(owner, repo, names),
        success: 'Topics saved');
  }

  Future<void> _editDetails(BuildContext context) async {
    Map<String, dynamic> info;
    try {
      info = await github.getRepo(owner, repo);
    } catch (e) {
      if (context.mounted) showGsToast(context, friendlyError(e), error: true);
      return;
    }
    if (!context.mounted) return;
    final v = await askFields(context, 'Repository details',
        ['Description', 'Website'],
        initial: [
          (info['description'] ?? '').toString(),
          (info['homepage'] ?? '').toString()
        ]);
    if (v == null || !context.mounted) return;
    await runAction(
        context,
        () => github.updateRepoFields(
            owner, repo, {'description': v[0], 'homepage': v[1]}),
        success: 'Saved');
  }

  Future<void> _pages(BuildContext context) async {
    final pages = await github.getPages(owner, repo);
    if (!context.mounted) return;
    final url = (pages?['html_url'] ?? '').toString();
    final choice = await pickOne(
        context,
        pages == null
            ? 'Pages is off'
            : 'Pages: ${pages['source']?['branch']} ${pages['source']?['path']}',
        pages == null
            ? ['Enable']
            : ['Open site', 'Change source', 'Disable']);
    if (choice == null || !context.mounted) return;
    if (choice == 'Open site') {
      openLink(url);
      return;
    }
    if (choice == 'Disable') {
      final yes = await gsConfirm(context, 'Disable Pages for $repo?',
          confirm: 'Disable');
      if (!yes || !context.mounted) return;
      await runAction(context, () => github.disablePages(owner, repo),
          success: 'Pages disabled');
      return;
    }
    final v = await askFields(
        context, 'Pages source', ['Branch', 'Folder: / or /docs'],
        initial: [(pages?['source']?['branch'] ?? 'main').toString(), '/']);
    if (v == null || v[0].isEmpty || !context.mounted) return;
    final path = v[1] == '/docs' ? '/docs' : '/';
    await runAction(
        context,
        () => pages == null
            ? github.enablePages(owner, repo, v[0], path)
            : github.setPagesSource(owner, repo, v[0], path),
        success: 'Saved');
  }

  Future<void> _rename(BuildContext context) async {
    final v = await askFields(context, 'Rename repository', ['New name'],
        initial: [repo]);
    if (v == null || v[0].isEmpty || v[0] == repo || !context.mounted) return;
    final ok = await runAction(context,
        () => github.updateRepoSettings(owner: owner, repo: repo, name: v[0]),
        success: 'Renamed to ${v[0]}');
    if (ok && context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }

  Future<void> _visibility(BuildContext context) async {
    final info = await github.getRepo(owner, repo);
    final isPrivate = info['private'] == true;
    if (!context.mounted) return;
    final yes = await gsConfirm(
        context, isPrivate ? 'Make $repo public?' : 'Make $repo private?',
        message: isPrivate
            ? 'Anyone on the internet will be able to see this repository.'
            : 'Only you and people you add will see it.',
        confirm: isPrivate ? 'Make public' : 'Make private');
    if (!yes || !context.mounted) return;
    await runAction(
        context,
        () => github.updateRepoSettings(
            owner: owner, repo: repo, isPrivate: !isPrivate),
        success: 'Visibility changed');
  }

  Future<void> _archive(BuildContext context) async {
    final info = await github.getRepo(owner, repo);
    final archived = info['archived'] == true;
    if (!context.mounted) return;
    final yes = await gsConfirm(
        context, archived ? 'Unarchive $repo?' : 'Archive $repo?',
        message: archived
            ? 'It becomes writable again.'
            : 'It becomes read-only.',
        confirm: archived ? 'Unarchive' : 'Archive');
    if (!yes || !context.mounted) return;
    await runAction(
        context,
        () => github.updateRepoSettings(
            owner: owner, repo: repo, archived: !archived),
        success: archived ? 'Unarchived' : 'Archived');
  }

  Future<void> _delete(BuildContext context) async {
    final v = await askFields(
        context, 'Delete $owner/$repo', ['Type $owner/$repo to confirm'],
        action: 'Delete forever');
    if (v == null || !context.mounted) return;
    if (v[0] != '$owner/$repo') {
      showGsToast(context, 'The name did not match.', error: true);
      return;
    }
    final ok = await runAction(context, () => github.deleteRepo(owner, repo),
        success: 'Repository deleted');
    if (ok && context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }
}
