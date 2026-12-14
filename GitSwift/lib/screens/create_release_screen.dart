import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Create a new GitHub Release with tag, title, notes, and pre-release toggle.
class CreateReleaseScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;

  const CreateReleaseScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
  });

  @override
  State<CreateReleaseScreen> createState() => _CreateReleaseScreenState();
}

class _CreateReleaseScreenState extends State<CreateReleaseScreen> {
  final _tag = TextEditingController();
  final _name = TextEditingController();
  final _notes = TextEditingController();
  bool _prerelease = false;
  bool _submitting = false;

  @override
  void dispose() {
    _tag.dispose();
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final tag = _tag.text.trim();
    if (tag.isEmpty) {
      showGsToast(context, 'Tag name is required', error: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.github.createRelease(
        widget.owner,
        widget.repo,
        tagName: tag,
        name: _name.text.trim().isEmpty ? tag : _name.text.trim(),
        body: _notes.text.trim(),
        prerelease: _prerelease,
      );
      if (!mounted) return;
      showGsToast(context, 'Release $tag published');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showGsToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'New Release',
      body: ListView(
        padding: const EdgeInsets.all(Gs.l),
        children: [
          GsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${widget.owner}/${widget.repo}', style: g.caption),
                const SizedBox(height: Gs.m),
                GsInput(controller: _tag, hint: 'Tag (e.g. v1.0.0)'),
                const SizedBox(height: Gs.s),
                GsInput(controller: _name, hint: 'Release title'),
                const SizedBox(height: Gs.s),
                GsInput(
                  controller: _notes,
                  hint: 'Release notes (Markdown)',
                  maxLines: 6,
                ),
                const SizedBox(height: Gs.m),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Pre-release', style: g.body),
                    GsToggle(
                      value: _prerelease,
                      onChanged: (v) => setState(() => _prerelease = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Gs.l),
          GsButton(
            _submitting ? 'Publishing...' : 'Publish Release',
            onTap: _submitting ? () {} : _submit,
          ),
        ],
      ),
    );
  }
}
