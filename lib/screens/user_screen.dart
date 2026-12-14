import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import 'api_list_screen.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/net_image.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'detail_screen.dart' show openUrl;

/// Another person's or an organisation's public profile.
class UserScreen extends StatefulWidget {
  final GitHubService github;
  final String login;

  const UserScreen({super.key, required this.github, required this.login});

  @override
  State<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen> {
  late Future<(Map<String, dynamic>, List<Map<String, dynamic>>)> _future =
      _load();

  Future<(Map<String, dynamic>, List<Map<String, dynamic>>)> _load() async {
    final user = await widget.github.getUser(widget.login);
    final isOrg = user['type'] == 'Organization';
    final repos = isOrg
        ? await widget.github.getOrgRepos(widget.login)
        : await widget.github.getUserPublicRepos(widget.login);
    return (user, repos);
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: widget.login,
      actions: [
        GsIconButton(GsGlyph.external,
            label: 'Open on GitHub',
            onTap: () => openUrl('https://github.com/${widget.login}')),
      ],
      body: FutureBuilder<(Map<String, dynamic>, List<Map<String, dynamic>>)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: const [
                GsSkeleton(height: 140),
                SizedBox(height: Gs.s),
                GsSkeleton(height: 64),
                SizedBox(height: Gs.s),
                GsSkeleton(height: 64),
              ],
            );
          }
          if (snapshot.hasError) {
            return ListView(padding: const EdgeInsets.all(Gs.l), children: [
              GsState(friendlyError(snapshot.error),
                  onRetry: () => setState(() => _future = _load())),
            ]);
          }
          final (user, repos) = snapshot.data!;
          final isOrg = user['type'] == 'Organization';
          final name = (user['name'] ?? '').toString();
          final bio = (user['bio'] ?? user['description'] ?? '').toString();
          final facts = [
            for (final k in ['company', 'location', 'blog'])
              if ((user[k] ?? '').toString().isNotEmpty) user[k].toString(),
          ];
          final avatar = (user['avatar_url'] ?? '').toString();
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
            children: [
              GsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      if (avatar.isNotEmpty)
                        Hero(
                          tag: 'avatar-${widget.login}',
                          child: ClipOval(
                            child: GsNetImage(avatar,
                                width: 56,
                                height: 56,
                                fallback:
                                    const SizedBox(width: 56, height: 56)),
                          ),
                        ),
                      const SizedBox(width: Gs.m),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name.isEmpty ? widget.login : name,
                                style: g.heading),
                            Text(
                                isOrg
                                    ? 'Organization · ${widget.login}'
                                    : widget.login,
                                style: g.caption),
                          ],
                        ),
                      ),
                    ]),
                    if (bio.isNotEmpty) ...[
                      const SizedBox(height: Gs.m),
                      Text(bio, style: g.body),
                    ],
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: Gs.s),
                      Text(facts.join(' · '), style: g.caption),
                    ],
                    const SizedBox(height: Gs.m),
                    Text(
                        isOrg
                            ? '${user['public_repos'] ?? 0} public repositories'
                            : '${user['followers'] ?? 0} followers · '
                                '${user['following'] ?? 0} following · '
                                '${user['public_repos'] ?? 0} repositories',
                        style: g.caption),
                    if (!isOrg) ...[
                      const SizedBox(height: Gs.m),
                      GsButton('Follow',
                          primary: false,
                          onTap: () => runAction(context,
                              () => widget.github.followUser(widget.login),
                              success: 'Following ${widget.login}')),
                    ],
                  ],
                ),
              ),
              if (isOrg) ...[
                const SizedBox(height: Gs.l),
                GsGroup(label: 'Organization', children: [
                  GsRow(
                    glyph: GsGlyph.person,
                    title: 'Members',
                    onTap: () => Navigator.push(
                      context,
                      gsRoute(ApiListScreen(
                        title: 'Members',
                        load: () => widget.github.getOrgMembers(widget.login),
                        row: (_, u) => apiRow(u['login'].toString(),
                            glyph: GsGlyph.person,
                            onTap: () => openLink(u['html_url'].toString())),
                      )),
                    ),
                  ),
                  GsRow(
                    glyph: GsGlyph.apps,
                    title: 'Teams',
                    onTap: () => Navigator.push(
                      context,
                      gsRoute(ApiListScreen(
                        title: 'Teams',
                        empty: 'No teams you can see',
                        load: () => widget.github.getOrgTeams(widget.login),
                        row: (_, t) => apiRow(t['name'].toString(),
                            subtitle: (t['description'] ?? '').toString(),
                            glyph: GsGlyph.apps),
                      )),
                    ),
                  ),
                ]),
              ],
              const SizedBox(height: Gs.l),
              if (repos.isEmpty)
                const GsState('No public repositories')
              else
                GsGroup(label: 'Repositories', children: [
                  for (final r in repos)
                    GsRow(
                      glyph: GsGlyph.repo,
                      title: (r['name'] ?? '').toString(),
                      subtitle: [
                        if ((r['description'] ?? '').toString().isNotEmpty)
                          r['description'].toString(),
                        if (r['language'] != null) r['language'].toString(),
                        '★ ${r['stargazers_count'] ?? 0}',
                      ].join(' · '),
                      onTap: () => openLink(r['html_url'].toString()),
                    ),
                ]),
            ],
          );
        },
      ),
    );
  }
}
