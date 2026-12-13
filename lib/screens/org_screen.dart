import 'package:flutter/widgets.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'repo_detail_screen.dart';

/// Organization dashboard showing org info and repositories.
class OrgScreen extends StatefulWidget {
  final GitHubService github;
  final String org;

  const OrgScreen({super.key, required this.github, required this.org});

  @override
  State<OrgScreen> createState() => _OrgScreenState();
}

class _OrgScreenState extends State<OrgScreen> {
  late Future<List<Map<String, dynamic>>> _repos;

  @override
  void initState() {
    super.initState();
    _repos = widget.github.getOrgRepos(widget.org);
  }

  @override
  Widget build(BuildContext context) {
    return GsScaffold(
      title: widget.org,
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _repos,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: const [GsSkeleton(height: 90), SizedBox(height: Gs.s), GsSkeleton(height: 90)],
            );
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(Gs.l),
              child: GsState(friendlyError(snap.error),
                  onRetry: () => setState(() => _repos = widget.github.getOrgRepos(widget.org))),
            );
          }
          final repos = snap.data ?? const [];
          if (repos.isEmpty) return const GsState('No repositories in this organization');
          return ListView(
            padding: const EdgeInsets.all(Gs.l),
            children: [
              for (final r in repos)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gs.s),
                  child: GsRow(
                    card: true,
                    glyph: GsGlyph.repo,
                    iconColor: Gs.accent,
                    title: (r['name'] ?? '').toString(),
                    subtitle: (r['description'] ?? 'No description').toString(),
                    onTap: () => Navigator.push(
                      context,
                      gsRoute(RepoDetailScreen(
                        github: widget.github,
                        repo: RepoItem(
                          name: (r['name'] ?? '').toString(),
                          owner: widget.org,
                          description: (r['description'] ?? 'No description').toString(),
                          language: (r['language'] ?? 'Code').toString(),
                          stars: (r['stargazers_count'] as int?) ?? 0,
                          forks: (r['forks_count'] as int?) ?? 0,
                        ),
                      )),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
