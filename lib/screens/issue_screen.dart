import '../services/link_router.dart';
import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../services/thread_loader.dart';
import '../ui/composer_screen.dart';
import '../ui/timeline_view.dart';
import '../utils/timeline.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/share_urls.dart';
import '../widgets/ai_summary_sheet.dart';
import '../widgets/common.dart';
import '../widgets/share_actions.dart';
import '../ui/icons.dart';

class IssueScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final int number;

  const IssueScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.number,
  });

  @override
  State<IssueScreen> createState() => _IssueScreenState();
}

class _IssueScreenState extends State<IssueScreen> {
  late Future<GsThread> _thread;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _thread = loadThread(
        widget.github, widget.owner, widget.repo, widget.number)
      ..ignore();
  }

  Future<void> _comment() async {
    var participants = const <String>{};
    try {
      participants = (await _thread).participants;
    } catch (_) {
      // Writing still works when the thread failed to load.
    }
    if (!mounted) return;
    final o = widget.owner, r = widget.repo, n = widget.number;
    final sent = await openComposer(
      context,
      heading: 'Comment on #$n',
      github: widget.github,
      repo: '$o/$r',
      draftKey: 'comment:$o/$r#$n',
      participants: participants,
      onSubmit: (ctx, result) => runQueued(
        ctx,
        'comment',
        {'owner': o, 'repo': r, 'number': n, 'body': result.body},
        () => widget.github.addIssueComment(o, r, n, result.body),
      ),
    );
    if (sent && mounted) setState(_load);
  }

  Future<void> _update(Future<void> Function() action) async {
    final ok = await runAction(context, action, success: 'Updated');
    if (ok && mounted) setState(_load);
  }

  /// Like [_update], but saved for later when offline.
  Future<void> _queued(String type, Map<String, dynamic> change,
      Future<void> Function() action) async {
    final ok = await runQueued(
      context,
      type,
      {
        'owner': widget.owner,
        'repo': widget.repo,
        'number': widget.number,
        ...change,
      },
      action,
      success: 'Updated',
    );
    if (ok && mounted) setState(_load);
  }

  /// Asks for a comma separated list. Returns null if cancelled.
  Future<List<String>?> _askList(String title, List<String> current) async {
    var text = current.join(', ');
    final controller = TextEditingController(text: text);
    final save = await showGsDialog<bool>(
      context,
      title: title,
      content: GsInput(controller: controller, hint: 'Comma separated'),
      actions: (ctx) => [
        GsButton('Save', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    final value = controller.text;
    controller.dispose();
    if (save != true) return null;
    return [
      for (final part in value.split(','))
        if (part.trim().isNotEmpty) part.trim()
    ];
  }

  Future<void> _manage() async {
    final gh = widget.github;
    final o = widget.owner, r = widget.repo, n = widget.number;
    final Map<String, dynamic> issue;
    try {
      issue = (await _thread).issue;
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final open = issue['state'] == 'open';
    final choice = await showGsSheet<String>(
      context,
      Builder(
        builder: (sheet) => GsGroup(children: [
          for (final (id, label, glyph) in [
            ('state', open ? 'Close' : 'Reopen', GsGlyph.check),
            ('labels', 'Edit labels', GsGlyph.edit),
            ('assignees', 'Edit assignees', GsGlyph.userAdd),
            ('+1', 'React 👍', GsGlyph.addComment),
            ('heart', 'React ❤️', GsGlyph.addComment),
          ])
            GsRow(
                glyph: glyph,
                title: label,
                onTap: () => Navigator.pop(sheet, id)),
        ]),
      ),
      title: 'Manage #$n',
    );
    if (choice == null || !mounted) return;
    if (choice == 'state') {
      final state = open ? 'closed' : 'open';
      await _queued('state', {'state': state},
          () => gh.updateIssue(o, r, n, state: state));
    } else if (choice == 'labels' || choice == 'assignees') {
      final isLabels = choice == 'labels';
      final next = await _askList(isLabels ? 'Labels' : 'Assignees', [
        for (final e in (issue[choice] as List? ?? []))
          e[isLabels ? 'name' : 'login'].toString()
      ]);
      if (next == null || !mounted) return;
      if (isLabels) {
        await _queued('labels', {'labels': next},
            () => gh.updateIssue(o, r, n, labels: next));
      } else {
        await _update(() => gh.updateIssue(o, r, n, assignees: next));
      }
    } else {
      await _update(() => gh.addReaction(o, r, n, choice));
    }
  }

  /// Summarizes the description and the discussion so far.
  Future<void> _aiSummary() async {
    final GsThread thread;
    try {
      thread = await _thread;
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final issue = thread.issue;
    final b = StringBuffer((issue['body'] ?? '').toString());
    // The first entry is the description itself.
    for (final c
        in thread.entries.skip(1).whereType<CommentEntry>().take(25)) {
      b
        ..writeln('\n\n${c.author} wrote:')
        ..writeln(c.body);
    }
    await showAiSummarySheet(
      context,
      kind: issue['pull_request'] != null ? 'pull request' : 'issue',
      title: (issue['title'] ?? '').toString(),
      body: b.toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: '#${widget.number}',
      actions: [
        GsIconButton(GsGlyph.code, label: 'AI summary', onTap: _aiSummary),
        GsIconButton(GsGlyph.more, label: 'Manage', onTap: _manage),
        GsIconButton(
          GsGlyph.addComment,
          label: 'Add comment',
          color: Gs.accent,
          onTap: _comment,
        ),
        ShareButton(GitHubUrls(widget.github.apiBase)
            .issue(widget.owner, widget.repo, widget.number)),
      ],
      body: FutureBuilder<GsThread>(
        future: _thread,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: const [
                GsSkeleton(height: 60),
                SizedBox(height: 12),
                GsSkeleton(height: 120),
              ],
            );
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(Gs.l),
              child: GsState(friendlyError(snapshot.error),
                  onRetry: () => setState(_load)),
            );
          }
          final thread = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 90),
            children: [
              Text((thread.issue['title'] ?? '').toString(), style: g.title),
              for (final entry in thread.entries) ...[
                const SizedBox(height: Gs.m),
                TimelineEntryView(entry, onOpen: openLink),
              ],
            ],
          );
        },
      ),
    );
  }
}
