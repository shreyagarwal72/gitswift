import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/github_service.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Builds a GitHub code search query from the filter boxes.
String codeQuery(String text,
        {String language = '',
        String path = '',
        String repo = '',
        String extension = ''}) =>
    [
      text.trim(),
      if (language.trim().isNotEmpty) 'language:${language.trim()}',
      if (path.trim().isNotEmpty) 'path:${path.trim()}',
      if (repo.trim().isNotEmpty) 'repo:${repo.trim()}',
      if (extension.trim().isNotEmpty) 'extension:${extension.trim()}',
    ].join(' ').trim();

class CodeSearchScreen extends StatefulWidget {
  final GitHubService github;
  final String query;
  const CodeSearchScreen({super.key, required this.github, this.query = ''});

  @override
  State<CodeSearchScreen> createState() => _CodeSearchScreenState();
}

class _CodeSearchScreenState extends State<CodeSearchScreen> {
  static const _key = 'gitswift_saved_searches';
  static const _storage = FlutterSecureStorage();

  late final _text = TextEditingController(text: widget.query);
  final _language = TextEditingController();
  final _path = TextEditingController();
  final _repo = TextEditingController();
  final _extension = TextEditingController();
  Future<List<Map<String, dynamic>>>? _results;
  List<String> _saved = [];
  String _last = '';

  @override
  void initState() {
    super.initState();
    _storage.read(key: _key).then((raw) {
      if (raw != null && mounted) {
        setState(() => _saved = List<String>.from(jsonDecode(raw) as List));
      }
    });
    if (widget.query.isNotEmpty) _search();
  }

  @override
  void dispose() {
    for (final c in [_text, _language, _path, _repo, _extension]) {
      c.dispose();
    }
    super.dispose();
  }

  void _search([String? query]) {
    final q = query ??
        codeQuery(_text.text,
            language: _language.text,
            path: _path.text,
            repo: _repo.text,
            extension: _extension.text);
    if (q.isEmpty) return;
    setState(() {
      _last = q;
      _results = widget.github.searchCode(q)..ignore();
    });
  }

  Future<void> _store(List<String> next) async {
    setState(() => _saved = next);
    await _storage.write(key: _key, value: jsonEncode(next));
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'Code search',
        actions: [
          GsIconButton(GsGlyph.star, label: 'Save this search', onTap: () {
            if (_last.isEmpty || _saved.contains(_last)) return;
            _store([..._saved, _last]);
            showGsToast(context, 'Search saved');
          }),
        ],
        body: ListView(padding: const EdgeInsets.all(Gs.l), children: [
          for (final (c, hint) in [
            (_text, 'Search code'),
            (_language, 'Language'),
            (_path, 'Path'),
            (_repo, 'owner/repo'),
            (_extension, 'Extension'),
          ]) ...[
            GsInput(controller: c, hint: hint),
            const SizedBox(height: Gs.s),
          ],
          GsButton('Search', onTap: _search),
          if (_saved.isNotEmpty) ...[
            const SizedBox(height: Gs.m),
            GsGroup(label: 'Saved (hold to delete)', children: [
              for (final s in _saved)
                GestureDetector(
                  onLongPress: () => _store([..._saved]..remove(s)),
                  child: GsRow(
                      glyph: GsGlyph.star, title: s, onTap: () => _search(s)),
                ),
            ]),
          ],
          const SizedBox(height: Gs.m),
          if (_results == null)
            const GsState('Enter a search to begin')
          else
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _results,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const GsSkeleton(height: 120);
                }
                if (snap.hasError) {
                  return GsState(friendlyError(snap.error),
                      onRetry: () => _search(_last));
                }
                final items = snap.data ?? [];
                if (items.isEmpty) return const GsState('No matches');
                return GsGroup(children: [
                  for (final i in items)
                    GsRow(
                      glyph: GsGlyph.code,
                      title: i['path'].toString(),
                      subtitle: i['repository']?['full_name']?.toString(),
                      onTap: () => openLink(i['html_url'].toString()),
                    ),
                ]);
              },
            ),
        ]),
      );
}
