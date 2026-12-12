import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../widgets/skeleton_card.dart';

class MyWorkScreen extends StatefulWidget {
  final GitHubService github;

  const MyWorkScreen({super.key, required this.github});

  @override
  State<MyWorkScreen> createState() => _MyWorkScreenState();
}

class _MyWorkScreenState extends State<MyWorkScreen> {
  late Future<List<Map<String, dynamic>>> _assignedFuture;
  late Future<List<Map<String, dynamic>>> _reviewsFuture;
  late Future<List<Map<String, dynamic>>> _openPrsFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _assignedFuture = widget.github.searchIssues('is:open assignee:@me');
    _reviewsFuture = widget.github.searchIssues('is:open is:pr review-requested:@me');
    _openPrsFuture = widget.github.searchIssues('is:open is:pr author:@me');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        title: const Text(
          'My Work',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.orange,
        onRefresh: () async => setState(_load),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _buildSection('Assigned Issues', _assignedFuture),
            const SizedBox(height: 12),
            _buildSection('Review Requests', _reviewsFuture),
            const SizedBox(height: 12),
            _buildSection('My Open PRs', _openPrsFuture),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
      String title, Future<List<Map<String, dynamic>>> future) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        final items = snapshot.data ?? [];
        return ExpansionTile(
          initiallyExpanded: true,
          collapsedBackgroundColor: AppColors.surface(context),
          backgroundColor: AppColors.surface(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          collapsedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            '$title (${items.length})',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.text(context),
            ),
          ),
          children: snapshot.connectionState == ConnectionState.waiting
              ? const [
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: SkeletonCard(height: 56),
                  ),
                ]
              : items.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Nothing here',
                          style: TextStyle(color: AppColors.subtext(context)),
                        ),
                      ),
                    ]
                  : items
                      .take(10)
                      .map((item) => ListTile(
                            title: Text(
                              (item['title'] ?? '').toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text('#${item['number']}'),
                          ))
                      .toList(),
        );
      },
    );
  }
}
