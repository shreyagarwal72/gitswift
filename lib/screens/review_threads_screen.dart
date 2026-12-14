import 'package:flutter/widgets.dart';
import '../services/github_pr.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart' show Json;
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Line conversations of a pull request, open ones first.
class ReviewThreadsScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final int number;

  const ReviewThreadsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.number,
  });

  @override
  State<ReviewThreadsScreen> createState() => _ReviewThreadsScreenState();
}

class _ReviewThreadsScreenState extends State<ReviewThreadsScreen> {
  List<Json>? _threads;
  Object? _error;
  final _busy = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final all = await widget.github
          .getReviewThreads(widget.owner, widget.repo, widget.number);
      if (!mounted) return;
      setState(() => _threads = [
            ...all.where((t) => t['isResolved'] != true),
            ...all.where((t) => t['isResolved'] == true),
          ]);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _toggle(Json thread) async {
    final id = thread['id'] as String;
    final resolve = thread['isResolved'] != true;
    setState(() => _busy.add(id));
    final ok = await runAction(
        context,
        () => widget.github.setThreadResolved(id, resolved: resolve),
        success: resolve ? 'Conversation resolved' : 'Conversation reopened');
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (ok) await _load();
  }

  Widget _thread(Gs g, Json t) {
    final resolved = t['isResolved'] == true;
    final allowed =
        t[resolved ? 'viewerCanUnresolve' : 'viewerCanResolve'] == true;
    final line = t['line'] == null ? '' : ':${t['line']}';
    return GsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${t['path']}$line',
              style: g.code.copyWith(fontWeight: FontWeight.w600)),
          if (resolved || t['isOutdated'] == true)
            Text(resolved ? 'Resolved' : 'Outdated', style: g.caption),
          for (final c in (t['comments']?['nodes'] as List? ?? const [])) ...[
            const SizedBox(height: Gs.s),
            Text((c['author']?['login'] ?? 'ghost').toString(),
                style: g.caption.copyWith(fontWeight: FontWeight.w700)),
            Text((c['body'] ?? '').toString(), style: g.body),
          ],
          if (allowed) ...[
            const SizedBox(height: Gs.m),
            GsButton(resolved ? 'Reopen' : 'Resolve',
                primary: !resolved,
                loading: _busy.contains(t['id']),
                onTap: _busy.contains(t['id']) ? null : () => _toggle(t)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final threads = _threads;
    return GsScaffold(
      title: 'Conversations',
      body: _error != null
          ? Padding(
              padding: const EdgeInsets.all(Gs.l),
              child: GsState(friendlyError(_error), onRetry: _load),
            )
          : threads == null
              ? const Center(child: GsSpinner(size: 32))
              : threads.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(Gs.l),
                      child: GsState('No line conversations'),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(Gs.l),
                      itemCount: threads.length,
                      separatorBuilder: (_, __) => const SizedBox(height: Gs.m),
                      itemBuilder: (_, i) => _thread(g, threads[i]),
                    ),
    );
  }
}
