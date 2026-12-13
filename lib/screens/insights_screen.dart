import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Commit activity, code frequency, languages, contributors and traffic.
class InsightsScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;

  const InsightsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
  });

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  late Future<_Data> _future = _load();

  /// Traffic needs push access, so each part fails on its own.
  Future<T?> _try<T>(Future<T> f) async {
    try {
      return await f;
    } catch (_) {
      return null;
    }
  }

  Future<_Data> _load() async {
    final gh = widget.github, o = widget.owner, r = widget.repo;
    final results = await Future.wait<Object?>([
      _try(gh.getCommitActivity(o, r)),
      _try(gh.getCodeFrequency(o, r)),
      _try(gh.getLanguages(o, r)),
      _try(gh.getRepoContributors(o, r)),
      _try(gh.getRepoTrafficViews(o, r)),
      _try(gh.getClones(o, r)),
      _try(gh.getReferrers(o, r)),
      _try(gh.getPopularPaths(o, r)),
    ]);
    return _Data(
      commits: results[0] as List<int>? ?? const [],
      frequency: results[1] as List<(int, int)>? ?? const [],
      languages: results[2] as Map<String, int>? ?? const {},
      contributors: results[3] as List<Map<String, dynamic>>? ?? const [],
      views: results[4] as Map<String, dynamic>?,
      clones: results[5] as Map<String, dynamic>?,
      referrers: results[6] as List<Map<String, dynamic>>? ?? const [],
      paths: results[7] as List<Map<String, dynamic>>? ?? const [],
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'Insights',
      body: GsRefresh(
        onRefresh: () async => setState(() => _future = _load()),
        child: FutureBuilder<_Data>(
          future: _future,
          builder: (context, snapshot) {
            const pad = EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40);
            if (!snapshot.hasData && !snapshot.hasError) {
              return ListView(padding: pad, children: const [
                GsSkeleton(height: 140),
                SizedBox(height: Gs.s),
                GsSkeleton(height: 140),
              ]);
            }
            if (snapshot.hasError) {
              return ListView(padding: pad, children: [
                GsState(friendlyError(snapshot.error),
                    onRetry: () => setState(() => _future = _load())),
              ]);
            }
            final d = snapshot.data!;
            final totalBytes =
                d.languages.values.fold<int>(0, (a, b) => a + b);
            final langs = d.languages.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            return ListView(padding: pad, children: [
              _section(g, 'Commits per week (last year)',
                  d.commits.isEmpty
                      ? Text(
                          'GitHub is still working this out. Pull to refresh in a minute.',
                          style: g.caption)
                      : _Bars(values: [for (final c in d.commits) c.toDouble()])),
              _section(g, 'Code frequency (last 26 weeks)',
                  d.frequency.isEmpty
                      ? Text('No data yet', style: g.caption)
                      : Column(children: [
                          _Bars(values: [
                            for (final f in _tail(d.frequency, 26)) f.$1.toDouble()
                          ], color: const Color(0xFF3FB950)),
                          const SizedBox(height: Gs.s),
                          _Bars(values: [
                            for (final f in _tail(d.frequency, 26)) f.$2.toDouble()
                          ], color: Gs.danger),
                          const SizedBox(height: 4),
                          Text('Green: lines added. Red: lines removed.',
                              style: g.caption),
                        ])),
              _section(
                  g,
                  'Languages',
                  totalBytes == 0
                      ? Text('No code detected', style: g.caption)
                      : Column(children: [
                          for (final e in langs.take(8))
                            _Meter(
                                label: e.key,
                                fraction: e.value / totalBytes,
                                trailing:
                                    '${(100 * e.value / totalBytes).toStringAsFixed(1)}%'),
                        ])),
              _section(
                  g,
                  'Top contributors',
                  d.contributors.isEmpty
                      ? Text('No data', style: g.caption)
                      : Column(children: [
                          for (final c in d.contributors.take(8))
                            _Meter(
                                label: c['login'].toString(),
                                fraction: (c['contributions'] as num) /
                                    (d.contributors.first['contributions'] as num),
                                trailing: '${c['contributions']}'),
                        ])),
              _section(
                  g,
                  'Traffic (last 14 days)',
                  d.views == null && d.clones == null
                      ? Text('Traffic needs push access to the repository.',
                          style: g.caption)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (d.views != null)
                              Text(
                                  '${d.views!['count']} views · ${d.views!['uniques']} unique',
                                  style: g.body),
                            if (d.views != null)
                              _Bars(values: [
                                for (final v in (d.views!['views'] as List))
                                  (v['count'] as num).toDouble()
                              ]),
                            const SizedBox(height: Gs.s),
                            if (d.clones != null)
                              Text(
                                  '${d.clones!['count']} clones · ${d.clones!['uniques']} unique',
                                  style: g.body),
                            if (d.clones != null)
                              _Bars(values: [
                                for (final v in (d.clones!['clones'] as List))
                                  (v['count'] as num).toDouble()
                              ]),
                          ],
                        )),
              if (d.referrers.isNotEmpty)
                _section(g, 'Top referrers', Column(children: [
                  for (final r in d.referrers.take(6))
                    _Meter(
                        label: r['referrer'].toString(),
                        fraction: (r['count'] as num) /
                            (d.referrers.first['count'] as num),
                        trailing: '${r['count']}'),
                ])),
              if (d.paths.isNotEmpty)
                _section(g, 'Popular pages', Column(children: [
                  for (final p in d.paths.take(6))
                    _Meter(
                        label: p['path'].toString(),
                        fraction: (p['count'] as num) /
                            (d.paths.first['count'] as num),
                        trailing: '${p['count']}'),
                ])),
            ]);
          },
        ),
      ),
    );
  }

  static List<T> _tail<T>(List<T> l, int n) =>
      l.length <= n ? l : l.sublist(l.length - n);

  Widget _section(Gs g, String title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: Gs.l),
        child: GsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: g.heading.copyWith(fontSize: Gs.fsHeading)),
              const SizedBox(height: Gs.m),
              child,
            ],
          ),
        ),
      );
}

class _Data {
  final List<int> commits;
  final List<(int, int)> frequency;
  final Map<String, int> languages;
  final List<Map<String, dynamic>> contributors;
  final Map<String, dynamic>? views;
  final Map<String, dynamic>? clones;
  final List<Map<String, dynamic>> referrers;
  final List<Map<String, dynamic>> paths;

  _Data({
    required this.commits,
    required this.frequency,
    required this.languages,
    required this.contributors,
    required this.views,
    required this.clones,
    required this.referrers,
    required this.paths,
  });
}

/// A row of bars scaled to the largest value.
class _Bars extends StatelessWidget {
  final List<double> values;
  final Color? color;

  const _Bars({required this.values, this.color});

  @override
  Widget build(BuildContext context) {
    final top = values.fold<double>(0, (a, b) => b > a ? b : a);
    return SizedBox(
      height: 64,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 0.5),
                child: FractionallySizedBox(
                  heightFactor: top == 0 ? 0.02 : (v / top).clamp(0.02, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color ?? Gs.accent,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A label, a horizontal bar and a number.
class _Meter extends StatelessWidget {
  final String label;
  final double fraction;
  final String trailing;

  const _Meter(
      {required this.label, required this.fraction, required this.trailing});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
                child: Text(label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: g.body)),
            Text(trailing, style: g.caption),
          ]),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction.clamp(0.0, 1.0),
              minHeight: 6,
              color: Gs.accent,
              backgroundColor: g.sunken,
            ),
          ),
        ],
      ),
    );
  }
}
