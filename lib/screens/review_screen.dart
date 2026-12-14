import '../services/device_prefs.dart';
import '../ui/merge_celebration.dart';
import 'package:flutter/widgets.dart';
import '../ui/motion.dart';
import '../services/github_more.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// "owner/repo" of a search result.
String repoOfItem(Map<String, dynamic> item) {
  final segs = Uri.parse(item['repository_url'].toString()).pathSegments;
  return segs.sublist(segs.length - 2).join('/');
}

Map<String, List<Json>> groupByRepo(List<Json> items) {
  final groups = <String, List<Json>>{};
  for (final item in items) {
    groups.putIfAbsent(repoOfItem(item), () => []).add(item);
  }
  return groups;
}

Future<void> _approve(GitHubService github, Json item) {
  final parts = repoOfItem(item).split('/');
  return github.submitPrReview(
      owner: parts[0],
      repo: parts[1],
      prNumber: (item['number'] as num).toInt(),
      event: 'APPROVE');
}

Widget _loading() => ListView(padding: const EdgeInsets.all(Gs.l), children: [
      for (var i = 0; i < 4; i++) ...const [
        GsSkeleton(height: 60),
        SizedBox(height: Gs.s),
      ],
    ]);

/// Pull requests waiting for my review. Swipe right approves, left opens.
class ReviewInboxScreen extends StatefulWidget {
  final GitHubService github;
  const ReviewInboxScreen({super.key, required this.github});

  @override
  State<ReviewInboxScreen> createState() => _ReviewInboxScreenState();
}

class _ReviewInboxScreenState extends State<ReviewInboxScreen> {
  late Future<List<Json>> _future = widget.github.getReviewRequests();

  void _reload() =>
      setState(() => _future = widget.github.getReviewRequests());

  Future<void> _swipeApprove(Json item) async {
    final yes = await gsConfirm(context, 'Approve #${item['number']}?',
        confirm: 'Approve');
    if (!yes || !mounted) return;
    final ok = await runAction(context, () => _approve(widget.github, item),
        success: 'Approved');
    if (ok && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'Needs my review',
        body: GsRefresh(
          onRefresh: () async => _reload(),
          child: FutureBuilder<List<Json>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return _loading();
              }
              if (snap.hasError) {
                return ListView(padding: const EdgeInsets.all(Gs.l), children: [
                  GsState(friendlyError(snap.error), onRetry: _reload),
                ]);
              }
              final groups = groupByRepo(snap.data ?? []);
              if (groups.isEmpty) {
                return ListView(
                    padding: const EdgeInsets.all(Gs.l),
                    children: const [GsState('Nothing to review')]);
              }
              return ListView(padding: const EdgeInsets.all(Gs.l), children: [
                for (final entry in groups.entries) ...[
                  GsGroup(label: entry.key, children: [
                    for (final item in entry.value)
                      GsSwipeRow(
                        key: ValueKey(item['id']),
                        rightLabel: 'Approve',
                        onSwipeRight: () => _swipeApprove(item),
                        leftLabel: 'Open',
                        onSwipeLeft: () => openLink(item['html_url'].toString()),
                        child: GsRow(
                          glyph: GsGlyph.pr,
                          title: item['title'].toString(),
                          subtitle:
                              '#${item['number']} · ${item['user']?['login']}',
                          onTap: () => openLink(item['html_url'].toString()),
                        ),
                      ),
                  ]),
                  const SizedBox(height: Gs.l),
                ],
              ]);
            },
          ),
        ),
      );
}

class DependabotScreen extends StatefulWidget {
  final GitHubService github;
  const DependabotScreen({super.key, required this.github});

  @override
  State<DependabotScreen> createState() => _DependabotScreenState();
}

class _DependabotScreenState extends State<DependabotScreen> {
  late Future<List<Json>> _future = widget.github.getDependabotPrs();
  final Map<int, Json> _picked = {};
  bool _busy = false;

  void _reload() => setState(() {
        _picked.clear();
        _future = widget.github.getDependabotPrs();
      });

  Future<void> _mergePicked() async {
    final yes = await gsConfirm(
        context, 'Approve and merge ${_picked.length} pull requests?',
        confirm: 'Merge');
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    var done = 0;
    var failed = 0;
    for (final item in _picked.values.toList()) {
      final parts = repoOfItem(item).split('/');
      try {
        await _approve(widget.github, item);
        await widget.github
            .mergePullRequest(parts[0], parts[1], (item['number'] as num).toInt());
        done++;
      } catch (_) {
        failed++;
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showGsToast(context, 'Merged $done, failed $failed', error: failed > 0);
    if (done > 0 && failed > 0) successBuzz();
    if (done > 0 && failed == 0) {
      showMergeCelebration(context, title: 'Merged $done!');
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'Dependabot',
        bottom: _picked.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.all(Gs.l),
                child: GsButton('Approve and merge (${_picked.length})',
                    loading: _busy, onTap: _busy ? null : _mergePicked),
              ),
        body: GsRefresh(
          onRefresh: () async => _reload(),
          child: FutureBuilder<List<Json>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return _loading();
              }
              if (snap.hasError) {
                return ListView(padding: const EdgeInsets.all(Gs.l), children: [
                  GsState(friendlyError(snap.error), onRetry: _reload),
                ]);
              }
              final items = snap.data ?? [];
              if (items.isEmpty) {
                return ListView(
                    padding: const EdgeInsets.all(Gs.l),
                    children: const [
                      GsState('No open Dependabot pull requests')
                    ]);
              }
              return ListView(padding: const EdgeInsets.all(Gs.l), children: [
                GsGroup(children: [
                  for (final item in items)
                    Pressable(
                      onTap: () => setState(() {
                        final id = (item['id'] as num).toInt();
                        if (_picked.remove(id) == null) _picked[id] = item;
                      }),
                      child: Padding(
                        padding: const EdgeInsets.all(Gs.m),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item['title'].toString(),
                                    style: Gs.of(context).body),
                                Text(
                                    '${repoOfItem(item)} #${item['number']}',
                                    style: Gs.of(context).caption),
                              ],
                            ),
                          ),
                          IgnorePointer(
                            child: GsToggle(
                              value: _picked.containsKey(item['id']),
                              onChanged: (_) {},
                            ),
                          ),
                        ]),
                      ),
                    ),
                ]),
              ]);
            },
          ),
        ),
      );
}
