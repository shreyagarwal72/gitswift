/// The tabs of the Explore page.
enum ExploreTab { trending, active, popular }

/// GitHub search has no trending feed, so each tab is a search that comes
/// close: new and starred, pushed this week, or most starred.
String exploreQuery({
  required ExploreTab tab,
  required DateTime now,
  String text = '',
  String? topic,
  String? language,
  bool android = false,
}) {
  String day(int back) =>
      now.subtract(Duration(days: back)).toIso8601String().substring(0, 10);
  final words = text.trim();
  return [
    if (words.isNotEmpty)
      words
    else
      ...switch (tab) {
        ExploreTab.trending => ['created:>${day(30)}', 'stars:>50'],
        ExploreTab.active => ['pushed:>${day(7)}', 'stars:>500'],
        ExploreTab.popular => ['stars:>1000'],
      },
    if (android) 'topic:android',
    if (topic != null) 'topic:$topic',
    if (language != null) 'language:$language',
  ].join(' ');
}
