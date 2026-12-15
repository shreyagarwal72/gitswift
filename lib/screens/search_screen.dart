import '../services/link_router.dart';
import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/extra_components.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'issue_screen.dart';

/// Search people, code, issues and pull requests.
class SearchScreen extends StatefulWidget {
  final GitHubService github;
  const SearchScreen({super.key, required this.github});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  int _tab = 0;
  String _query = '';
  Future<List<Map<String, dynamic>>>? _results;

  void _run() {
    if (_query.trim().isEmpty) return;
    final q = _query.trim();
    final gh = widget.github;
    setState(() {
      _results = switch (_tab) {
        0 => gh.searchUsers(q),
        1 => gh.searchCode(q),
        _ => gh.searchIssues(q),
      }
        ..ignore();
    });
  }

  Widget _row(Map<String, dynamic> item) {
    if (_tab == 0) {
      final login = item['login'].toString();
      return GsRow(
        glyph: GsGlyph.person,
        title: login,
        subtitle: 'Tap to open, hold to follow',
        onTap: () => openLink(item['html_url'].toString()),
      ).withLongPress(() => runAction(
          context, () => widget.github.followUser(login),
          success: 'Following $login'));
    }
    if (_tab == 1) {
      return GsRow(
        glyph: GsGlyph.code,
        title: item['name'].toString(),
        subtitle: '${item['repository']?['full_name']} · ${item['path']}',
        onTap: () => openLink(item['html_url'].toString()),
      );
    }
    final parts = item['repository_url'].toString().split('/');
    return GsRow(
      glyph: item['pull_request'] != null ? GsGlyph.pr : GsGlyph.issue,
      title: item['title'].toString(),
      subtitle: '${parts[parts.length - 2]}/${parts.last} #${item['number']}',
      onTap: () => Navigator.push(
        context,
        gsRoute(IssueScreen(
          github: widget.github,
          owner: parts[parts.length - 2],
          repo: parts.last,
          number: (item['number'] as num).toInt(),
        )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GsScaffold(
      title: 'Search',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, Gs.l),
        children: [
          GsSearchField(
            hint: 'Search GitHub...',
            onSubmitted: (v) {
              _query = v;
              _run();
            },
          ),
          const SizedBox(height: Gs.m),
          GsSegmented(
            options: const ['People', 'Code', 'Issues'],
            selectedIndex: _tab,
            onChanged: (i) {
              setState(() {
                _tab = i;
                _results = null;
              });
              _run();
            },
          ),
          const SizedBox(height: Gs.s),
          GsFilterBar(
            options: const ['is:open', 'is:pr', 'sort:stars', 'author:@me'],
            selected: {
              if (_query.contains('is:open')) 0,
              if (_query.contains('is:pr')) 1,
              if (_query.contains('sort:stars')) 2,
              if (_query.contains('author:@me')) 3,
            },
            onToggle: (i) {
              const tokens = ['is:open', 'is:pr', 'sort:stars', 'author:@me'];
              final tok = tokens[i];
              setState(() {
                if (_query.contains(tok)) {
                  _query = _query.replaceAll(tok, '').trim();
                } else {
                  _query = _query.trim().isEmpty ? tok : '${_query.trim()} $tok';
                }
              });
              _run();
            },
            onClear: () {
              setState(() => _query = '');
              _run();
            },
          ),
          const SizedBox(height: Gs.m),
          if (_results != null)
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _results,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const GsSkeleton(height: 120);
                }
                if (snapshot.hasError) {
                  return GsState(friendlyError(snapshot.error), onRetry: _run);
                }
                final items = snapshot.data ?? [];
                if (items.isEmpty) return const GsState('No results');
                return GsGroup(children: [for (final i in items) _row(i)]);
              },
            ),
        ],
      ),
    );
  }
}

extension on Widget {
  Widget withLongPress(VoidCallback action) =>
      GestureDetector(onLongPress: action, child: this);
}
