import 'package:flutter/material.dart';
import '../services/github_more.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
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
      prNumber: item['number'] as int,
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

  Future<bool> _swipe(Json item, DismissDirection direction) async {
    if (direction == DismissDirection.endToStart) {
      openLink(item['html_url'].toString());
      return false;
    }
    final yes = await gsConfirm(context, 'Approve #${item['number']}?',
        confirm: 'Approve');
    if (!yes || !mounted) return false;
    final ok = await runAction(context, () => _approve(widget.github, item),
        success: 'Approved');
    if (ok && mounted) _reload();
    return false;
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
                      Dismissible(
                        key: ValueKey(item['id']),
                        confirmDismiss: (d) => _swipe(item, d),
                        background: const _SwipeHint('Approve', true),
                        secondaryBackground: const _SwipeHint('Open', false),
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

class _SwipeHint extends StatelessWidget {
  final String text;
  final bool left;
  const _SwipeHint(this.text, this.left);

  @override
  Widget build(BuildContext context) => Container(
        color: Gs.accent,
        padding: const EdgeInsets.symmetric(horizontal: Gs.l),
        alignment: left ? Alignment.centerLeft : Alignment.centerRight,
        child: Text(text, style: const TextStyle(color: Colors.white)),
      );
}

/// Open Dependabot pull requests across my repositories, merged in batches.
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
            .mergePullRequest(parts[0], parts[1], item['number'] as int);
        done++;
      } catch (_) {
        failed++;
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showGsToast(context, 'Merged $done, failed $failed', error: failed > 0);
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
                    CheckboxListTile(
                      activeColor: Gs.accent,
                      value: _picked.containsKey(item['id']),
                      title: Text(item['title'].toString()),
                      subtitle:
                          Text('${repoOfItem(item)} #${item['number']}'),
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _picked[item['id'] as int] = item;
                        } else {
                          _picked.remove(item['id']);
                        }
                      }),
                    ),
                ]),
              ]);
            },
          ),
        ),
      );
}
