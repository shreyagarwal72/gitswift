import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../widgets/common.dart';
import 'detail_screen.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../ui/icons.dart';

class GistsScreen extends StatefulWidget {
  final GitHubService github;

  const GistsScreen({super.key, required this.github});

  @override
  State<GistsScreen> createState() => _GistsScreenState();
}

class _GistsScreenState extends State<GistsScreen> {
  late Future<List<Map<String, dynamic>>> _future =
      widget.github.getUserGists();

  @override
  Widget build(BuildContext context) {
    return GsScaffold(
      title: 'My Gists',
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: const [
                GsSkeleton(height: 64),
                SizedBox(height: 10),
                GsSkeleton(height: 64),
                SizedBox(height: 10),
                GsSkeleton(height: 64),
              ],
            );
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(Gs.l),
              child: GsState(
                friendlyError(snapshot.error),
                onRetry: () => setState(() {
                  _future = widget.github.getUserGists();
                }),
              ),
            );
          }
          final gists = snapshot.data ?? [];
          if (gists.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(Gs.l),
              child: GsState('No gists found'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(Gs.l),
            itemCount: gists.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final g = gists[index];
              final files = (g['files'] as Map?)?.keys.join(', ') ?? 'gist';
              final desc = (g['description'] ?? 'No description').toString();
              return GsRow(
                card: true,
                glyph: GsGlyph.gist,
                iconColor: Gs.accent,
                title: files,
                subtitle: desc,
                mono: true,
                onTap: () => Navigator.push(
                  context,
                  gsRoute(DetailScreen(
                    title: 'Gist',
                    body: '**$files**\n\n$desc',
                    url: (g['html_url'] ?? '').toString(),
                  )),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
