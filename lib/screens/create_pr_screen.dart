import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';

/// Wizard to create a new Pull Request from a head branch into a base branch.
class CreatePrScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final String defaultBranch;

  const CreatePrScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    this.defaultBranch = 'main',
  });

  @override
  State<CreatePrScreen> createState() => _CreatePrScreenState();
}

class _CreatePrScreenState extends State<CreatePrScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _base = TextEditingController();
  final _head = TextEditingController();
  bool _draft = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _base.text = widget.defaultBranch;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _base.dispose();
    _head.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    final base = _base.text.trim();
    final head = _head.text.trim();
    if (title.isEmpty || base.isEmpty || head.isEmpty) {
      showGsToast(context, 'Title, base, and head branches are required',
          error: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.github.createPullRequest(
        widget.owner,
        widget.repo,
        title: title,
        head: head,
        base: base,
        body: _body.text.trim(),
        draft: _draft,
      );
      if (!mounted) return;
      showGsToast(context, 'Pull request created');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showGsToast(context, 'Failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'New Pull Request',
      body: ListView(
        padding: const EdgeInsets.all(Gs.l),
        children: [
          GsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${widget.owner}/${widget.repo}', style: g.caption),
                const SizedBox(height: Gs.m),
                GsField(controller: _base, hint: 'Base branch (e.g. main)'),
                const SizedBox(height: Gs.s),
                GsField(controller: _head, hint: 'Head branch (e.g. feature/x)'),
                const SizedBox(height: Gs.m),
                GsField(controller: _title, hint: 'Pull request title'),
                const SizedBox(height: Gs.s),
                GsField(
                  controller: _body,
                  hint: 'Description (Markdown supported)',
                  maxLines: 6,
                ),
                const SizedBox(height: Gs.m),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Create as draft', style: g.body),
                    GsSwitch(
                      value: _draft,
                      onChanged: (v) => setState(() => _draft = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Gs.l),
          GsButton(
            _submitting ? 'Creating...' : 'Create Pull Request',
            onTap: _submitting ? () {} : _submit,
          ),
        ],
      ),
    );
  }
}
