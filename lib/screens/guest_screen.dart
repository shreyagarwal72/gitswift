import '../services/link_router.dart';
import 'package:flutter/widgets.dart';
import '../ui/text_input.dart';
import '../ui/gs_markdown.dart';
import '../services/github_service.dart';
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
  void dispose() {
    _github.close();
    super.dispose();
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
                        gsRoute(_GuestPath(
                          github: _github,
                          owner: r['owner']['login'].toString(),
                          repo: r['name'].toString(),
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

/// A folder (with the README at the root) or one text file.
class _GuestPath extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final String path;
  final bool isFile;
  const _GuestPath({
    required this.github,
    required this.owner,
    required this.repo,
    this.path = '',
    this.isFile = false,
  });

  @override
  State<_GuestPath> createState() => _GuestPathState();
}

class _GuestPathState extends State<_GuestPath> {
  late final Future<({List<Map<String, dynamic>> items, String text})> _data =
      _load();

  Future<({List<Map<String, dynamic>> items, String text})> _load() async {
    final gh = widget.github;
    if (widget.isFile) {
      return (
        items: <Map<String, dynamic>>[],
        text: await gh.getFileContent(widget.owner, widget.repo, widget.path),
      );
    }
    final items = await gh.getRepoContents(widget.owner, widget.repo,
        path: widget.path);
    var readme = '';
    if (widget.path.isEmpty) {
      try {
        readme = await gh.getRepoReadme(widget.owner, widget.repo);
      } catch (_) {
        // No README is normal.
      }
    }
    return (items: items, text: readme);
  }

  @override
  void dispose() {
    _github.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: widget.path.isEmpty ? widget.repo : widget.path.split('/').last,
      body: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: GsSpinner(size: 32));
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(Gs.l),
              child: GsState(friendlyError(snapshot.error)),
            );
          }
          final data = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(Gs.l),
            children: [
              if (widget.isFile)
                GsSelectable(child: Text(data.text, style: g.code))
              else ...[
                GsGroup(children: [
                  for (final item in data.items)
                    GsRow(
                      title: item['type'] == 'dir'
                          ? '${item['name']}/'
                          : item['name'].toString(),
                      mono: true,
                      onTap: () => Navigator.push(
                        context,
                        gsRoute(_GuestPath(
                          github: widget.github,
                          owner: widget.owner,
                          repo: widget.repo,
                          path: item['path'].toString(),
                          isFile: item['type'] != 'dir',
                        )),
                      ),
                    ),
                ]),
                if (data.text.isNotEmpty) ...[
                  const SizedBox(height: Gs.l),
                  GsMarkdown(
                    data: cleanGitHubMarkdown(data.text),
                    onTapLink: (_, href, __) => openLink(href ?? ''),
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}
