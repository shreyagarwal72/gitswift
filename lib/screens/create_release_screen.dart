import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Create or edit a GitHub Release with tag, title, notes, auto-generated
/// release notes, draft and pre-release toggles.
class CreateReleaseScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final Map<String, dynamic>? existingRelease;

  const CreateReleaseScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    this.existingRelease,
  });

  @override
  State<CreateReleaseScreen> createState() => _CreateReleaseScreenState();
}

class _CreateReleaseScreenState extends State<CreateReleaseScreen> {
  final _tag = TextEditingController();
  final _name = TextEditingController();
  final _notes = TextEditingController();
  bool _prerelease = false;
  bool _draft = false;
  bool _submitting = false;
  bool _generating = false;

  bool get _isEdit => widget.existingRelease != null;

  @override
  void initState() {
    super.initState();
    final rel = widget.existingRelease;
    if (rel != null) {
      _tag.text = (rel['tag_name'] ?? '').toString();
      _name.text = (rel['name'] ?? '').toString();
      _notes.text = (rel['body'] ?? '').toString();
      _prerelease = rel['prerelease'] == true;
      _draft = rel['draft'] == true;
    }
  }

  @override
  void dispose() {
    _tag.dispose();
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _generateNotes() async {
    final tag = _tag.text.trim();
    if (tag.isEmpty) {
      showGsToast(context, 'Enter a tag name first', error: true);
      return;
    }
    setState(() => _generating = true);
    try {
      final res = await widget.github.generateReleaseNotes(
        widget.owner,
        widget.repo,
        tagName: tag,
      );
      if (!mounted) return;
      final generatedName = (res['name'] ?? '').toString();
      final generatedBody = (res['body'] ?? '').toString();
      if (_name.text.trim().isEmpty && generatedName.isNotEmpty) {
        _name.text = generatedName;
      }
      _notes.text = generatedBody;
      showGsToast(context, 'Release notes generated');
    } catch (e) {
      if (mounted) showGsToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _submit() async {
    final tag = _tag.text.trim();
    if (tag.isEmpty) {
      showGsToast(context, 'Tag name is required', error: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      final releaseName = _name.text.trim().isEmpty ? tag : _name.text.trim();
      final notes = _notes.text.trim();
      if (_isEdit) {
        await widget.github.updateRelease(
          widget.owner,
          widget.repo,
          widget.existingRelease!['id'] as int,
          tagName: tag,
          name: releaseName,
          body: notes,
          prerelease: _prerelease,
          draft: _draft,
        );
      } else {
        await widget.github.createRelease(
          widget.owner,
          widget.repo,
          tagName: tag,
          name: releaseName,
          body: notes,
          prerelease: _prerelease,
          draft: _draft,
        );
      }
      if (!mounted) return;
      showGsToast(context, _isEdit ? 'Release $tag updated' : 'Release $tag published');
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
      title: _isEdit ? 'Edit Release' : 'New Release',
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
                const SizedBox(height: Gs.s),
                GsButton(
                  _generating ? 'Generating notes...' : 'Generate release notes',
                  onTap: _generating ? () {} : _generateNotes,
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
                const SizedBox(height: Gs.s),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Save as draft', style: g.body),
                    GsToggle(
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
            _submitting
                ? (_isEdit ? 'Saving...' : 'Publishing...')
                : (_isEdit ? 'Save Release' : 'Publish Release'),
            onTap: _submitting ? () {} : _submit,
          ),
        ],
      ),
    );
  }
}
