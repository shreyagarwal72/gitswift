import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';

class GistsScreen extends StatelessWidget {
  final GitHubService github;

  const GistsScreen({super.key, required this.github});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        title: const Text('My Gists',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: github.getUserGists(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.orange),
            );
          }
          final gists = snapshot.data ?? [];
          if (gists.isEmpty) {
            return const Center(
              child: Text('No gists found',
                  style: TextStyle(color: AppColors.textSecondary)),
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
                tileColor: AppColors.cardSurface,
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
