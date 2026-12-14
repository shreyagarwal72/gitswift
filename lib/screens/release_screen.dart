import 'package:flutter/widgets.dart';
import '../ui/gs_markdown.dart';
import '../install/domain/asset_selector.dart';
import '../install/presentation/install_sheet.dart';
import '../services/downloads.dart';
import '../services/github_service.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/markdown_helper.dart';
import '../utils/share_urls.dart';
import '../widgets/ai_summary_sheet.dart';
import '../widgets/common.dart';
import '../widgets/download_sheet.dart';
import '../widgets/share_actions.dart';
import 'detail_screen.dart' show openUrl;

/// A release: notes and downloadable files.
class ReleaseScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;

  /// A tag, or 'latest'.
  final String tag;

  const ReleaseScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.tag,
  });

  @override
  State<ReleaseScreen> createState() => _ReleaseScreenState();
}

class _ReleaseScreenState extends State<ReleaseScreen> {
  Future<void> _install(Map<String, dynamic> release,
          [Map<String, dynamic>? asset]) =>
      installFromRelease(
        context,
        github: widget.github,
        owner: widget.owner,
        repo: widget.repo,
        release: release,
        asset: asset == null ? null : ReleaseAsset.fromJson(asset),
      );

  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() =>
      widget.github.getRelease(widget.owner, widget.repo, widget.tag);

  static String _size(num bytes) => bytes >= 1048576
      ? '${(bytes / 1048576).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).toStringAsFixed(0)} KB';

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: widget.tag == 'latest' ? 'Latest release' : widget.tag,
      actions: [
        ShareButton(GitHubUrls(widget.github.apiBase)
            .release(widget.owner, widget.repo, widget.tag)),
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
          final r = snapshot.data!;
          final name = (r['name'] ?? '').toString();
          final assets = (r['assets'] as List? ?? const [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          final body = (r['body'] ?? '').toString();
          final date = (r['published_at'] ?? '').toString();
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
            children: [
              GsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name.isEmpty ? (r['tag_name'] ?? '').toString() : name,
                        style: g.heading),
                    const SizedBox(height: Gs.s),
                    Text(
                        [
                          '${widget.owner}/${widget.repo}',
                          (r['tag_name'] ?? '').toString(),
                          if (date.length >= 10) date.substring(0, 10),
                          if (r['prerelease'] == true) 'pre-release',
                        ].join(' · '),
                        style: g.caption),
                  ],
                ),
              ),
              if (body.trim().isNotEmpty) ...[
                const SizedBox(height: Gs.l),
                GsMarkdown(
                  data: cleanGitHubMarkdown(body),
                  selectable: true,
                  onTapLink: (_, href, __) => openLink(href ?? ''),
                ),
              ],
              const SizedBox(height: Gs.l),
              GsRow(
                card: true,
                glyph: GsGlyph.sparkle,
                title: 'AI Summary',
                onTap: () => showAiSummarySheet(
                  context,
                  kind: 'Release',
                  title: name.isEmpty ? (r['tag_name'] ?? '').toString() : name,
                  body: body,
                ),
              ),
              const SizedBox(height: Gs.m),
              GsRow(
                card: true,
                glyph: GsGlyph.folder,
                title: 'Download source (ZIP)',
                onTap: () => startDownload(
                    context,
                    widget.github,
                    DownloadRequest.zip(widget.github.apiBase, widget.owner,
                        widget.repo, r['tag_name']?.toString())),
              ),
              if (assets.any((a) =>
                  (a['name'] ?? '').toString().toLowerCase().endsWith('.apk'))) ...[
                const SizedBox(height: Gs.m),
                GsButton('Install', onTap: () => _install(r)),
              ],
              const SizedBox(height: Gs.m),
              if (assets.isEmpty)
                const GsState('No files attached')
              else
                GsGroup(label: 'Files', children: [
                  for (final a in assets)
                    GsRow(
                      glyph: GsGlyph.upload,
                      title: (a['name'] ?? '').toString(),
                      subtitle:
                          '${_size((a['size'] ?? 0) as num)} · ${a['download_count'] ?? 0} downloads',
                      onTap: () {
                        final name = (a['name'] ?? '').toString().toLowerCase();
                        if (name.endsWith('.apk')) {
                          _install(r, a);
                        } else {
                          openUrl((a['browser_download_url'] ?? '').toString());
                        }
                      },
                    ),
                ]),
            ],
          );
        },
      ),
    );
  }
}
