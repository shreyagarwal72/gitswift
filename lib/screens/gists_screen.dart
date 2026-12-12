import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'detail_screen.dart';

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
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        title: const Text('My Gists',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.orange),
            );
          }
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() {
                _future = widget.github.getUserGists();
              }),
            );
          }
          final gists = snapshot.data ?? [];
          if (gists.isEmpty) {
            return Center(
              child: Text('No gists found',
                  style: TextStyle(color: AppColors.subtext(context))),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: gists.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final g = gists[index];
              final files = (g['files'] as Map?)?.keys.join(', ') ?? 'gist';
              final desc = (g['description'] ?? 'No description').toString();
              return ListTile(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DetailScreen(
                      title: 'Gist',
                      body: '**$files**\n\n$desc',
                      url: (g['html_url'] ?? '').toString(),
                    ),
                  ),
                ),
                tileColor: AppColors.surface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading:
                    const Icon(Icons.snippet_folder_rounded, color: AppColors.orange),
                title: Text(
                  files,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(desc, maxLines: 1, overflow: TextOverflow.ellipsis),
              );
            },
          );
        },
      ),
    );
  }
}
