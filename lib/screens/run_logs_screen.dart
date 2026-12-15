import 'dart:async';
import 'package:flutter/widgets.dart';
import '../services/downloads.dart';
import '../widgets/download_sheet.dart';
import '../ui/text_input.dart';
import '../ui/motion.dart';
import 'package:flutter/services.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

const _green = Gs.success;

Color _colorFor(String? conclusion, String? status) {
  switch (conclusion ?? status) {
    case 'success':
      return _green;
    case 'failure':
    case 'timed_out':
    case 'cancelled':
      return Gs.danger;
    default:
      return Gs.accent;
  }
}

/// Jobs and steps of one workflow run. A failed step is marked, and each
/// job opens its full build log.
class RunLogsScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final Map<String, dynamic> run;

  const RunLogsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.run,
  });

  @override
  State<RunLogsScreen> createState() => _RunLogsScreenState();
}

class _RunLogsScreenState extends State<RunLogsScreen> {
  late Future<List<Map<String, dynamic>>> _future;
  Timer? _poll;

  int get _runId => (widget.run['id'] as num).toInt();

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.run['status'] != 'completed') {
      _poll = Timer.periodic(const Duration(seconds: 6), (_) {
        if (mounted) setState(_load);
      });
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _load() => _future =
      widget.github.getRunJobs(widget.owner, widget.repo, _runId);

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final title = (widget.run['name'] ?? 'Run').toString();
    final failed = widget.run['conclusion'] == 'failure';
    return GsScaffold(
      title: title,
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: const [GsSkeleton(height: 96), SizedBox(height: 10), GsSkeleton(height: 96)],
            );
          }
          if (snap.hasError) {
            return ErrorView(
                error: snap.error, onRetry: () => setState(_load));
          }
          final jobs = snap.data ?? [];
          return GsRefresh(
            onRefresh: () async {
              setState(_load);
              await _future;
            },
            child: ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: [
                if (failed || widget.run['status'] == 'completed')
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gs.m),
                    child: Wrap(
                      spacing: Gs.s,
                      runSpacing: Gs.s,
                      children: [
                        if (failed)
                          GsButton('Re-run failed jobs',
                              onTap: () => runAction(
                                    context,
                                    () => widget.github.rerunFailedJobs(
                                        widget.owner, widget.repo, _runId),
                                    success: 'Re-run triggered',
                                  )),
                        if (widget.run['status'] == 'completed')
                          GsButton('Delete run',
                              primary: false,
                              onTap: () async {
                                final ok = await runAction(
                                  context,
                                  () => widget.github.deleteWorkflowRun(
                                      widget.owner, widget.repo, _runId),
                                  success: 'Run deleted',
                                );
                                if (ok && context.mounted) {
                                  Navigator.pop(context, true);
                                }
                              }),
                      ],
                    ),
                  ),
                if (jobs.isEmpty) const GsState('No jobs yet'),
                for (final job in jobs) ...[
                  _JobCard(
                    job: job,
                    onOpen: () => Navigator.push(
                      context,
                      gsRoute(JobLogScreen(
                        github: widget.github,
                        owner: widget.owner,
                        repo: widget.repo,
                        job: job,
                      )),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (jobs.isNotEmpty)
                  Text('Tap a job to read its log.', style: g.caption),
                if (widget.run['id'] is int)
                  _ArtifactsSection(
                    github: widget.github,
                    owner: widget.owner,
                    repo: widget.repo,
                    runId: widget.run['id'] as int,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

GsStepState _stepState(Map<String, dynamic> step) {
  if (step['status'] == 'in_progress') return GsStepState.running;
  return switch (step['conclusion']) {
    'success' => GsStepState.done,
    'failure' => GsStepState.failed,
    _ => GsStepState.queued,
  };
}

class _JobCard extends StatelessWidget {
  final Map<String, dynamic> job;
  final VoidCallback onOpen;
  const _JobCard({required this.job, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final color = _colorFor(job['conclusion']?.toString(), job['status']?.toString());
    final steps = List<Map<String, dynamic>>.from(job['steps'] ?? []);
    final failedSteps =
        steps.where((s) => s['conclusion'] == 'failure').toList();
    return GsCard(
      child: Pressable(
        label: 'Open log for ${job['name']}',
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GsIcon(
                    job['conclusion'] == 'success'
                        ? GsGlyph.checkCircle
                        : job['conclusion'] == 'failure'
                            ? GsGlyph.cancel
                            : GsGlyph.timer,
                    color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text((job['name'] ?? 'Job').toString(),
                      style: g.body.copyWith(fontWeight: FontWeight.w700)),
                ),
                Text((job['conclusion'] ?? job['status'] ?? '').toString(),
                    style: g.caption),
              ],
            ),
            if (steps.isNotEmpty) ...[
              const SizedBox(height: 8),
              GsBranchProgress(steps: [
                for (final s in steps)
                  ((s['name'] ?? 'Step').toString(), _stepState(s)),
              ]),
            ],
            for (final s in failedSteps) ...[
              const SizedBox(height: 8),
              Text('Failed: ${s['name']}',
                  style: g.body.copyWith(color: Gs.danger)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Full log of one job. Errors are collected at the top.
class JobLogScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final Map<String, dynamic> job;

  const JobLogScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.job,
  });

  @override
  State<JobLogScreen> createState() => _JobLogScreenState();
}

class _JobLogScreenState extends State<JobLogScreen> {
  static const _tail = 1200;
  late Future<List<String>> _future;
  bool _showAll = false;

  static final _stamp = RegExp(r'^\d{4}-\d\d-\d\dT[\d:.]+Z ?');
  static final _ansi = RegExp(r'\x1B\[[0-9;]*[A-Za-z]');

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = widget.github
        .getJobLogs(widget.owner, widget.repo, (widget.job['id'] as num).toInt())
        .catchError((_) {
          final steps = (widget.job['steps'] as List? ?? const []);
          if (steps.isEmpty) {
            return 'Logs are not available yet (job may still be queued/running or logs expired).';
          }
          final buf = StringBuffer('Raw logs unavailable — showing job steps:\n\n');
          for (final s in steps) {
            if (s is! Map) continue;
            final num = s['number'] ?? '';
            final name = (s['name'] ?? '').toString();
            final status = (s['conclusion'] ?? s['status'] ?? '').toString();
            buf.writeln('$num. [$status] $name');
          }
          return buf.toString();
        })
        .then((raw) => raw
            .split('\n')
            .map((l) => l.replaceFirst(_stamp, '').replaceAll(_ansi, ''))
            .toList());
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: (widget.job['name'] ?? 'Log').toString(),
      body: FutureBuilder<List<String>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return Center(child: const GsSpinner(size: 36));
          }
          if (snap.hasError) {
            return ErrorView(
                error: snap.error is FormatException
                    ? (snap.error as FormatException).message
                    : snap.error,
                onRetry: () => setState(_load));
          }
          final lines = snap.data ?? [];
          final errors = lines.where((l) => l.contains('##[error]')).toList();
          final cut = !_showAll && lines.length > _tail;
          final shown = cut ? lines.sublist(lines.length - _tail) : lines;
          return ListView(
            padding: const EdgeInsets.all(Gs.l),
            children: [
              Row(
                children: [
                  GsButton('Copy log',
                      primary: false,
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: lines.join('\n')));
                        showGsToast(context, 'Log copied');
                      }),
                  if (errors.isNotEmpty) ...[
                    const SizedBox(width: Gs.s),
                    GsButton('Copy errors',
                        primary: false,
                        onTap: () {
                          Clipboard.setData(ClipboardData(
                              text: errors
                                  .map((e) => e.replaceAll('##[error]', ''))
                                  .join('\n')));
                          showGsToast(context, 'Errors copied');
                        }),
                  ],
                ],
              ),
              if (errors.isNotEmpty) ...[
                const SizedBox(height: Gs.m),
                GsCard(
                  child: GsSelectable(
                    child: Text(
                      errors.map((e) => e.replaceAll('##[error]', '')).join('\n'),
                      style: g.code.copyWith(color: Gs.danger),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: Gs.m),
              if (cut)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gs.s),
                  child: Pressable(
                    label: 'Show full log',
                    onTap: () => setState(() => _showAll = true),
                    child: Text(
                        'Showing the last $_tail of ${lines.length} lines. Tap to show all.',
                        style: g.caption.copyWith(color: Gs.of(context).accentText)),
                  ),
                ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: GsSelectable(child: Text.rich(
                  TextSpan(children: [
                    for (final l in shown)
                      TextSpan(
                        text: '$l\n',
                        style: g.code.copyWith(
                          color: l.contains('##[error]')
                              ? Gs.danger
                              : l.contains('##[warning]')
                                  ? Gs.accent
                                  : g.text,
                        ),
                      ),
                  ]),
                )),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ArtifactsSection extends StatelessWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final int runId;
  const _ArtifactsSection({
    required this.github,
    required this.owner,
    required this.repo,
    required this.runId,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: github.getRunArtifacts(owner, repo, runId),
      builder: (_, snap) {
        final items = snap.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: Gs.l),
            Text('Artifacts', style: g.heading),
            const SizedBox(height: Gs.s),
            GsGroup(
              children: [
                for (final a in items)
                  GsRow(
                    glyph: GsGlyph.file,
                    title: (a['name'] ?? 'Artifact').toString(),
                    subtitle: _sizeLabel(a['size_in_bytes'] as int? ?? 0),
                    onTap: () {
                      final id = a['id'];
                      if (id == null) return;
                      final name = (a['name'] ?? 'artifact').toString();
                      startDownload(
                        context,
                        github,
                        DownloadRequest(
                          '${github.apiBase}/repos/$owner/$repo/actions/artifacts/$id/zip',
                          '$name.zip',
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  String _sizeLabel(int bytes) {
    if (bytes <= 0) return 'ZIP';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB · ZIP';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB · ZIP';
  }
}
