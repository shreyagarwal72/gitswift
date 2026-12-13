import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'github_service.dart';

typedef Json = Map<String, dynamic>;

/// The parts of the home screen, in their default order.
enum HomeSection {
  needs('Needs you'),
  repos('Your repositories'),
  shortcuts('Shortcuts'),
  feed('Feed');

  final String label;
  const HomeSection(this.label);
}

const maxPins = 6;

/// How one account arranged its home screen.
class HomeLayout {
  final List<HomeSection> order;
  final Set<HomeSection> hidden;
  final List<String> pins;

  const HomeLayout({
    this.order = HomeSection.values,
    this.hidden = const {},
    this.pins = const [],
  });

  HomeLayout copyWith({
    List<HomeSection>? order,
    Set<HomeSection>? hidden,
    List<String>? pins,
  }) =>
      HomeLayout(
        order: order ?? this.order,
        hidden: hidden ?? this.hidden,
        pins: pins ?? this.pins,
      );

  /// Moves a section up (-1) or down (1).
  HomeLayout move(HomeSection section, int by) {
    final next = [...order];
    final from = next.indexOf(section);
    final to = (from + by).clamp(0, next.length - 1);
    next
      ..removeAt(from)
      ..insert(to, section);
    return copyWith(order: next);
  }

  /// Pins or unpins "owner/repo". A full list is left as it is.
  HomeLayout togglePin(String fullName) {
    if (pins.contains(fullName)) {
      return copyWith(pins: [...pins]..remove(fullName));
    }
    if (pins.length >= maxPins) return this;
    return copyWith(pins: [...pins, fullName]);
  }

  String encode() => jsonEncode({
        'order': [for (final s in order) s.name],
        'hidden': [for (final s in hidden) s.name],
        'pins': pins,
      });

  /// Unreadable or missing data gives the default layout.
  static HomeLayout decode(String? raw) {
    if (raw == null) return const HomeLayout();
    try {
      final data = jsonDecode(raw) as Map;
      HomeSection? byName(Object? name) {
        for (final s in HomeSection.values) {
          if (s.name == name) return s;
        }
        return null;
      }

      final order = <HomeSection>[
        for (final n in data['order'] as List)
          if (byName(n) != null) byName(n)!,
      ];
      // Sections added in a later version go at the end.
      for (final s in HomeSection.values) {
        if (!order.contains(s)) order.add(s);
      }
      return HomeLayout(
        order: order,
        hidden: {
          for (final n in data['hidden'] as List)
            if (byName(n) != null) byName(n)!,
        },
        pins: [for (final p in data['pins'] as List) p.toString()],
      );
    } catch (_) {
      return const HomeLayout();
    }
  }
}

const _storage = FlutterSecureStorage();

String _key(GitHubService github, String login) =>
    'gitswift_home_${github.apiBase}_$login';

Future<HomeLayout> loadHomeLayout(GitHubService github) async {
  try {
    final login = (await github.getAuthenticatedUser())['login'].toString();
    return HomeLayout.decode(await _storage.read(key: _key(github, login)));
  } catch (_) {
    return const HomeLayout();
  }
}

Future<void> saveHomeLayout(GitHubService github, HomeLayout layout) async {
  final login = (await github.getAuthenticatedUser())['login'].toString();
  await _storage.write(key: _key(github, login), value: layout.encode());
}

/// The newest finished run of each workflow on [branch], if it failed. Runs
/// come from GitHub newest first.
List<Json> failingRuns(List<Json> runs, String branch) {
  final seen = <Object?>{};
  return [
    for (final run in runs)
      if (run['head_branch'] == branch &&
          run['status'] == 'completed' &&
          seen.add(run['workflow_id']) &&
          run['conclusion'] == 'failure')
        run,
  ];
}

class NeedsYou {
  final int reviews;
  final int issues;
  final List<Json> failed;
  const NeedsYou(this.reviews, this.issues, this.failed);

  bool get isEmpty => reviews == 0 && issues == 0 && failed.isEmpty;
}

const reviewQuery = 'is:open is:pr review-requested:@me';
const assignedQuery = 'is:open is:issue assignee:@me';
const myPrsQuery = 'is:open is:pr author:@me';

/// Kept for a short while, so switching tabs does not use up the search limit.
final _needs = Expando<({DateTime at, Future<NeedsYou> value})>();

Future<int> _count(GitHubService github, String query) async {
  final res = await github.http.get('/search/issues',
      queryParameters: {'q': query, 'per_page': 1});
  return res.data['total_count'] as int;
}

/// Failed builds are only checked on [repos], to protect the rate limit.
Future<NeedsYou> loadNeedsYou(GitHubService github, Future<List<Json>> repos,
    {bool refresh = false}) {
  final saved = _needs[github];
  if (!refresh &&
      saved != null &&
      DateTime.now().difference(saved.at) < const Duration(minutes: 3)) {
    return saved.value;
  }
  Future<NeedsYou> load() async {
    final counts = await Future.wait(
        [_count(github, reviewQuery), _count(github, assignedQuery)]);
    final perRepo = await Future.wait([
      for (final repo in await repos)
        () async {
          try {
            final runs = await github.getWorkflowRuns(
                repo['owner']['login'].toString(), repo['name'].toString());
            return [
              for (final run
                  in failingRuns(runs, repo['default_branch'].toString()))
                {...run, 'repo_full_name': repo['full_name']},
            ];
          } catch (_) {
            // Actions may be off or hidden for this repository.
            return <Json>[];
          }
        }(),
    ]);
    return NeedsYou(counts[0], counts[1], [for (final r in perRepo) ...r]);
  }

  final value = load();
  _needs[github] = (at: DateTime.now(), value: value);
  // A failed load is tried again next time.
  value.then((_) {}, onError: (_) => _needs[github] = null);
  return value;
}

/// Pinned repositories first, then the recently updated ones.
Future<List<Json>> loadHomeRepos(
    GitHubService github, List<String> pins, List<Json> recent) async {
  final byName = {for (final r in recent) r['full_name'].toString(): r};
  final pinned = await Future.wait([
    for (final full in pins)
      () async {
        final known = byName[full];
        if (known != null) return known;
        try {
          final parts = full.split('/');
          return await github.getRepo(parts[0], parts[1]);
        } catch (_) {
          // Deleted, renamed or no longer visible.
          return null;
        }
      }(),
  ]);
  return [
    ...pinned.whereType<Json>(),
    for (final r in recent)
      if (!pins.contains(r['full_name'])) r,
  ];
}
