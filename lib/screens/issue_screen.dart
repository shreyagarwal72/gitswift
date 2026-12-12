import '../services/link_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/markdown_helper.dart';
import '../widgets/common.dart';
import 'detail_screen.dart';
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
  late Future<List<Map<String, dynamic>>> _thread;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _thread = _fetch()..ignore();
  }

  /// The issue itself followed by its comments.
  Future<List<Map<String, dynamic>>> _fetch() async {
    final issue = await widget.github
        .getIssue(widget.owner, widget.repo, widget.number);
    final comments = await widget.github
        .getIssueComments(widget.owner, widget.repo, widget.number);
    return [issue, ...comments];
  }

  Future<void> _comment() async {
    var text = '';
    final send = await showGsDialog<bool>(
      context,
      title: 'Add comment',
      content: GsInput(
          hint: 'Write a comment', maxLines: 5, onChanged: (v) => text = v),
      actions: (ctx) => [
        GsButton('Comment', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    if (send != true || text.trim().isEmpty || !mounted) return;
    final ok = await runQueued(
      context,
      'comment',
      {
        'owner': widget.owner,
        'repo': widget.repo,
        'number': widget.number,
        'body': text.trim(),
      },
      () => widget.github.addIssueComment(
          widget.owner, widget.repo, widget.number, text.trim()),
    );
    if (ok && mounted) setState(_load);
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
    if (save != true) return null;
    return [
      for (final part in controller.text.split(','))
        if (part.trim().isNotEmpty) part.trim()
    ];
  }

  Future<void> _manage() async {
    final gh = widget.github;
    final o = widget.owner, r = widget.repo, n = widget.number;
    final Map<String, dynamic> issue;
    try {
      issue = (await _thread).first;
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

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: '#${widget.number}',
      actions: [
        GsIconButton(GsGlyph.more, label: 'Manage', onTap: _manage),
        GsIconButton(
          GsGlyph.addComment,
          label: 'Add comment',
          color: Gs.accent,
          onTap: _comment,
        ),
        GsIconButton(
          GsGlyph.external,
          label: 'Open on GitHub',
          onTap: () => openUrl(
              'https://github.com/${widget.owner}/${widget.repo}/issues/${widget.number}'),
        ),
      ],
      body: FutureBuilder<List<Map<String, dynamic>>>(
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
              Text((thread.first['title'] ?? '').toString(), style: g.title),
              for (final entry in thread) ...[
                const SizedBox(height: Gs.m),
                GsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((entry['user']?['login'] ?? '').toString(),
                          style: g.heading),
                      const SizedBox(height: 8),
                      MarkdownBody(
                        data: cleanGitHubMarkdown(
                            (entry['body'] ?? '_No description_').toString()),
                        onTapLink: (_, href, __) => openLink(href ?? ''),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
