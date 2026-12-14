import '../utils/timeline.dart';
import 'github_service.dart';

/// An issue or pull request with everything that happened to it.
typedef GsThread = ({
  Map<String, dynamic> issue,
  List<TimelineEntry> entries,
  Set<String> participants,
});

Future<GsThread> loadThread(
    GitHubService github, String owner, String repo, int number) async {
  final issue = await github.getIssue(owner, repo, number);
  final raw = await github.getTimeline(owner, repo, number);
  final html = '${issue['html_url'] ?? ''}';
  final cut = html.lastIndexOf(RegExp(r'/(issues|pull)/'));
  final repoUrl =
      cut > 0 ? html.substring(0, cut) : 'https://github.com/$owner/$repo';

  final closers = <Closer>[];
  if (issue['pull_request'] == null && raw.any((e) => e['event'] == 'closed')) {
    try {
      for (final n in await github.getClosers(owner, repo, number)) {
        final c = n['closer'];
        final at = DateTime.tryParse('${n['createdAt']}');
        if (c is! Map || at == null) continue;
        closers.add((
          label: c['number'] != null
              ? 'pull request #${c['number']}'
              : '${c['abbreviatedOid']}',
          url: '${c['url']}',
          at: at,
        ));
      }
    } catch (_) {
      // Without GraphQL access the commit from REST is shown instead.
    }
  }

  return (
    issue: issue,
    entries: [
      CommentEntry('${issue['user']?['login'] ?? 'ghost'}',
          '${issue['body'] ?? ''}',
          at: DateTime.tryParse('${issue['created_at']}')),
      ...parseTimeline(raw, repoUrl: repoUrl, closers: closers),
    ],
    participants: timelineParticipants(issue, raw),
  );
}
