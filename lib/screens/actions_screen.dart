import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';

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
          return const Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          );
        }
        final runs = snapshot.data ?? [];
        if (runs.isEmpty) {
          return const Center(
            child: Text(
              'No workflow runs found',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: runs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final run = runs[index];
            final conclusion = (run['conclusion'] ?? run['status'] ?? '').toString();
            final isSuccess = conclusion == 'success';
            final isFailure = conclusion == 'failure';
            final color = isSuccess
                ? AppColors.mergedGreen
                : isFailure
                    ? Colors.redAccent
                    : AppColors.orange;

            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(18),
              ),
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
                        Text(
                          (run['name'] ?? 'Workflow').toString(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${run['head_branch'] ?? 'main'} • $conclusion',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isFailure)
                    IconButton(
                      tooltip: 'Re-run',
                      icon: const Icon(Icons.refresh_rounded,
                          color: AppColors.orange),
                      onPressed: () async {
                        await widget.github.rerunWorkflow(
                          widget.owner,
                          widget.repo,
                          run['id'] as int,
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Re-run triggered')),
                          );
                        }
                      },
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
