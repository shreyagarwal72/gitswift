import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Compare two branches/tags/commits (`base...head`) with file diff stats.
class CompareScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final String base;
  final String head;

  const CompareScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    this.base = 'main',
    this.head = 'main',
  });

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  late final TextEditingController _base = TextEditingController(text: widget.base);
  late final TextEditingController _head = TextEditingController(text: widget.head);
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = widget.github.compareRefs(
      widget.owner,
      widget.repo,
      _base.text.trim(),
      _head.text.trim(),
    );
  }

  @override
  void dispose() {
    _base.dispose();
    _head.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'Compare',
      body: ListView(
        padding: const EdgeInsets.all(Gs.l),
        children: [
          GsCard(
            child: Column(
              children: [
                GsInput(controller: _base, hint: 'Base ref (e.g. main)'),
                const SizedBox(height: Gs.s),
                GsInput(controller: _head, hint: 'Head ref (e.g. dev)'),
                const SizedBox(height: Gs.m),
                GsButton('Compare', onTap: () => setState(_load)),
              ],
            ),
          ),
          const SizedBox(height: Gs.l),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const GsSkeleton(height: 120);
              }
              if (snap.hasError) {
                return GsState(friendlyError(snap.error),
                    onRetry: () => setState(_load));
              }
              final data = snap.data ?? const {};
              final commits = (data['commits'] as List?) ?? const [];
              final files = (data['files'] as List?) ?? const [];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${data['status'] ?? 'compared'} · ${commits.length} commits · ${files.length} files',
                    style: g.heading,
                  ),
                  const SizedBox(height: Gs.m),
                  for (final f in files.take(30))
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gs.s),
                      child: GsRow(
                        card: true,
                        glyph: GsGlyph.file,
                        title: (f['filename'] ?? '').toString(),
                        subtitle:
                            '+${f['additions'] ?? 0} / -${f['deletions'] ?? 0} (${f['status'] ?? ''})',
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
