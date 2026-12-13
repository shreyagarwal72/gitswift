import 'dart:async';
import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Search sheet that jumps to a repository, issue, pull request or file.
Future<void> showCommandPalette(BuildContext context, GitHubService github) =>
    showGsSheet<void>(context, _Palette(github), title: 'Jump to');

/// The GitHub address for direct input like "owner/repo#12" or
/// "owner/repo/path/to/file". Null when it is a plain search.
String? directLink(String input) {
  final m = RegExp(r'^([\w.-]+)/([\w.-]+)(?:#(\d+)|/(.+))?$')
      .firstMatch(input.trim());
  if (m == null) return null;
  final base = 'https://github.com/${m[1]}/${m[2]}';
  if (m[3] != null) return '$base/issues/${m[3]}';
  if (m[4] != null) return '$base/blob/HEAD/${m[4]}';
  return base;
}

class _Palette extends StatefulWidget {
  final GitHubService github;
  const _Palette(this.github);

  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  Timer? _debounce;
  Future<List<({String title, String url})>>? _results;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<List<({String title, String url})>> _find(String q) async {
    final repos = await widget.github.searchRepos(q);
    final issues = await widget.github.searchIssues('$q involves:@me');
    return [
      for (final r in repos.take(5))
        (title: r['full_name'].toString(), url: r['html_url'].toString()),
      for (final i in issues.take(8))
        (
          title: '#${i['number']} ${i['title']}',
          url: i['html_url'].toString()
        ),
    ];
  }

  void _changed(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() => _results = q.trim().length < 2
          ? null
          : (_find(q.trim())..ignore()));
    });
    setState(() => _typed = q);
  }

  String _typed = '';

  void _go(String url) {
    Navigator.pop(context);
    openLink(url);
  }

  @override
  Widget build(BuildContext context) {
    final direct = directLink(_typed);
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
      child: ListView(shrinkWrap: true, children: [
        GsInput(hint: 'Name, owner/repo#12 or owner/repo/file',
            onChanged: _changed),
        const SizedBox(height: Gs.s),
        if (direct != null)
          GsRow(
              glyph: GsGlyph.external,
              title: 'Open ${_typed.trim()}',
              onTap: () => _go(direct)),
        if (_results != null)
          FutureBuilder<List<({String title, String url})>>(
            future: _results,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const GsSkeleton(height: 60);
              }
              if (snap.hasError) {
                return GsState(friendlyError(snap.error),
                    onRetry: () => _changed(_typed));
              }
              final items = snap.data ?? [];
              if (items.isEmpty) return const GsState('No matches');
              return Column(children: [
                for (final i in items)
                  GsRow(title: i.title, onTap: () => _go(i.url)),
              ]);
            },
          ),
      ]),
    );
  }
}
