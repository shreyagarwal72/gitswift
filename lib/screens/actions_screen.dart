import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../services/live_updates_service.dart';
import '../ui/components.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import 'run_logs_screen.dart';
import '../widgets/paged_list.dart';

class ActionsScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;

  const ActionsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
  });

  @override
  State<ActionsScreen> createState() => _ActionsScreenState();
}

class _ActionsScreenState extends State<ActionsScreen> {
  @override
  void dispose() {
    // The ongoing CI notification belongs to this screen only.
    LiveUpdatesService.instance.cancelLiveAction(9002);
    super.dispose();
  }

  Future<void> _runWorkflow() async {
    var workflows = <Map<String, dynamic>>[];
    final ok = await runAction(context, () async {
      workflows = await widget.github.getWorkflows(widget.owner, widget.repo);
    });
    if (!ok || !mounted) return;
    final active =
        workflows.where((w) => w['state'] == 'active').toList();
    if (active.isEmpty) {
      showGsToast(context, 'No active workflows found.');
      return;
    }
    final picked = await showGsSheet<Map<String, dynamic>>(
      context,
      ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
        child: SingleChildScrollView(
          child: GsGroup(
            children: [
              for (final w in active)
                GsRow(
                  glyph: GsGlyph.check,
                  title: (w['name'] ?? 'Workflow').toString(),
                  subtitle: (w['path'] ?? '').toString(),
                  onTap: () => Navigator.pop(context, w),
                ),
            ],
          ),
        ),
      ),
      title: 'Run workflow',
    );
    if (picked == null || !mounted) return;
    await runAction(
      context,
      () => widget.github.dispatchWorkflow(
        widget.owner,
        widget.repo,
        picked['id'],
        'main',
      ),
      success: 'Workflow dispatched',
    );
  }

  @override
  Widget build(BuildContext context) {
    return PagedList<Map<String, dynamic>>(
      header: [
        Padding(
          padding: const EdgeInsets.only(bottom: Gs.m),
          child: GsButton('Run workflow', onTap: _runWorkflow),
        ),
      ],
      pageSize: 30,
      fetch: (page, _) async {
        final runs = await widget.github
            .getWorkflowRuns(widget.owner, widget.repo, page: page);
        if (page == 1) {
          final active = runs.where((r) {
            final st = (r['status'] ?? '').toString();
            return st == 'in_progress' || st == 'queued';
          }).toList();
          if (active.isNotEmpty) {
            final r = active.first;
            LiveUpdatesService.instance.showLiveAction(
              id: 9002,
              title: '${widget.owner}/${widget.repo} CI',
              body: (r['name'] ?? 'Workflow running').toString(),
              shortCriticalText: 'CI Running',
              ongoing: true,
            );
          } else {
            LiveUpdatesService.instance.cancelLiveAction(9002);
          }
        }
        return runs;
      },
      empty: 'No workflow runs found',
      itemBuilder: (context, run) {
            final status = (run['status'] ?? '').toString();
            final isActive = status == 'in_progress' || status == 'queued';
            final conclusion =
                (run['conclusion'] ?? run['status'] ?? 'unknown').toString();
            final isSuccess = conclusion == 'success';
            final isFailure = conclusion == 'failure';
            final color = isSuccess
                ? Gs.success
                : isFailure
                    ? Gs.danger
                    : Gs.accent;

            final g = Gs.of(context);
            return GsCard(
              child: Pressable(
                label: 'Open logs for ${run['name'] ?? 'workflow run'}',
                onTap: () => Navigator.push(
                  context,
                  gsRoute(RunLogsScreen(
                    github: widget.github,
                    owner: widget.owner,
                    repo: widget.repo,
                    run: run,
                  )),
                ),
                child: Row(
                children: [
                  GsIcon(isSuccess
                        ? GsGlyph.checkCircle
                        : isFailure
                            ? GsGlyph.cancel
                            : GsGlyph.timer,
                    color: color,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text((run['name'] ?? 'Workflow').toString(),
                            style: g.body.copyWith(fontWeight: FontWeight.w700)),
                        Text('${run['head_branch'] ?? 'main'} • $conclusion',
                            style: g.caption),
                      ],
                    ),
                  ),
                  if (isActive)
                    GsIconButton(
                      GsGlyph.cancel,
                      label: 'Cancel run',
                      color: Gs.danger,
                      onTap: () => runAction(
                        context,
                        () => widget.github.cancelWorkflowRun(
                          widget.owner,
                          widget.repo,
                          (run['id'] as num).toInt(),
                        ),
                        success: 'Cancel requested',
                      ),
                    ),
                  if (isFailure)
                    GsIconButton(
                      GsGlyph.refresh,
                      label: 'Re-run',
                      color: Gs.accent,
                      onTap: () => runAction(
                        context,
                        () => widget.github.rerunWorkflow(
                          widget.owner,
                          widget.repo,
                          (run['id'] as num).toInt(),
                        ),
                        success: 'Re-run triggered',
                      ),
                    ),
                ],
              ),
              ),
            );
      },
    );
  }
}
