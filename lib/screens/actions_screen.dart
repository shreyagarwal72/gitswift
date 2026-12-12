import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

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
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.github.getWorkflowRuns(widget.owner, widget.repo);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.all(Gs.l),
            children: const [
              GsSkeleton(height: 72),
              SizedBox(height: 10),
              GsSkeleton(height: 72),
              SizedBox(height: 10),
              GsSkeleton(height: 72),
            ],
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(Gs.l),
            child: GsState(
            friendlyError(snapshot.error),
            onRetry: () => setState(() {
              _future =
                  widget.github.getWorkflowRuns(widget.owner, widget.repo);
            }),
          ));
        }
        final runs = snapshot.data ?? [];
        if (runs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(Gs.l),
            child: GsState('No workflow runs found'),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(Gs.l),
          itemCount: runs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final run = runs[index];
            final conclusion = (run['conclusion'] ?? run['status'] ?? '').toString();
            final isSuccess = conclusion == 'success';
            final isFailure = conclusion == 'failure';
            final color = isSuccess
                ? const Color(0xFF22C55E)
                : isFailure
                    ? Gs.danger
                    : Gs.accent;

            final g = Gs.of(context);
            return GsCard(
              child: Row(
                children: [
                  Icon(
                    isSuccess
                        ? Icons.check_circle_rounded
                        : isFailure
                            ? Icons.cancel_rounded
                            : Icons.timelapse_rounded,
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
                  if (isFailure)
                    GsIconButton(
                      Icons.refresh_rounded,
                      label: 'Re-run',
                      color: Gs.accent,
                      onTap: () => runAction(
                        context,
                        () => widget.github.rerunWorkflow(
                          widget.owner,
                          widget.repo,
                          run['id'] as int,
                        ),
                        success: 'Re-run triggered',
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
