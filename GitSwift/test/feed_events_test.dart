import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/feed_events.dart';
import 'package:gitswift/utils/share_urls.dart';

Map<String, dynamic> event(String type, [Map<String, dynamic>? payload]) => {
      'id': '1',
      'type': type,
      'actor': {'login': 'ann'},
      'repo': {'name': 'o/r'},
      'created_at': '2026-01-02T03:04:05Z',
      'payload': payload ?? {},
    };

void main() {
  final urls = GitHubUrls();
  FeedEvent? parse(String type, [Map<String, dynamic>? payload]) =>
      parseFeedEvent(event(type, payload), urls);

  test('star, fork and push', () {
    expect(parse('WatchEvent')!.title, 'ann starred o/r');
    final fork = parse('ForkEvent', {
      'forkee': {'full_name': 'ann/r'}
    })!;
    expect(fork.url, 'https://github.com/ann/r');
    final push =
        parse('PushEvent', {'ref': 'refs/heads/main', 'head': 'abc'})!;
    expect(push.detail, 'main');
    expect(push.url, 'https://github.com/o/r/commit/abc');
  });

  test('only opened pull requests and issues, with or without a title', () {
    final pull = parse('PullRequestEvent', {
      'action': 'opened',
      'number': 7,
      'pull_request': {'number': 7},
    })!;
    expect(pull.title, 'ann opened pull request #7 in o/r');
    expect(pull.detail, '');
    expect(pull.url, 'https://github.com/o/r/pull/7');
    final issue = parse('IssuesEvent', {
      'action': 'opened',
      'issue': {'number': 2, 'title': 'Bug'},
    })!;
    expect(issue.detail, 'Bug');
    expect(parse('IssuesEvent', {'action': 'closed'}), isNull);
  });

  test('release and create', () {
    final rel = parse('ReleaseEvent', {
      'action': 'published',
      'release': {'tag_name': 'v2', 'name': 'Two'},
    })!;
    expect(rel.url, 'https://github.com/o/r/releases/tag/v2');
    expect(parse('CreateEvent', {'ref_type': 'repository'})!.title,
        'ann created o/r');
    expect(parse('CreateEvent', {'ref_type': 'branch', 'ref': 'a/b'})!.url,
        'https://github.com/o/r/tree/a/b');
  });

  test('unknown and broken entries are skipped', () {
    expect(parse('GollumEvent'), isNull);
    expect(parseFeed([{}, event('WatchEvent')], urls).length, 1);
  });

  test('feedAge', () {
    final now = DateTime.utc(2026, 1, 31);
    expect(feedAge(null, now), '');
    expect(feedAge(now.subtract(const Duration(hours: 3)), now), '3h ago');
    expect(feedAge(DateTime.utc(2025, 1, 1), now), '2025-01-01');
  });
}
