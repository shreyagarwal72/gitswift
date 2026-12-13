import 'package:flutter/material.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../services/home_data.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'api_list_screen.dart';
import 'repo_detail_screen.dart';
import 'review_screen.dart' show repoOfItem;

RepoItem repoItemOf(Json raw) => RepoItem(
      name: (raw['name'] ?? '').toString(),
      owner: (raw['owner']?['login'] ?? '').toString(),
      description: (raw['description'] ?? 'No description').toString(),
      language: (raw['language'] ?? 'Code').toString(),
      stars: (raw['stargazers_count'] ?? 0) as int,
      forks: (raw['forks_count'] ?? 0) as int,
    );

/// Issues or pull requests matching a search, such as the ones assigned to me.
Widget issueList(GitHubService github,
        {required String title,
        required String query,
        required GsGlyph glyph}) =>
    ApiListScreen(
      title: title,
      load: () => github.searchIssues(query),
      row: (context, item) => (
        title: (item['title'] ?? '').toString(),
        subtitle: '${repoOfItem(item)} #${item['number']}',
        glyph: glyph,
        onTap: () => openLink(item['html_url'].toString()),
      ),
      empty: 'Nothing here',
    );

/// The failing builds counted on the home screen.
Widget failedBuildList(List<Json> runs) => ApiListScreen(
      title: 'Failed builds',
      load: () async => runs,
      row: (context, run) => (
        title: (run['display_title'] ?? run['name'] ?? '').toString(),
        subtitle: '${run['repo_full_name']} · ${run['name']}',
        glyph: GsGlyph.close,
        onTap: () => openLink(run['html_url'].toString()),
      ),
    );

/// My repositories, each with a button to pin it to the home screen.
class MyReposScreen extends StatefulWidget {
  final GitHubService github;
  const MyReposScreen({super.key, required this.github});

  @override
  State<MyReposScreen> createState() => _MyReposScreenState();
}

class _MyReposScreenState extends State<MyReposScreen> {
  late Future<List<Json>> _repos = widget.github.getUserRepos(perPage: 100);
  HomeLayout _layout = const HomeLayout();
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    loadHomeLayout(widget.github).then((layout) {
      if (mounted) {
        setState(() {
          _layout = layout;
          _ready = true;
        });
      }
    });
  }

  Future<void> _togglePin(String full) async {
    final next = _layout.togglePin(full);
    if (identical(next, _layout)) {
      showGsToast(context, 'You can pin $maxPins repositories');
      return;
    }
    setState(() => _layout = next);
    await runAction(context, () => saveHomeLayout(widget.github, next),
        success: next.pins.contains(full) ? 'Pinned' : 'Unpinned');
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'Your repositories',
        body: FutureBuilder<List<Json>>(
          future: _repos,
          builder: (context, snap) {
            const pad = EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40);
            if (snap.connectionState == ConnectionState.waiting) {
              return ListView(
                  padding: pad, children: const [GsSkeleton(height: 64)]);
            }
            if (snap.hasError) {
              return ListView(padding: pad, children: [
                GsState(friendlyError(snap.error),
                    onRetry: () => setState(() => _repos = widget.github
                        .getUserRepos(perPage: 100, refresh: true))),
              ]);
            }
            final repos = snap.data ?? [];
            if (repos.isEmpty) {
              return ListView(
                  padding: pad,
                  children: const [GsState('No repositories yet')]);
            }
            return ListView.builder(
              padding: pad,
              itemCount: repos.length,
              itemBuilder: (context, i) {
                final raw = repos[i];
                final full = raw['full_name'].toString();
                final pinned = _layout.pins.contains(full);
                return Padding(
                  padding: const EdgeInsets.only(bottom: Gs.s),
                  child: Row(
                    children: [
                      Expanded(
                        child: GsRow(
                          card: true,
                          glyph: GsGlyph.repo,
                          title: full,
                          subtitle: (raw['language'] ?? 'Code').toString(),
                          onTap: () => Navigator.push(
                            context,
                            gsRoute(RepoDetailScreen(
                                repo: repoItemOf(raw), github: widget.github)),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _ready ? () => _togglePin(full) : null,
                        child: Text(pinned ? 'Unpin' : 'Pin'),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      );
}
