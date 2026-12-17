import '../services/link_router.dart';
import 'package:flutter/widgets.dart';
import '../ui/text_input.dart';
import '../ui/gs_markdown.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import 'repo_detail_screen.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/markdown_helper.dart';
import '../widgets/common.dart';

/// Read-only browsing of public github.com repositories, without a token.
/// It has no write actions, so none can fail for lack of sign-in.
class GuestScreen extends StatefulWidget {
  const GuestScreen({super.key});

  @override
  State<GuestScreen> createState() => _GuestScreenState();
}

class _GuestScreenState extends State<GuestScreen> {
  final _github = GitHubService();
  final _query = TextEditingController();
  Future<List<Map<String, dynamic>>>? _results;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    final q = _query.text.trim();
    if (q.isEmpty) return;
    setState(() => _results = _github.searchRepos(q)..ignore());
  }

  @override
  Widget build(BuildContext context) {
    return GsScaffold(
      title: 'Browse',
      body: ListView(
        padding: const EdgeInsets.all(Gs.l),
        children: [
          const Text('Signed out: GitHub allows about 60 requests an hour '
              'and 10 searches a minute.'),
          const SizedBox(height: Gs.m),
          GsInput(controller: _query, hint: 'Search public repositories'),
          const SizedBox(height: Gs.s),
          GsButton('Search', onTap: _search),
          const SizedBox(height: Gs.l),
          if (_results != null)
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _results,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: GsSpinner(size: 32));
                }
                if (snapshot.hasError) {
                  return GsState(friendlyError(snapshot.error));
                }
                final repos = snapshot.data ?? const [];
                if (repos.isEmpty) {
                  return const GsState('No repositories found');
                }
                return GsGroup(children: [
                  for (final r in repos)
                    GsRow(
                      title: r['full_name'].toString(),
                      subtitle: (r['description'] ?? '').toString(),
                      onTap: () => Navigator.push(
                        context,
                        gsRoute(RepoDetailScreen(
                          repo: RepoItem(
                            name: (r['name'] ?? '').toString(),
                            owner: (r['owner']?['login'] ?? '').toString(),
                            description: (r['description'] ?? '').toString(),
                            language: (r['language'] ?? '').toString(),
                            stars: (r['stargazers_count'] as num?)?.toInt() ?? 0,
                            forks: (r['forks_count'] as num?)?.toInt() ?? 0,
                          ),
                          github: _github,
                        )),
                      ),
                    ),
                ]);
              },
            ),
        ],
      ),
    );
  }
}
