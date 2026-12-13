import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/share_urls.dart';

void main() {
  final urls = GitHubUrls();

  test('repo, issue, pull, commit and release addresses', () {
    expect(urls.repo('o', 'r'), 'https://github.com/o/r');
    expect(urls.issue('o', 'r', 3), 'https://github.com/o/r/issues/3');
    expect(urls.pull('o', 'r', 4), 'https://github.com/o/r/pull/4');
    expect(urls.commit('o', 'r', 'abc'), 'https://github.com/o/r/commit/abc');
    expect(urls.release('o', 'r', 'v1.0'),
        'https://github.com/o/r/releases/tag/v1.0');
    expect(urls.release('o', 'r', 'latest'),
        'https://github.com/o/r/releases/latest');
  });

  test('file paths are encoded segment by segment', () {
    expect(urls.file('o', 'r', 'a b/c#.dart', ref: 'feature/x'),
        'https://github.com/o/r/blob/feature/x/a%20b/c%23.dart');
    expect(urls.file('o', 'r', 'x.dart'),
        'https://github.com/o/r/blob/HEAD/x.dart');
  });

  test('line anchors', () {
    String at(int line, [int? end]) =>
        urls.file('o', 'r', 'x.dart', ref: 'main', line: line, endLine: end);
    expect(at(5), endsWith('/x.dart#L5'));
    expect(at(5, 9), endsWith('#L5-L9'));
    expect(at(9, 5), endsWith('#L5-L9'));
    expect(at(5, 5), endsWith('#L5'));
    expect(urls.file('o', 'r', 'README.md', line: 2),
        endsWith('/README.md?plain=1#L2'));
  });

  test('GitHub Enterprise uses the server, not github.com', () {
    expect(GitHubUrls('https://ghe.example.com/api/v3').repo('o', 'r'),
        'https://ghe.example.com/o/r');
    expect(GitHubUrls('https://api.corp.ghe.com').repo('o', 'r'),
        'https://corp.ghe.com/o/r');
  });
}
