import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/diff_parser.dart';
import '../widgets/common.dart';
import 'detail_screen.dart' show openUrl;

/// One commit: message, author, changed files and their diffs.
class CommitScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final String sha;

  const CommitScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.sha,
  });

  @override
  State<CommitScreen> createState() => _CommitScreenState();
}

class _CommitScreenState extends State<CommitScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  final _open = <String>{};

  Future<Map<String, dynamic>> _load() =>
      widget.github.getCommit(widget.owner, widget.repo, widget.sha);

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final short = widget.sha.length > 7 ? widget.sha.substring(0, 7) : widget.sha;
    return GsScaffold(
      title: 'Commit $short',
      actions: [
        GsIconButton(GsGlyph.external,
            label: 'Open on GitHub',
            onTap: () => openUrl(
                'https://github.com/${widget.owner}/${widget.repo}/commit/${widget.sha}')),
      ],
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: const [GsSkeleton(height: 120), SizedBox(height: Gs.s), GsSkeleton(height: 64)],
            );
          }
          if (snapshot.hasError) {
            return ListView(padding: const EdgeInsets.all(Gs.l), children: [
              GsState(friendlyError(snapshot.error),
                  onRetry: () => setState(() => _future = _load())),
            ]);
          }
          final c = snapshot.data!;
          final message = (c['commit']?['message'] ?? '').toString();
          final author = (c['commit']?['author']?['name'] ?? '').toString();
          final date = (c['commit']?['author']?['date'] ?? '').toString();
          final stats = c['stats'] as Map?;
          final files = (c['files'] as List? ?? const [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
            children: [
              GsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(message, style: g.body),
                    const SizedBox(height: Gs.m),
                    Text(
                        [
                          if (author.isNotEmpty) author,
                          if (date.length >= 10) date.substring(0, 10),
                          '${widget.owner}/${widget.repo}',
                        ].join(' · '),
                        style: g.caption),
                    if (stats != null) ...[
                      const SizedBox(height: Gs.s),
                      Text(
                          '${files.length} files · +${stats['additions'] ?? 0} '
                          '−${stats['deletions'] ?? 0}',
                          style: g.caption),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: Gs.l),
              for (final f in files) ...[
                _file(g, f),
                const SizedBox(height: Gs.s),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _file(Gs g, Map<String, dynamic> f) {
    final name = (f['filename'] ?? '').toString();
    final patch = (f['patch'] ?? '').toString();
    final open = _open.contains(name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GsRow(
          card: true,
          glyph: GsGlyph.file,
          title: name,
          subtitle:
              '${f['status'] ?? ''} · +${f['additions'] ?? 0} −${f['deletions'] ?? 0}',
          onTap: () => setState(() {
            if (!_open.remove(name)) _open.add(name);
          }),
        ),
        if (open)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(Gs.s),
            decoration: BoxDecoration(
                color: g.sunken, borderRadius: BorderRadius.circular(12)),
            child: patch.isEmpty
                ? Text('No text changes to show', style: g.caption)
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final l in parsePatch(patch))
                          Container(
                            color: l.text.startsWith('+')
                                ? const Color(0x2A3FB950)
                                : l.text.startsWith('-')
                                    ? const Color(0x2AD92D20)
                                    : null,
                            child: Text(l.text.isEmpty ? ' ' : l.text,
                                style: g.code),
                          ),
                      ],
                    ),
                  ),
          ),
      ],
    );
  }
}
