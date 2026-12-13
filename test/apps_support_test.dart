import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/install/data/install_settings.dart';
import 'package:gitswift/install/data/tracked_apps.dart';
import 'package:gitswift/install/domain/release_apk.dart';
import 'package:gitswift/utils/explore_query.dart';

void main() {
  test('exploreQuery builds tab and filter terms', () {
    final now = DateTime.utc(2026, 1, 31);
    expect(exploreQuery(tab: ExploreTab.trending, now: now, android: true),
        'created:>2026-01-01 stars:>50 topic:android');
    expect(
        exploreQuery(
            tab: ExploreTab.popular,
            now: now,
            text: 'music',
            language: 'kotlin'),
        'music language:kotlin');
  });

  test('installer names are checked', () {
    expect(isValidPackageName('com.android.vending'), isTrue);
    expect(isValidPackageName('x; rm -rf /'), isFalse);
    expect(isValidPackageName('single'), isFalse);
  });

  test('TrackedApp survives a round trip', () {
    const app = TrackedApp(
        package: 'a.b', label: 'A', owner: 'o', repo: 'r', tag: 'v1');
    expect(TrackedApp.fromJson(app.toJson()).tag, 'v1');
  });

  test('releaseAssets reads GitHub fields', () {
    final assets = releaseAssets({
      'assets': [
        {'id': 1, 'name': 'x.apk', 'size': 2, 'browser_download_url': 'u'}
      ]
    });
    expect(assets.single.downloadUrl, 'u');
  });
}
