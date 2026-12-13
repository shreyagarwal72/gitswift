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
import '../widgets/paged_list.dart';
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
      loadPage: (page) => github.searchIssues(query, page: page),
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
        body: PagedList<Json>(
          pageSize: 50,
          fetch: (page, refresh) => widget.github
              .getUserRepos(perPage: 50, page: page, refresh: refresh),
          empty: 'No repositories yet',
          padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
          spacing: Gs.s,
          itemBuilder: (context, raw) {
                final full = raw['full_name'].toString();
                final pinned = _layout.pins.contains(full);
                return Row(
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
                  );
          },
        ),
      );
}
