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
import 'api_list_screen.dart';

Future<String?> pickOne(
        BuildContext context, String title, List<String> options) =>
    showGsSheet<String>(
      context,
      Builder(
        builder: (sheet) => GsGroup(children: [
          for (final o in options)
            GsRow(title: o, onTap: () => Navigator.pop(sheet, o)),
        ]),
      ),
      title: title,
    );

class RulesetsScreen extends StatelessWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  const RulesetsScreen(
      {super.key,
      required this.github,
      required this.owner,
      required this.repo});

  @override
  Widget build(BuildContext context) => ApiListScreen(
        title: 'Rulesets',
        empty: 'No rulesets',
        load: () => github.getRulesets(owner, repo),
        row: (c, s) => apiRow(s['name'].toString(),
            subtitle: 'Enforcement: ${s['enforcement']}',
            glyph: GsGlyph.key,
            onTap: () async {
              final next = await pickOne(c, 'Enforcement (reload to see it)',
                  ['active', 'disabled', 'evaluate']);
              if (next == null || !c.mounted) return;
              await runAction(
                  c,
                  () => github.setRulesetEnforcement(
                      owner, repo, s['id'], next),
                  success: 'Saved');
            }),
      );
}

class EnvironmentsScreen extends StatelessWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  const EnvironmentsScreen(
      {super.key,
      required this.github,
      required this.owner,
      required this.repo});

  Future<void> _review(BuildContext context, Object run) async {
    List<Json> pending;
    try {
      pending = await github.getPendingDeployments(owner, repo, run);
    } catch (e) {
      if (context.mounted) {
        showGsToast(context, friendlyError(e), error: true);
      }
      return;
    }
    if (!context.mounted) return;
    if (pending.isEmpty) {
      showGsToast(context, 'Nothing is waiting on this run.');
      return;
    }
    for (final p in pending) {
      final name = p['environment']['name'].toString();
      final choice =
          await pickOne(context, 'Deploy to $name?', ['Approve', 'Reject']);
      if (choice == null || !context.mounted) return;
      await runAction(
          context,
          () => github.reviewDeployment(
              owner, repo, run, p['environment']['id'],
              approve: choice == 'Approve'),
          success: 'Done');
    }
  }

  @override
  Widget build(BuildContext context) => ApiListScreen(
        title: 'Environments',
        empty: 'No environments or waiting deployments',
        load: () async => [
          for (final r in await github.getWaitingRuns(owner, repo))
            {...r, 'waiting': true},
          ...await github.getEnvironments(owner, repo),
        ],
        row: (c, e) => e['waiting'] == true
            ? apiRow('Waiting: ${e['display_title'] ?? e['name']}',
                subtitle: 'Tap to approve or reject',
                glyph: GsGlyph.timer,
                onTap: () => _review(c, e['id']))
            : apiRow(e['name'].toString(),
                subtitle: 'Environment',
                glyph: GsGlyph.release,
                onTap: () => openLink((e['html_url'] ?? '').toString())),
      );
}

class OrgScreen extends StatelessWidget {
  final GitHubService github;
  final String org;
  const OrgScreen({super.key, required this.github, required this.org});

  Widget _members(BuildContext context) => ApiListScreen(
        title: '$org members',
        empty: 'No members',
        load: () => github.getOrgMembers(org),
        row: (c, u) => apiRow(u['login'].toString(),
            subtitle: 'Tap to change role, hold to remove',
            glyph: GsGlyph.person,
            onTap: () async {
              final role = await pickOne(
                  c, 'Role for ${u['login']}', ['member', 'admin']);
              if (role == null || !c.mounted) return;
              await runAction(
                  c,
                  () =>
                      github.setOrgRole(org, u['login'].toString(), role),
                  success: 'Role changed');
            }),
        onAdd: (c) async {
          final v = await askFields(c, 'Invite member', ['Username or email'],
              action: 'Invite');
          if (v == null || v[0].isEmpty || !c.mounted) return;
          await runAction(c, () => github.inviteOrgMember(org, v[0]),
              success: 'Invitation sent');
        },
        deleteWord: 'Remove',
        onDelete: (u) => github.removeOrgMember(org, u['login'].toString()),
      );

  Widget _teams(BuildContext context) => ApiListScreen(
        title: '$org teams',
        empty: 'No teams',
        load: () => github.getOrgTeams(org),
        row: (c, t) => apiRow(t['name'].toString(),
            glyph: GsGlyph.apps,
            onTap: () => Navigator.push(
                c, gsRoute(_team(t['slug'].toString())))),
      );

  Widget _team(String slug) => ApiListScreen(
        title: slug,
        empty: 'No team members',
        load: () => github.getTeamMembers(org, slug),
        row: (_, u) =>
            apiRow(u['login'].toString(), glyph: GsGlyph.person),
        onAdd: (c) async {
          final v = await askFields(c, 'Add team member', ['Username'],
              action: 'Add');
          if (v == null || v[0].isEmpty || !c.mounted) return;
          await runAction(c, () => github.addTeamMember(org, slug, v[0]),
              success: 'Added');
        },
        deleteWord: 'Remove',
        onDelete: (u) =>
            github.removeTeamMember(org, slug, u['login'].toString()),
      );

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: org,
        body: ListView(padding: const EdgeInsets.all(Gs.l), children: [
          GsGroup(children: [
            GsRow(
                glyph: GsGlyph.person,
                title: 'Members',
                onTap: () =>
                    Navigator.push(context, gsRoute(_members(context)))),
            GsRow(
                glyph: GsGlyph.apps,
                title: 'Teams',
                onTap: () =>
                    Navigator.push(context, gsRoute(_teams(context)))),
            GsRow(
                glyph: GsGlyph.external,
                title: 'Open on GitHub',
                onTap: () => openLink('https://github.com/$org')),
          ]),
        ]),
      );
}
