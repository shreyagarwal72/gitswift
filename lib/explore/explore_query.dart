/// The three lists on the Explore page.
enum ExploreTab { trending, newReleases, mostPopular }

enum ExploreSort { auto, stars, updated, forks }

class ExploreCategory {
  final String label;

  /// GitHub topic, or null for "All".
  final String? topic;
  const ExploreCategory(this.label, this.topic);
}

class ExploreFilters {
  /// Free text typed in the search box.
  final String text;
  final ExploreCategory category;

  /// A GitHub language name, or null for any.
  final String? language;
  final ExploreSort sort;

  /// Only repositories whose latest release has an APK.
  final bool androidOnly;

  const ExploreFilters({
    this.text = '',
    this.category = ExploreCategories.all,
    this.language,
    this.sort = ExploreSort.auto,
    this.androidOnly = true,
  });

  ExploreFilters copyWith({
    String? text,
    ExploreCategory? category,
    String? language,
    bool clearLanguage = false,
    ExploreSort? sort,
    bool? androidOnly,
  }) =>
      ExploreFilters(
        text: text ?? this.text,
        category: category ?? this.category,
        language: clearLanguage ? null : (language ?? this.language),
        sort: sort ?? this.sort,
        androidOnly: androidOnly ?? this.androidOnly,
      );
}

class ExploreCategories {
  static const all = ExploreCategory('All', null);
  static const list = [
    all,
    ExploreCategory('Browsers', 'browser'),
    ExploreCategory('Media', 'media-player'),
    ExploreCategory('Privacy', 'privacy'),
    ExploreCategory('Security', 'security'),
    ExploreCategory('Tools', 'utility'),
    ExploreCategory('Developer', 'developer-tools'),
    ExploreCategory('Games', 'game'),
    ExploreCategory('Social', 'social-network'),
  ];
}

const exploreLanguages = [
  'Kotlin',
  'Java',
  'Dart',
  'C++',
  'Rust',
  'Go',
  'Python',
  'TypeScript',
  'JavaScript',
  'C#',
];

/// What to ask GitHub's search for.
class ExploreQuery {
  final String q;

  /// `stars`, `forks`, `updated`, or null for best match.
  final String? sort;
  const ExploreQuery(this.q, this.sort);

  static String _day(DateTime d) {
    final u = d.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year}-${two(u.month)}-${two(u.day)}';
  }

  static String _language(String lang) {
    final plain = RegExp(r'^[A-Za-z0-9]+$').hasMatch(lang);
    return plain ? 'language:$lang' : 'language:"$lang"';
  }

  static ExploreQuery build(ExploreTab tab, ExploreFilters f, DateTime now) {
    final parts = <String>[];
    final text = f.text.trim();
    if (text.isNotEmpty) parts.add(text);

    String defaultSort;
    switch (tab) {
      case ExploreTab.trending:
        // GitHub has no trending API: new repositories that gather stars fast.
        parts.add('created:>${_day(now.subtract(const Duration(days: 30)))}');
        if (text.isEmpty) parts.add('stars:>30');
        defaultSort = 'stars';
      case ExploreTab.newReleases:
        parts.add('pushed:>${_day(now.subtract(const Duration(days: 14)))}');
        if (text.isEmpty) parts.add('stars:>50');
        defaultSort = 'updated';
      case ExploreTab.mostPopular:
        if (text.isEmpty) parts.add('stars:>1000');
        defaultSort = 'stars';
    }

    if (f.androidOnly) parts.add('topic:android');
    final topic = f.category.topic;
    if (topic != null) parts.add('topic:$topic');
    if (f.language != null) parts.add(_language(f.language!));
    parts.add('archived:false');

    final sort = switch (f.sort) {
      ExploreSort.auto => defaultSort,
      ExploreSort.stars => 'stars',
      ExploreSort.updated => 'updated',
      ExploreSort.forks => 'forks',
    };
    return ExploreQuery(parts.join(' '), sort);
  }
}

/// What the card shows about a repository's newest release.
class ReleaseBrief {
  final String tag;
  final bool hasApk;
  final DateTime? published;
  final Map<String, dynamic> release;
  const ReleaseBrief(
      {required this.tag,
      required this.hasApk,
      this.published,
      required this.release});

  static ReleaseBrief? from(Map<String, dynamic>? r) {
    if (r == null) return null;
    final tag = (r['tag_name'] ?? '').toString();
    if (tag.isEmpty) return null;
    final assets = r['assets'];
    final hasApk = assets is List &&
        assets.any((a) =>
            a is Map &&
            (a['name'] ?? '').toString().toLowerCase().endsWith('.apk'));
    return ReleaseBrief(
      tag: tag,
      hasApk: hasApk,
      published: DateTime.tryParse((r['published_at'] ?? '').toString()),
      release: r,
    );
  }
}

class ExploreVisibility {
  /// Decides whether a repository stays in the list once its release is
  /// known. [brief] is null while unknown; [loaded] says the lookup ended.
  static bool visible({
    required ExploreTab tab,
    required bool androidOnly,
    required ReleaseBrief? brief,
    required bool loaded,
    required DateTime now,
  }) {
    if (!loaded) return true;
    if (androidOnly && !(brief?.hasApk ?? false)) return false;
    if (tab == ExploreTab.newReleases) {
      final at = brief?.published;
      if (at == null) return false;
      if (now.difference(at) > const Duration(days: 30)) return false;
    }
    return true;
  }
}
