/// Turns `/users/{login}/received_events` entries into feed rows.
library;

import 'share_urls.dart';

enum FeedKind {
  starred,
  forked,
  pushed,
  openedPull,
  openedIssue,
  released,
  created,
}

class FeedEvent {
  final String id;
  final FeedKind kind;
  final String actor;

  /// `owner/name`.
  final String repo;

  /// One line: who did what, and where.
  final String title;

  /// Issue title, release name or branch; may be empty.
  final String detail;
  final DateTime? at;

  /// Web address the row opens.
  final String url;

  const FeedEvent({
    required this.id,
    required this.kind,
    required this.actor,
    required this.repo,
    required this.title,
    required this.detail,
    required this.at,
    required this.url,
  });
}

Map _map(Object? v) => v is Map ? v : const {};

String _str(Object? v) => v?.toString() ?? '';

/// Null for event types the feed does not show, or unreadable entries.
FeedEvent? parseFeedEvent(Map<String, dynamic> raw, GitHubUrls urls) {
  final actor = _str(_map(raw['actor'])['login']);
  final full = _str(_map(raw['repo'])['name']);
  final parts = full.split('/');
  if (actor.isEmpty || parts.length != 2) return null;
  final owner = parts[0], name = parts[1];
  final payload = _map(raw['payload']);
  final repoUrl = urls.repo(owner, name);

  FeedEvent make(FeedKind kind, String title, String url,
          [String detail = '']) =>
      FeedEvent(
        id: _str(raw['id']),
        kind: kind,
        actor: actor,
        repo: full,
        title: title,
        detail: detail,
        at: DateTime.tryParse(_str(raw['created_at'])),
        url: url,
      );

  switch (raw['type']) {
    case 'WatchEvent':
      return make(FeedKind.starred, '$actor starred $full', repoUrl);
    case 'ForkEvent':
      final forkee = _str(_map(payload['forkee'])['full_name']).split('/');
      return make(
        FeedKind.forked,
        '$actor forked $full',
        forkee.length == 2 ? urls.repo(forkee[0], forkee[1]) : repoUrl,
        forkee.length == 2 ? forkee.join('/') : '',
      );
    case 'PushEvent':
      final branch = _str(payload['ref']).replaceFirst('refs/heads/', '');
      final head = _str(payload['head']);
      return make(
        FeedKind.pushed,
        '$actor pushed to $full',
        head.isEmpty ? repoUrl : urls.commit(owner, name, head),
        branch,
      );
    case 'PullRequestEvent':
    case 'IssuesEvent':
      if (payload['action'] != 'opened') return null;
      final isPull = raw['type'] == 'PullRequestEvent';
      // GitHub sends trimmed pull request objects, so the title may be absent.
      final item = _map(payload[isPull ? 'pull_request' : 'issue']);
      final number = item['number'] ?? payload['number'];
      if (number is! int) return null;
      return make(
        isPull ? FeedKind.openedPull : FeedKind.openedIssue,
        '$actor opened ${isPull ? 'pull request' : 'issue'} #$number in $full',
        isPull
            ? urls.pull(owner, name, number)
            : urls.issue(owner, name, number),
        _str(item['title']),
      );
    case 'ReleaseEvent':
      if (payload['action'] != 'published') return null;
      final release = _map(payload['release']);
      final tag = _str(release['tag_name']);
      return make(
        FeedKind.released,
        '$actor released ${tag.isEmpty ? 'a version' : tag} of $full',
        tag.isEmpty ? repoUrl : urls.release(owner, name, tag),
        _str(release['name']),
      );
    case 'CreateEvent':
      final type = _str(payload['ref_type']);
      final ref = _str(payload['ref']);
      if (type == 'repository') {
        return make(FeedKind.created, '$actor created $full', repoUrl,
            _str(payload['description']));
      }
      if ((type != 'branch' && type != 'tag') || ref.isEmpty) return null;
      return make(
        FeedKind.created,
        '$actor created $type $ref in $full',
        '$repoUrl/tree/${GitHubUrls.encodePath(ref)}',
      );
    default:
      return null;
  }
}

List<FeedEvent> parseFeed(
        List<Map<String, dynamic>> raw, GitHubUrls urls) =>
    [
      for (final e in raw)
        if (parseFeedEvent(e, urls) case final event?) event,
    ];

/// "5m ago", "3h ago", "2d ago", then the date.
String feedAge(DateTime? at, DateTime now) {
  if (at == null) return '';
  final d = now.difference(at);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  if (d.inDays < 30) return '${d.inDays}d ago';
  return at.toIso8601String().split('T').first;
}
