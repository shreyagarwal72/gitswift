import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../services/github_service.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'detail_screen.dart' show openUrl;

/// Turns [[Page]] and [[Title|Page]] into links to the wiki page.
String wikiMarkdown(String source, String owner, String repo) =>
    source.replaceAllMapped(RegExp(r'\[\[([^\]|]+)(?:\|([^\]]+))?\]\]'), (m) {
      final title = m[1]!.trim();
      final page = (m[2] ?? m[1])!.trim().replaceAll(' ', '-');
      return '[$title](https://github.com/$owner/$repo/wiki/'
          '${Uri.encodeComponent(page)})';
    });

/// Reads one wiki page. GitHub has no wiki API, so editing uses the website.
class WikiScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final String page;
  const WikiScreen(
      {super.key,
      required this.github,
      required this.owner,
      required this.repo,
      this.page = 'Home'});

  @override
  State<WikiScreen> createState() => _WikiScreenState();
}

class _WikiScreenState extends State<WikiScreen> {
  late Future<String> _future = _load();

  String get _web =>
      'https://github.com/${widget.owner}/${widget.repo}/wiki/${Uri.encodeComponent(widget.page)}';

  /// Empty when the page does not exist.
  Future<String> _load() async {
    if (widget.github.apiBase != GitHubService.defaultApi) {
      throw const FormatException('Wiki reading works on github.com only.');
    }
    try {
      // The token stays on GitHub hosts: this one serves private wikis.
      final res = await widget.github.http.get<String>(
        'https://raw.githubusercontent.com/wiki/${widget.owner}/'
        '${widget.repo}/${Uri.encodeComponent(widget.page)}.md',
        options: Options(responseType: ResponseType.plain),
      );
      return res.data ?? '';
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return '';
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: widget.page.replaceAll('-', ' '),
        actions: [
          GsIconButton(GsGlyph.edit,
              label: 'Edit on GitHub',
              onTap: () => openUrl('$_web/_edit')),
        ],
        body: FutureBuilder<String>(
          future: _future,
          builder: (context, snap) {
            const pad = EdgeInsets.all(Gs.l);
            if (snap.connectionState == ConnectionState.waiting) {
              return ListView(
                  padding: pad, children: const [GsSkeleton(height: 200)]);
            }
            if (snap.hasError) {
              return ListView(padding: pad, children: [
                GsState(friendlyError(snap.error),
                    onRetry: () => setState(() => _future = _load())),
              ]);
            }
            final text = snap.data ?? '';
            if (text.isEmpty) {
              return ListView(padding: pad, children: const [
                GsState('No Markdown page here. Use edit to create it.')
              ]);
            }
            return ListView(padding: pad, children: [
              MarkdownBody(
                data: wikiMarkdown(text, widget.owner, widget.repo),
                onTapLink: (_, href, __) => openLink(href ?? ''),
              ),
            ]);
          },
        ),
      );
}
