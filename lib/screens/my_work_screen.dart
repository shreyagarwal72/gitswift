import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../services/link_router.dart';
import '../ui/icons.dart';
import 'review_screen.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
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
    return GsScaffold(
      title: 'My Work',
      body: GsRefresh(
        onRefresh: () async => setState(_load),
        child: ListView(
          padding: const EdgeInsets.all(Gs.l),
          children: [
            GsRow(
              card: true,
              glyph: GsGlyph.eye,
              title: 'Needs my review',
              onTap: () => Navigator.push(context,
                  gsRoute(ReviewInboxScreen(github: widget.github))),
            ),
            const SizedBox(height: 12),
            GsRow(
              card: true,
              glyph: GsGlyph.merge,
              title: 'Dependabot pull requests',
              onTap: () => Navigator.push(context,
                  gsRoute(DependabotScreen(github: widget.github))),
            ),
            const SizedBox(height: 12),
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
        final waiting = snapshot.connectionState == ConnectionState.waiting;
        return GsExpandable(
          title: '$title (${items.length})',
          children: waiting
              ? const [
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: SkeletonCard(height: 56),
                  ),
                ]
              : items.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.all(Gs.m),
                        child: Text('Nothing here',
                            style: Gs.of(context).caption),
                      ),
                    ]
                  : [
                      for (final item in items.take(10))
                        GsRow(
                          title: (item['title'] ?? '').toString(),
                          subtitle: '#${item['number']}',
                          onTap: () => openLink(item['html_url'].toString()),
                        ),
                    ],
        );
      },
    );
  }
}
