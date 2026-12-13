import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/explore/explore_query.dart';
import 'package:gitswift/explore/hidden_repos.dart';

void main() {
  final now = DateTime.utc(2026, 12, 13);

  test('trending looks at new repositories and sorts by stars', () {
    final q = ExploreQuery.build(
        ExploreTab.trending, const ExploreFilters(), now);
    expect(q.q, contains('created:>2026-11-13'));
    expect(q.q, contains('topic:android'));
    expect(q.sort, 'stars');
  });

  test('new releases looks at recent pushes and sorts by update time', () {
    final q = ExploreQuery.build(
        ExploreTab.newReleases, const ExploreFilters(), now);
    expect(q.q, contains('pushed:>2026-11-29'));
    expect(q.sort, 'updated');
  });

  test('most popular asks for many stars', () {
    final q = ExploreQuery.build(
        ExploreTab.mostPopular, const ExploreFilters(), now);
    expect(q.q, contains('stars:>1000'));
  });

  test('filters add category, language and drop the Android topic', () {
    final q = ExploreQuery.build(
      ExploreTab.mostPopular,
      const ExploreFilters(
        category: ExploreCategory('Privacy', 'privacy'),
        language: 'C++',
        androidOnly: false,
        sort: ExploreSort.forks,
      ),
      now,
    );
    expect(q.q, contains('topic:privacy'));
    expect(q.q, contains('language:"C++"'));
    expect(q.q, isNot(contains('topic:android')));
    expect(q.sort, 'forks');
  });

  test('typed text replaces the default star floor', () {
    final q = ExploreQuery.build(ExploreTab.mostPopular,
        const ExploreFilters(text: 'browser'), now);
    expect(q.q, startsWith('browser'));
    expect(q.q, isNot(contains('stars:>1000')));
  });

  group('ReleaseBrief and visibility', () {
    Map<String, dynamic> release(String file, String published) => {
          'tag_name': 'v1.2.3',
          'published_at': published,
          'assets': [
            {'name': file}
          ],
        };

    test('detects an APK', () {
      expect(ReleaseBrief.from(release('a.apk', '2026-12-01T00:00:00Z'))!.hasApk,
          isTrue);
      expect(ReleaseBrief.from(release('a.zip', '2026-12-01T00:00:00Z'))!.hasApk,
          isFalse);
      expect(ReleaseBrief.from(null), isNull);
    });

    test('Android only hides repos without an APK once known', () {
      final zip = ReleaseBrief.from(release('a.zip', '2026-12-01T00:00:00Z'));
      bool vis(ReleaseBrief? b, {bool loaded = true}) => ExploreVisibility.visible(
          tab: ExploreTab.trending,
          androidOnly: true,
          brief: b,
          loaded: loaded,
          now: now);
      expect(vis(zip), isFalse);
      expect(vis(null), isFalse);
      expect(vis(null, loaded: false), isTrue);
    });

    test('new releases tab hides old releases', () {
      bool vis(String date) => ExploreVisibility.visible(
          tab: ExploreTab.newReleases,
          androidOnly: false,
          brief: ReleaseBrief.from(release('a.apk', date)),
          loaded: true,
          now: now);
      expect(vis('2026-12-10T00:00:00Z'), isTrue);
      expect(vis('2026-01-10T00:00:00Z'), isFalse);
    });
  });

  test('hidden repos are matched without regard to case', () {
    final set = HiddenRepos.decode('["Owner/Repo", 5]');
    expect(set, {'owner/repo'});
    expect(set.contains(HiddenRepos.key('OWNER/REPO')), isTrue);
    expect(HiddenRepos.decode('nope'), isEmpty);
  });
}
