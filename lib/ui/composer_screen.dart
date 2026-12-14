import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import 'components.dart';
import 'gs_markdown_editor.dart';
import 'shell.dart';
import 'tokens.dart';

/// Autocomplete candidates for the repository named by [repo] ("owner/name").
/// A callback, because some forms let the person type the repository.
class ComposerSources {
  final GitHubService github;
  final String Function() repo;
  final Set<String> participants;
  ComposerSources(this.github, this.repo, {this.participants = const {}});

  (String, String)? get _parts {
    final p = repo().trim().split('/');
    return p.length == 2 && p.every((s) => s.isNotEmpty) ? (p[0], p[1]) : null;
  }

  Future<List<String>> mentions() async {
    final out = {...participants};
    final p = _parts;
    if (p != null) {
      // Collaborators need push access, so each list may fail on its own.
      for (final load in [
        () => github.getCollaborators(p.$1, p.$2),
        () => github.getRepoContributors(p.$1, p.$2),
      ]) {
        try {
          out.addAll([for (final u in await load()) '${u['login']}']);
        } catch (_) {}
      }
    }
    return out.toList();
  }

  Future<List<IssueSuggestion>> issues(String query) async {
    final p = _parts;
    if (p == null) return const [];
    List<Map<String, dynamic>> found;
    final number = int.tryParse(query);
    if (query.isEmpty) {
      found = await github.getIssues(p.$1, p.$2, state: 'all');
    } else if (number != null) {
      found = [await github.getIssue(p.$1, p.$2, number)];
    } else {
      final base = 'repo:${p.$1}/${p.$2} $query';
      try {
        found = await github.searchIssues(base);
      } catch (_) {
        // Some token types require the search to name a type.
        found = [
          ...await github.searchIssues('$base is:issue'),
          ...await github.searchIssues('$base is:pr'),
        ];
      }
    }
    return [
      for (final i in found)
        (number: (i['number'] as num).toInt(), title: '${i['title']}')
    ];
  }
}

typedef ComposerAction = ({String label, String value, bool needsBody});

typedef ComposerResult = ({
  String action,
  String repo,
  String title,
  String body
});

/// Opens a full screen composer. [onSubmit] returns true once the text was
/// sent or queued; only then is the draft removed and the screen closed.
Future<bool> openComposer(
  BuildContext context, {
  required String heading,
  required GitHubService github,
  required Future<bool> Function(BuildContext context, ComposerResult result)
      onSubmit,
  String? repo,
  String? draftKey,
  bool withTitle = false,
  String initialBody = '',
  String hint = 'Write a comment',
  Set<String> participants = const {},
  List<ComposerAction> actions = const [
    (label: 'Comment', value: 'comment', needsBody: true)
  ],
}) async =>
    await Navigator.of(context).push<bool>(gsRoute(ComposerScreen(
      heading: heading,
      github: github,
      onSubmit: onSubmit,
      repo: repo,
      draftKey: draftKey,
      withTitle: withTitle,
      initialBody: initialBody,
      hint: hint,
      participants: participants,
      actions: actions,
    ))) ??
    false;

class ComposerScreen extends StatefulWidget {
  final String heading;
  final GitHubService github;
  final Future<bool> Function(BuildContext, ComposerResult) onSubmit;

  /// Null shows a field for "owner/repository".
  final String? repo;
  final String? draftKey;
  final bool withTitle;
  final String initialBody;
  final String hint;
  final Set<String> participants;
  final List<ComposerAction> actions;
  final DraftStore drafts;

  const ComposerScreen({
    super.key,
    required this.heading,
    required this.github,
    required this.onSubmit,
    required this.actions,
    this.repo,
    this.draftKey,
    this.withTitle = false,
    this.initialBody = '',
    this.hint = 'Write a comment',
    this.participants = const {},
    this.drafts = const QueueDraftStore(),
  });

  @override
  State<ComposerScreen> createState() => _ComposerScreenState();
}

class _ComposerScreenState extends State<ComposerScreen> {
  late final _body = TextEditingController(text: widget.initialBody);
  final _title = TextEditingController();
  late final _repo = TextEditingController(text: widget.repo ?? '');
  late final _sources = ComposerSources(widget.github, () => _repo.text,
      participants: widget.participants);
  bool _busy = false;
  bool _sent = false;

  String? get _titleKey =>
      widget.draftKey == null ? null : '${widget.draftKey}:title';

  @override
  void initState() {
    super.initState();
    _restoreTitle();
  }

  Future<void> _restoreTitle() async {
    if (!widget.withTitle || _titleKey == null) return;
    final saved = await widget.drafts.read(_titleKey!);
    if (mounted && saved != null && _title.text.isEmpty) _title.text = saved;
  }

  void _saveTitle() {
    if (widget.withTitle && _titleKey != null) {
      widget.drafts.write(_titleKey!, _sent ? '' : _title.text);
    }
  }

  Future<void> _submit(ComposerAction action) async {
    final body = _body.text.trim();
    final repo = _repo.text.trim();
    final title = _title.text.trim();
    final problem = widget.repo == null && repo.split('/').length != 2
        ? 'Enter owner/repository.'
        : widget.withTitle && title.isEmpty
            ? 'Enter a title.'
            : action.needsBody && body.isEmpty
                ? 'Write something first.'
                : null;
    if (problem != null) {
      showGsToast(context, problem, error: true);
      return;
    }
    setState(() => _busy = true);
    final ok = await widget.onSubmit(context,
        (action: action.value, repo: repo, title: title, body: body));
    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      return;
    }
    _sent = true;
    _body.clear(); // The editor saves this, which drops the draft.
    _saveTitle();
    Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _saveTitle();
    _body.dispose();
    _title.dispose();
    _repo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: widget.heading,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, Gs.l),
          children: [
            if (widget.repo == null) ...[
              GsInput(controller: _repo, hint: 'owner/repository'),
              const SizedBox(height: Gs.s),
            ],
            if (widget.withTitle) ...[
              GsInput(controller: _title, hint: 'Title'),
              const SizedBox(height: Gs.s),
            ],
            GsMarkdownEditor(
              controller: _body,
              hint: widget.hint,
              draftKey: widget.draftKey,
              drafts: widget.drafts,
              mentions: _sources.mentions,
              searchIssues: _sources.issues,
            ),
            const SizedBox(height: Gs.m),
            for (var i = 0; i < widget.actions.length; i++) ...[
              GsButton(
                widget.actions[i].label,
                primary: i == 0,
                loading: _busy && i == 0,
                onTap: _busy ? null : () => _submit(widget.actions[i]),
              ),
              const SizedBox(height: Gs.s),
            ],
          ],
        ),
      );
}
