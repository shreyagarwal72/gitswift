import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'code_viewer_screen.dart';
import 'detail_screen.dart' show openUrl;

/// A gist and its files.
class GistScreen extends StatefulWidget {
  final GitHubService github;
  final String id;

  const GistScreen({super.key, required this.github, required this.id});

  @override
  State<GistScreen> createState() => _GistScreenState();
}

class _GistScreenState extends State<GistScreen> {
  late Future<Map<String, dynamic>> _future = widget.github.getGist(widget.id);

  bool _starred = false;
  // Only the owner can delete, so the button waits for this.
  bool _mine = false;

  @override
  void initState() {
    super.initState();
    _loadRights();
  }

  Future<void> _loadRights() async {
    try {
      final gist = await _future;
      final me = await widget.github.getAuthenticatedUser();
      final starred = await widget.github.isGistStarred(widget.id);
      if (!mounted) return;
      setState(() {
        _mine = gist['owner']?['login'] == me['login'];
        _starred = starred;
      });
    } catch (_) {
      // The page shows load errors itself.
    }
  }

  Future<void> _toggleStar() async {
    final on = !_starred;
    final ok = await runAction(
        context, () => widget.github.starGist(widget.id, on),
        success: on ? 'Starred' : 'Unstarred', buzz: true);
    if (ok && mounted) setState(() => _starred = on);
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'Gist',
      actions: [
        GsIconButton(GsGlyph.star,
            label: _starred ? 'Unstar gist' : 'Star gist',
            color: _starred ? Gs.accent : null,
            onTap: _toggleStar),
        if (_mine)
          GsIconButton(GsGlyph.trash,
            label: 'Delete gist',
            onTap: () async {
              final yes = await gsConfirm(context, 'Delete this gist?',
                  message: 'This cannot be undone.', confirm: 'Delete');
              if (!yes || !context.mounted) return;
              final ok = await runAction(
                  context, () => widget.github.deleteGist(widget.id),
                  success: 'Gist deleted');
              if (ok && context.mounted) Navigator.pop(context);
            }),
        GsIconButton(GsGlyph.external,
            label: 'Open on GitHub',
            onTap: () => openUrl('https://gist.github.com/${widget.id}')),
      ],
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: const [GsSkeleton(height: 64), SizedBox(height: Gs.s), GsSkeleton(height: 64)],
            );
          }
          if (snapshot.hasError) {
            return ListView(padding: const EdgeInsets.all(Gs.l), children: [
              GsState(friendlyError(snapshot.error),
                  onRetry: () {
                setState(() => _future = widget.github.getGist(widget.id));
                _loadRights();
              }),
            ]);
          }
          final gist = snapshot.data!;
          final desc = (gist['description'] ?? '').toString();
          final owner = (gist['owner']?['login'] ?? 'anonymous').toString();
          final files = ((gist['files'] as Map?) ?? const {})
              .values
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
            children: [
              GsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(desc.isEmpty ? 'No description' : desc,
                        style: g.body),
                    const SizedBox(height: Gs.s),
                    Text('by $owner · ${files.length} files',
                        style: g.caption),
                  ],
                ),
              ),
              const SizedBox(height: Gs.l),
              GsGroup(label: 'Files', children: [
                for (final f in files)
                  GsRow(
                    glyph: GsGlyph.file,
                    mono: true,
                    title: (f['filename'] ?? '').toString(),
                    subtitle: '${f['language'] ?? 'Text'} · ${f['size'] ?? 0} bytes',
                    onTap: () {
                      final content = f['content'];
                      if (content == null || f['truncated'] == true) {
                        showGsToast(context,
                            'This file is too large to show here.',
                            error: true);
                        return;
                      }
                      Navigator.push(
                        context,
                        gsRoute(CodeViewerScreen(
                          fileName: (f['filename'] ?? '').toString(),
                          content: content.toString(),
                        )),
                      );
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
