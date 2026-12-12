import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Repository search results for a query, such as from a topic link.
class RepoSearchScreen extends StatefulWidget {
  final GitHubService github;
  final String query;

  const RepoSearchScreen({super.key, required this.github, required this.query});

  @override
  State<RepoSearchScreen> createState() => _RepoSearchScreenState();
}

class _RepoSearchScreenState extends State<RepoSearchScreen> {
  late Future<List<Map<String, dynamic>>> _future =
      widget.github.searchRepos(widget.query);

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: widget.query,
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return ListView(
                padding: const EdgeInsets.all(Gs.l),
                children: const [GsSkeleton(height: 64), SizedBox(height: Gs.s), GsSkeleton(height: 64)],
              );
            }
            if (snapshot.hasError) {
              return ListView(padding: const EdgeInsets.all(Gs.l), children: [
                GsState(friendlyError(snapshot.error),
                    onRetry: () => setState(() =>
                        _future = widget.github.searchRepos(widget.query))),
              ]);
            }
            final repos = snapshot.data ?? [];
            if (repos.isEmpty) {
              return ListView(
                  padding: const EdgeInsets.all(Gs.l),
                  children: const [GsState('No repositories found')]);
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
              children: [
                GsGroup(children: [
                  for (final r in repos)
                    GsRow(
                      glyph: GsGlyph.repo,
                      title: (r['full_name'] ?? '').toString(),
                      subtitle: [
                        if ((r['description'] ?? '').toString().isNotEmpty)
                          r['description'].toString(),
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
