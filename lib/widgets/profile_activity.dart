import '../screens/detail_screen.dart' show openUrl;
import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';
import 'common.dart';

/// Pinned repositories and the contribution heatmap.
class ProfileActivity extends StatefulWidget {
  final GitHubService github;
  const ProfileActivity({super.key, required this.github});

  @override
  State<ProfileActivity> createState() => _ProfileActivityState();
}

class _ProfileActivityState extends State<ProfileActivity> {
  late final Future<Map<String, dynamic>> _data =
      widget.github.getPinnedAndContributions()..ignore();

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        // Extra, so stay out of the way while loading or if unavailable.
        if (data == null) return const SizedBox.shrink();
        final pinned = data['pinnedItems']['nodes'] as List;
        final calendar =
            data['contributionsCollection']['contributionCalendar'];
        final weeks = calendar['weeks'] as List;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pinned.isNotEmpty) ...[
              GsGroup(label: 'Pinned', children: [
                for (final r in pinned)
                  GsRow(
                    glyph: GsGlyph.repo,
                    title: r['nameWithOwner'].toString(),
                    subtitle: '${r['stargazerCount']} stars',
                    onTap: () => openUrl(r['url'].toString()),
                  ),
              ]),
              const SizedBox(height: Gs.l),
            ],
            Text('${calendar['totalContributions']} contributions this year',
                style: g.heading),
            const SizedBox(height: Gs.s),
            GsCard(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final week in weeks)
                      Column(
                        children: [
                          for (final day in week['contributionDays'] as List)
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                color: _shade(g, day['contributionCount']),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Gs.l),
          ],
        );
      },
    );
  }

  Color _shade(Gs g, int count) {
    if (count == 0) return g.sunken;
    final strength = count < 3 ? 0.35 : (count < 7 ? 0.65 : 1.0);
    return Gs.accent.withOpacity(strength);
  }
}
