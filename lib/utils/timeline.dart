/// Turns the issue timeline API payload into what the screens draw.
library;

typedef TimelineJson = Map<String, dynamic>;

enum TimelineIcon { label, person, reference, closed, reopened, rename, push, review, merged, commit, milestone, draft }

sealed class TimelineEntry {
  const TimelineEntry();
}

/// A comment or a review with its body.
class CommentEntry extends TimelineEntry {
  final String author;
  final String body;
  final String? note;
  final DateTime? at;
  const CommentEntry(this.author, this.body, {this.note, this.at});
}

/// A one line event.
class EventEntry extends TimelineEntry {
  final TimelineIcon icon;
  final String text;
  final String? url;
  final DateTime? at;
  const EventEntry(this.icon, this.text, {this.url, this.at});
}

typedef CommitLine = ({String sha, String message, String? url});

/// Consecutive commits pushed to a pull request.
class CommitsEntry extends TimelineEntry {
  final List<CommitLine> commits;
  const CommitsEntry(this.commits);
}

/// What closed an issue: a pull request or a commit.
typedef Closer = ({String label, String url, DateTime at});

String shortSha(Object? sha) {
  final s = '${sha ?? ''}';
  return s.length > 7 ? s.substring(0, 7) : s;
}

DateTime? _date(Object? v) => DateTime.tryParse('${v ?? ''}');

String _login(Object? user) =>
    user is Map ? '${user['login'] ?? 'ghost'}' : 'ghost';

/// [repoUrl] is the web address of the repository, used to link commits.
List<TimelineEntry> parseTimeline(List<TimelineJson> raw,
    {required String repoUrl, List<Closer> closers = const []}) {
  final out = <TimelineEntry>[];
  var commits = <CommitLine>[];
  void flush() {
    if (commits.isEmpty) return;
    out.add(CommitsEntry(commits));
    commits = [];
  }

  for (final e in raw) {
    final kind = '${e['event']}';
    if (kind == 'committed') {
      final sha = '${e['sha'] ?? ''}';
      commits.add((
        sha: shortSha(sha),
        message: '${e['message'] ?? ''}'.split('\n').first,
        url: sha.isEmpty ? null : '$repoUrl/commit/$sha',
      ));
      continue;
    }
    flush();
    final actor = _login(e['actor'] ?? e['user']);
    final at = _date(e['created_at'] ?? e['submitted_at']);
    final sha = e['commit_id']?.toString();
    final commitUrl = sha == null ? null : '$repoUrl/commit/$sha';
    void add(TimelineIcon icon, String text, {String? url}) =>
        out.add(EventEntry(icon, '$actor $text', url: url, at: at));

    switch (kind) {
      case 'commented':
        out.add(CommentEntry(actor, '${e['body'] ?? ''}', at: at));
      case 'reviewed':
        final state = '${e['state']}'.toLowerCase();
        final note = switch (state) {
          'approved' => 'approved these changes',
          'changes_requested' => 'requested changes',
          'dismissed' => 'left a review that was dismissed',
          _ => 'reviewed',
        };
        final body = '${e['body'] ?? ''}';
        if (body.trim().isEmpty) {
          add(TimelineIcon.review, note);
        } else {
          out.add(CommentEntry(actor, body, note: note, at: at));
        }
      case 'line-commented' || 'commit-commented':
        for (final c in e['comments'] as List? ?? const []) {
          if (c is! Map) continue;
          out.add(CommentEntry(_login(c['user']), '${c['body'] ?? ''}',
              note: c['path'] != null
                  ? 'commented on ${c['path']}'
                  : 'commented on a commit',
              at: _date(c['created_at'])));
        }
      case 'labeled':
        add(TimelineIcon.label, 'added the ${e['label']?['name']} label');
      case 'unlabeled':
        add(TimelineIcon.label, 'removed the ${e['label']?['name']} label');
      case 'assigned' || 'unassigned':
        final who = _login(e['assignee']);
        final on = kind == 'assigned';
        add(
            TimelineIcon.person,
            who == actor
                ? (on ? 'self-assigned this' : 'removed their assignment')
                : (on ? 'assigned $who' : 'unassigned $who'));
      case 'referenced':
        add(TimelineIcon.reference,
            sha == null ? 'referenced this' : 'referenced this in ${shortSha(sha)}',
            url: commitUrl);
      case 'cross-referenced':
        final src = e['source']?['issue'];
        if (src is! Map) break;
        final type = src['pull_request'] != null ? 'pull request' : 'issue';
        final repo = src['repository']?['full_name'];
        final where = repo != null && !repoUrl.endsWith('/$repo') ? '$repo' : '';
        add(TimelineIcon.reference,
            'mentioned this in $type $where#${src['number']}: ${src['title']}',
            url: src['html_url']?.toString());
      case 'closed':
        Closer? closer;
        for (final c in closers) {
          if (at != null && c.at.difference(at).inSeconds.abs() <= 5) {
            closer = c;
          }
        }
        if (closer != null) {
          add(TimelineIcon.closed, 'closed this in ${closer.label}',
              url: closer.url);
        } else if (sha != null) {
          add(TimelineIcon.closed, 'closed this in ${shortSha(sha)}',
              url: commitUrl);
        } else {
          add(TimelineIcon.closed, 'closed this');
        }
      case 'reopened':
        add(TimelineIcon.reopened, 'reopened this');
      case 'renamed':
        add(TimelineIcon.rename,
            'renamed this from "${e['rename']?['from']}" to "${e['rename']?['to']}"');
      case 'head_ref_force_pushed':
        add(TimelineIcon.push,
            sha == null ? 'force-pushed the branch' : 'force-pushed to ${shortSha(sha)}',
            url: commitUrl);
      case 'head_ref_deleted':
        add(TimelineIcon.push, 'deleted the branch');
      case 'head_ref_restored':
        add(TimelineIcon.push, 'restored the branch');
      case 'review_requested' || 'review_request_removed':
        final who = e['requested_reviewer'] != null
            ? _login(e['requested_reviewer'])
            : '${e['requested_team']?['name'] ?? 'a team'}';
        add(
            TimelineIcon.review,
            kind == 'review_requested'
                ? 'requested a review from $who'
                : 'removed the review request for $who');
      case 'merged':
        add(TimelineIcon.merged,
            sha == null ? 'merged this' : 'merged commit ${shortSha(sha)}',
            url: commitUrl);
      case 'milestoned':
        add(TimelineIcon.milestone,
            'added this to the ${e['milestone']?['title']} milestone');
      case 'demilestoned':
        add(TimelineIcon.milestone,
            'removed this from the ${e['milestone']?['title']} milestone');
      case 'ready_for_review':
        add(TimelineIcon.draft, 'marked this ready for review');
      case 'convert_to_draft':
        add(TimelineIcon.draft, 'converted this to a draft');
      // Subscriptions, mentions and the like are noise here.
    }
  }
  flush();
  return out;
}

/// Everyone who wrote or did something in the thread.
Set<String> timelineParticipants(TimelineJson issue, List<TimelineJson> raw) => {
      for (final e in [issue, ...raw])
        for (final u in [e['user'], e['actor']])
          if (u is Map && u['login'] != null) '${u['login']}',
    };
