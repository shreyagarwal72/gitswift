import 'package:flutter/material.dart';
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
import 'code_search_screen.dart';
import 'project_screen.dart';

/// Account features that github.com has under Settings and your profile.
class AccountToolsScreen extends StatelessWidget {
  final GitHubService github;

  const AccountToolsScreen({super.key, required this.github});

  GsRow _tile(BuildContext context, GsGlyph glyph, String title, Widget page) =>
      GsRow(
        glyph: glyph,
        title: title,
        onTap: () => Navigator.push(context, gsRoute(page)),
      );

  ApiRow _person(Map<String, dynamic> u) => apiRow(u['login'].toString(),
      subtitle: (u['type'] ?? '').toString(),
      glyph: GsGlyph.person,
      onTap: () => openLink(u['html_url'].toString()));

  @override
  Widget build(BuildContext context) {
    final gh = github;
    return GsScaffold(
      title: 'GitHub tools',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
        children: [
          GsGroup(children: [
            GsRow(
              glyph: GsGlyph.search,
              title: 'Code search',
              onTap: () => Navigator.push(
                  context, gsRoute(CodeSearchScreen(github: gh))),
            ),
          ]),
          const SizedBox(height: Gs.l),
          GsGroup(label: 'Work', children: [
            _tile(context, GsGlyph.work, 'Projects', ProjectsScreen(github: gh)),
            _tile(
              context,
              GsGlyph.star,
              'Star lists',
              ApiListScreen(
                title: 'Star lists',
                load: gh.getStarLists,
                row: (c, l) => apiRow(l['name'].toString(),
                    subtitle:
                        '${l['items']?['totalCount'] ?? 0} repositories ${(l['description'] ?? '')}',
                    glyph: GsGlyph.star,
                    onTap: () => Navigator.push(
                        c,
                        gsRoute(ApiListScreen(
                          title: l['name'].toString(),
                          load: () => gh.getStarListRepos(l['id'].toString()),
                          row: (c2, r) => apiRow(r['nameWithOwner'].toString(),
                              subtitle: (r['description'] ?? '').toString(),
                              glyph: GsGlyph.repo,
                              onTap: () => openLink(r['url'].toString())),
                        )))),
                onAdd: (c) async {
                  final v = await askFields(
                      c, 'New list', ['Name', 'Description'],
                      action: 'Create');
                  if (v == null || v[0].isEmpty || !c.mounted) return;
                  await runAction(c, () => gh.createStarList(v[0], v[1]),
                      success: 'List created');
                },
                onDelete: (l) => gh.deleteStarList(l['id'].toString()),
              ),
            ),
            _tile(
              context,
              GsGlyph.person,
              'Organizations',
              ApiListScreen(
                title: 'Organizations',
                load: gh.getUserOrgs,
                row: (c, o) => apiRow(o['login'].toString(),
                    subtitle: (o['description'] ?? '').toString(),
                    glyph: GsGlyph.person,
                    onTap: () => Navigator.push(
                        c,
                        gsRoute(OrgScreen(
                            github: gh, org: o['login'].toString())))),
              ),
            ),
            _tile(
              context,
              GsGlyph.addComment,
              'Repository invitations',
              ApiListScreen(
                title: 'Invitations',
                empty: 'No pending invitations',
                load: gh.getRepoInvitations,
                row: (c, i) => apiRow(
                    (i['repository']?['full_name'] ?? '').toString(),
                    subtitle:
                        'From ${i['inviter']?['login'] ?? ''} · ${i['permissions'] ?? ''}',
                    glyph: GsGlyph.repo,
                    onTap: () async {
                      final accept = await showGsDialog<bool>(
                        c,
                        title: 'Join ${i['repository']?['full_name']}?',
                        actions: (ctx) => [
                          GsButton('Accept',
                              onTap: () => Navigator.pop(ctx, true)),
                          GsButton('Decline',
                              primary: false,
                              onTap: () => Navigator.pop(ctx, false)),
                        ],
                      );
                      if (accept == null || !c.mounted) return;
                      await runAction(
                          c, () => gh.answerInvitation(i['id'], accept: accept),
                          success: accept ? 'Joined' : 'Declined');
                    }),
              ),
            ),
          ]),
          const SizedBox(height: Gs.l),
          GsGroup(label: 'People', children: [
            _tile(
              context,
              GsGlyph.person,
              'Followers',
              ApiListScreen(
                  title: 'Followers',
                  load: gh.getFollowers,
                  row: (_, u) => _person(u)),
            ),
            _tile(
              context,
              GsGlyph.userAdd,
              'Following',
              ApiListScreen(
                title: 'Following',
                load: gh.getFollowing,
                row: (_, u) => _person(u),
                deleteWord: 'Unfollow',
                onDelete: (u) => gh.unfollowUser(u['login'].toString()),
              ),
            ),
            _tile(
              context,
              GsGlyph.cancel,
              'Blocked users',
              ApiListScreen(
                title: 'Blocked users',
                empty: 'You have not blocked anyone',
                load: gh.getBlockedUsers,
                row: (_, u) => _person(u),
                deleteWord: 'Unblock',
                onAdd: (c) async {
                  final v = await askFields(c, 'Block a user', ['Username'],
                      action: 'Block');
                  if (v == null || v[0].isEmpty || !c.mounted) return;
                  await runAction(c, () => gh.blockUser(v[0]),
                      success: 'Blocked ${v[0]}');
                },
                onDelete: (u) => gh.unblockUser(u['login'].toString()),
              ),
            ),
            _tile(
              context,
              GsGlyph.star,
              'Sponsoring',
              ApiListScreen(
                title: 'Sponsoring',
                empty: 'You are not sponsoring anyone',
                load: gh.getSponsoring,
                row: (_, u) => apiRow((u['login'] ?? '').toString(),
                    subtitle: (u['name'] ?? '').toString(),
                    glyph: GsGlyph.star,
                    onTap: () => openLink((u['url'] ?? '').toString())),
              ),
            ),
            _tile(
              context,
              GsGlyph.star,
              'My sponsors',
              ApiListScreen(
                title: 'My sponsors',
                empty: 'No sponsors yet',
                load: gh.getSponsors,
                row: (_, u) => apiRow((u['login'] ?? '').toString(),
                    subtitle: (u['name'] ?? '').toString(),
                    glyph: GsGlyph.star,
                    onTap: () => openLink((u['url'] ?? '').toString())),
              ),
            ),
          ]),
          const SizedBox(height: Gs.l),
          GsGroup(label: 'Settings', children: [
            _tile(
              context,
              GsGlyph.noteAdd,
              'Emails',
              ApiListScreen(
                title: 'Emails',
                load: gh.getEmails,
                row: (_, e) => apiRow(e['email'].toString(),
                    subtitle: [
                      if (e['primary'] == true) 'Primary',
                      e['verified'] == true ? 'Verified' : 'Not verified',
                      (e['visibility'] ?? 'private').toString(),
                    ].join(' · '),
                    glyph: GsGlyph.noteAdd),
                onAdd: (c) async {
                  final v = await askFields(c, 'Add email', ['Email address'],
                      action: 'Add');
                  if (v == null || v[0].isEmpty || !c.mounted) return;
                  await runAction(c, () => gh.addEmail(v[0]),
                      success: 'Added. Check your inbox to verify it.');
                },
                onDelete: (e) => gh.deleteEmail(e['email'].toString()),
              ),
            ),
            _tile(
              context,
              GsGlyph.key,
              'SSH keys',
              ApiListScreen(
                title: 'SSH keys',
                load: gh.getSshKeys,
                row: (_, k) => apiRow((k['title'] ?? 'Key').toString(),
                    subtitle: 'Added ${shortDate(k['created_at'])}',
                    glyph: GsGlyph.key),
                onAdd: (c) async {
                  final v = await askFields(c, 'Add SSH key',
                      ['Title', 'Public key (ssh-ed25519 AAAA...)'],
                      action: 'Add', lines: [1, 4]);
                  if (v == null || v[1].isEmpty || !c.mounted) return;
                  await runAction(c, () => gh.addSshKey(v[0], v[1]),
                      success: 'Key added');
                },
                onDelete: (k) => gh.deleteSshKey(k['id']),
              ),
            ),
            _tile(
              context,
              GsGlyph.key,
              'GPG keys',
              ApiListScreen(
                title: 'GPG keys',
                load: gh.getGpgKeys,
                row: (_, k) => apiRow((k['key_id'] ?? 'Key').toString(),
                    subtitle: [
                      for (final e in (k['emails'] as List? ?? const []))
                        e['email']
                    ].join(', '),
                    glyph: GsGlyph.key),
                onDelete: (k) => gh.deleteGpgKey(k['id']),
              ),
            ),
          ]),
          const SizedBox(height: Gs.l),
          GsGroup(label: 'Cloud', children: [
            _tile(
              context,
              GsGlyph.apps,
              'Packages',
              ApiListScreen(
                title: 'Packages',
                empty: 'No packages',
                load: gh.getPackages,
                row: (_, p) => apiRow(p['name'].toString(),
                    subtitle:
                        '${p['package_type']} · ${p['visibility']} · ${p['version_count'] ?? 0} versions',
                    glyph: GsGlyph.apps,
                    onTap: () => openLink((p['html_url'] ?? '').toString())),
              ),
            ),
            _tile(
              context,
              GsGlyph.code,
              'Codespaces',
              ApiListScreen(
                title: 'Codespaces',
                empty: 'No codespaces',
                load: gh.getCodespaces,
                row: (c, s) => apiRow(
                    (s['display_name'] ?? s['name']).toString(),
                    subtitle:
                        '${s['repository']?['full_name'] ?? ''} · ${s['state']}',
                    glyph: GsGlyph.code,
                    onTap: () {
                      final running = s['state'] == 'Available';
                      runAction(
                          c,
                          () => gh.setCodespaceRunning(
                              s['name'].toString(), !running),
                          success: running ? 'Stopping' : 'Starting');
                    }),
                onDelete: (s) => gh.deleteCodespace(s['name'].toString()),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
