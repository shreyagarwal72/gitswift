import 'package:gitswift/screens/wiki_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/github_link.dart';

void main() {
  parserTests();
  test('finds a link in shared text', () {
    expect(githubLink('see https://github.com/a/b/issues/3.').toString(),
        'https://github.com/a/b/issues/3');
    expect(githubLink('https://evil.example/github.com/a/b'), isNull);
  });
}

GhTarget? _p(String url, {Set<String> hosts = const {}}) =>
    parseGithubUrl(Uri.parse(url), extraHosts: hosts);

void parserTests() {
  group('parseGithubUrl', () {
    test('repositories and their pages', () {
      expect(_p('https://github.com/a/b')!.kind, GhKind.repo);
      expect(_p('https://www.github.com/a/b.git')!.repo, 'b');
      expect(_p('https://github.com/a/b/issues')!.kind, GhKind.issues);
      expect(_p('https://github.com/a/b/pulls')!.kind, GhKind.issues);
      expect(_p('https://github.com/a/b/releases')!.kind, GhKind.releases);
      expect(_p('https://github.com/a/b/actions')!.kind, GhKind.actions);
      expect(_p('https://github.com/a/b/commits/main')!.ref, 'main');
    });

    test('issues, pull requests and commits', () {
      final issue = _p('https://github.com/a/b/issues/12#issuecomment-1')!;
      expect(issue.kind, GhKind.issue);
      expect(issue.number, 12);
      final pull = _p('https://github.com/a/b/pull/7/files')!;
      expect(pull.kind, GhKind.pull);
      expect(pull.number, 7);
      final commit = _p('https://github.com/a/b/commit/abc123')!;
      expect(commit.kind, GhKind.commit);
      expect(commit.id, 'abc123');
    });

    test('files, folders, releases and runs', () {
      final blob = _p('https://github.com/a/b/blob/main/lib/x.dart')!;
      expect(blob.kind, GhKind.blob);
      expect(blob.ref, 'main');
      expect(blob.path, 'lib/x.dart');
      final tree = _p('https://github.com/a/b/tree/dev/lib')!;
      expect(tree.kind, GhKind.tree);
      expect(tree.path, 'lib');
      final tag = _p('https://github.com/a/b/releases/tag/v1.2.0')!;
      expect(tag.kind, GhKind.release);
      expect(tag.id, 'v1.2.0');
      expect(_p('https://github.com/a/b/releases/latest')!.id, 'latest');
      final run = _p('https://github.com/a/b/actions/runs/99')!;
      expect(run.kind, GhKind.run);
      expect(run.id, '99');
    });

    test('people, gists, search and the rest', () {
      expect(_p('https://github.com/octocat')!.kind, GhKind.user);
      expect(_p('https://github.com/orgs/acme/people')!.owner, 'acme');
      expect(_p('https://gist.github.com/octocat/abc')!.id, 'abc');
      expect(_p('https://github.com/search?q=flutter')!.query, 'flutter');
      expect(_p('https://github.com/topics/dart')!.query, 'topic:dart');
      expect(_p('https://github.com/notifications')!.kind,
          GhKind.notifications);
      expect(_p('https://github.com/settings/profile')!.kind, GhKind.account);
      expect(_p('https://github.com/a/b/discussions/4')!.number, 4);
      expect(_p('https://github.com/a/b/discussions')!.kind,
          GhKind.discussions);
      expect(_p('https://github.com/a/b/pulse')!.kind, GhKind.insights);
      expect(_p('https://github.com/a/b/settings')!.kind, GhKind.tools);
      expect(_p('https://github.com/marketplace')!.kind, GhKind.unsupported);
      expect(_p('https://github.com/a/b/wiki')!.kind, GhKind.wiki);
    });

    test('other hosts', () {
      expect(_p('https://example.com/a/b'), isNull);
      expect(_p('https://evil.example/github.com/a/b'), isNull);
      expect(_p('https://ghe.corp/a/b'), isNull);
      expect(_p('https://ghe.corp/a/b', hosts: {'ghe.corp'})!.kind,
          GhKind.repo);
    });
  });

  group('notificationWebUrl', () {
    Map<String, dynamic> n(String api) => {
          'repository': {
            'full_name': 'a/b',
            'html_url': 'https://github.com/a/b'
          },
          'subject': {'url': api},
        };
    test('maps API addresses to web pages', () {
      expect(notificationWebUrl(n('https://api.github.com/repos/a/b/pulls/5')),
          'https://github.com/a/b/pull/5');
      expect(
          notificationWebUrl(n('https://api.github.com/repos/a/b/issues/6')),
          'https://github.com/a/b/issues/6');
      expect(
          notificationWebUrl(n('https://api.github.com/repos/a/b/commits/ff')),
          'https://github.com/a/b/commit/ff');
      expect(
          notificationWebUrl(n('https://api.github.com/repos/a/b/discussions/1')),
          'https://github.com/a/b');
    });

    test('falls back to the repository', () {
      expect(notificationWebUrl({'repository': {'full_name': 'a/b'}}),
          'https://github.com/a/b');
    });
  });

  test('review inbox and code search links', () {
    expect(
        parseGithubUrl(Uri.parse('https://github.com/pulls/review-requested'))!
            .kind,
        GhKind.reviews);
    final t = parseGithubUrl(
        Uri.parse('https://github.com/search?type=code&q=main'))!;
    expect(t.kind, GhKind.codeSearch);
    expect(t.query, 'main');
  });

  test('wiki links', () {
    final t =
        parseGithubUrl(Uri.parse('https://github.com/a/b/wiki/Setup'))!;
    expect(t.kind, GhKind.wiki);
    expect(t.path, 'Setup');
  });

  test('wiki page links become full addresses', () {
    expect(wikiMarkdown('[[My Page]]', 'a', 'b'),
        '[My Page](https://github.com/a/b/wiki/My-Page)');
  });

  test('raw.githubusercontent.com file links', () {
    final t = parseGithubUrl(Uri.parse(
        'https://raw.githubusercontent.com/sameerasw/essentials/main/CONTRIBUTING.md'))!;
    expect(t.kind, GhKind.blob);
    expect(t.owner, 'sameerasw');
    expect(t.repo, 'essentials');
    expect(t.ref, 'main');
    expect(t.path, 'CONTRIBUTING.md');
  });
}
