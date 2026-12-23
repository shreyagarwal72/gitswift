import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// View and update GitHub Actions workflow permissions for a repository.
class WorkflowPermissionsScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;

  const WorkflowPermissionsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
  });

  @override
  State<WorkflowPermissionsScreen> createState() =>
      _WorkflowPermissionsScreenState();
}

class _WorkflowPermissionsScreenState extends State<WorkflowPermissionsScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _error;
  bool _readWrite = false;
  bool _canApprovePrs = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data =
          await widget.github.getWorkflowPermissions(widget.owner, widget.repo);
      if (!mounted) return;
      setState(() {
        _readWrite = data['default_workflow_permissions'] == 'write';
        _canApprovePrs = data['can_approve_pull_request_reviews'] == true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.github.updateWorkflowPermissions(
        widget.owner,
        widget.repo,
        defaultWorkflowPermissions: _readWrite ? 'write' : 'read',
        canApprovePullRequestReviews: _canApprovePrs,
      );
      if (!mounted) return;
      showGsToast(context, 'Workflow permissions updated');
    } catch (e) {
      if (mounted) showGsToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'Workflow Permissions',
      body: _loading
          ? const Center(child: Text('Loading...'))
          : _error != null
              ? ListView(
                  padding: const EdgeInsets.all(Gs.l),
                  children: [
                    GsCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_error!, style: g.body),
                          const SizedBox(height: Gs.m),
                          GsButton('Retry', onTap: _load),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.all(Gs.l),
                  children: [
                    GsCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${widget.owner}/${widget.repo}',
                              style: g.caption),
                          const SizedBox(height: Gs.m),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Read and write permissions for GITHUB_TOKEN',
                                  style: g.body,
                                ),
                              ),
                              GsToggle(
                                value: _readWrite,
                                onChanged: (v) =>
                                    setState(() => _readWrite = v),
                              ),
                            ],
                          ),
                          const SizedBox(height: Gs.m),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Allow GitHub Actions to create and approve pull requests',
                                  style: g.body,
                                ),
                              ),
                              GsToggle(
                                value: _canApprovePrs,
                                onChanged: (v) =>
                                    setState(() => _canApprovePrs = v),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Gs.l),
                    GsButton(
                      _saving ? 'Saving...' : 'Save Permissions',
                      onTap: _saving ? () {} : _save,
                    ),
                  ],
                ),
    );
  }
}
