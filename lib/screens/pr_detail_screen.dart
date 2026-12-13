import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import 'diff_screen.dart';
import 'issue_screen.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/diff_parser.dart';
import '../widgets/common.dart';

class PrDetailScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final int number;
  final String title;

  const PrDetailScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.number,
    required this.title,
  });

  @override
  State<PrDetailScreen> createState() => _PrDetailScreenState();
}

class _PrDetailScreenState extends State<PrDetailScreen> {
  late Future<List<Map<String, dynamic>>> _filesFuture;
  bool _merging = false;
  bool _submitting = false;

  /// Line comments waiting to be sent with the review, keyed by position.
  final Map<String, Map<String, dynamic>> _drafts = {};

  /// Head commit the shown diff belongs to.
  String? _headSha;

  @override
  void initState() {
    super.initState();
    _filesFuture = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    _headSha = await widget.github
        .getPrHeadSha(widget.owner, widget.repo, widget.number);
    return widget.github
        .getPullRequestFiles(widget.owner, widget.repo, widget.number);
  }

  Future<void> _mergePr() async {
    setState(() => _merging = true);
    try {
      await widget.github.mergePullRequest(
        widget.owner,
        widget.repo,
        widget.number,
      );
      if (mounted) {
        showGsToast(context, 'Pull Request merged!');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        showGsToast(context, friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _merging = false);
    }
  }

  static String _key(String path, int line, String side) => '$side:$line:$path';

  /// Adds, edits or (when emptied) removes the draft on one line.
  Future<void> _lineComment(String path, int line, String side) async {
    final key = _key(path, line, side);
    var text = (_drafts[key]?['body'] ?? '').toString();
    final controller = TextEditingController(text: text);
    final save = await showGsDialog<bool>(
      context,
      title: 'Comment on line $line',
      content: GsInput(
          controller: controller,
          hint: 'Empty removes the draft',
          maxLines: 5,
          onChanged: (v) => text = v),
      actions: (ctx) => [
        GsButton('Save draft', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    if (save != true || !mounted) return;
    setState(() {
      if (text.trim().isEmpty) {
        _drafts.remove(key);
      } else {
        _drafts[key] = {
          'path': path,
          'line': line,
          'side': side,
          'body': text.trim(),
        };
      }
    });
  }

  Future<void> _review() async {
    var summary = '';
    final count = _drafts.length;
    final event = await showGsDialog<String>(
      context,
      title: count == 0 ? 'Review' : 'Review ($count line comments)',
      content: GsInput(
          hint: 'Summary (required except to approve)',
          maxLines: 5,
          onChanged: (v) => summary = v),
      actions: (ctx) => [
        GsButton('Approve', onTap: () => Navigator.pop(ctx, 'APPROVE')),
        GsButton('Request changes',
            primary: false,
            onTap: () => Navigator.pop(ctx, 'REQUEST_CHANGES')),
        GsButton('Comment',
            primary: false, onTap: () => Navigator.pop(ctx, 'COMMENT')),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    if (event == null || !mounted) return;
    if (event != 'APPROVE' && summary.trim().isEmpty) {
      showGsToast(context, 'Write a summary first.', error: true);
      return;
    }
    setState(() => _submitting = true);
    final ok = await runAction(
      context,
      () => widget.github.submitPrReview(
        owner: widget.owner,
        repo: widget.repo,
        prNumber: widget.number,
        event: event,
        body: summary.trim(),
        commitId: _headSha,
        comments: _drafts.values.toList(),
      ),
      success: 'Review submitted',
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (ok) _drafts.clear();
    });
  }

  Future<void> _confirmDiscard() async {
    final leave = await showGsDialog<bool>(
      context,
      title: 'Discard draft comments?',
      content: Text('${_drafts.length} not yet submitted.'),
      actions: (ctx) => [
        GsButton('Discard', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Keep', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    if (leave == true && mounted) {
      setState(_drafts.clear);
      // Wait for PopScope to rebuild before popping.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return PopScope(
      canPop: _drafts.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: GsScaffold(
      title: 'PR #${widget.number}',
      actions: [
        GsIconButton(
          GsGlyph.file,
          label: 'Diff viewer',
          onTap: () async {
            try {
              final files = await _filesFuture;
              if (!context.mounted || files.isEmpty) return;
              await Navigator.push(context, gsRoute(DiffScreen(files: files)));
            } catch (_) {
              // The list below already shows the error.
            }
          },
        ),
        GsIconButton(
          GsGlyph.addComment,
          label: 'Conversation',
          onTap: () => Navigator.push(
            context,
            gsRoute(IssueScreen(
              github: widget.github,
              owner: widget.owner,
              repo: widget.repo,
              number: widget.number,
            )),
          ),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, Gs.m),
            child: SizedBox(
              width: double.infinity,
              child: GsCard(child: Text(widget.title, style: g.heading)),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _filesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return ListView(
                    padding: const EdgeInsets.symmetric(horizontal: Gs.l),
                    children: const [
                      GsSkeleton(height: 120),
                      SizedBox(height: 12),
                      GsSkeleton(height: 120),
                    ],
                  );
                }
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(Gs.l),
                    child: GsState(friendlyError(snapshot.error)),
                  );
                }
                final files = snapshot.data ?? [];
                if (files.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(Gs.l),
                    child: GsState('No changed files'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 100),
                  itemCount: files.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _DiffFile(
                        file: files[index],
                        drafted: _drafts.keys.toSet(),
                        onComment: _lineComment);
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(Gs.l, Gs.s, Gs.l, Gs.m),
        child: Row(
          children: [
            Expanded(
              child: GsButton(
                _submitting
                    ? 'Sending...'
                    : _drafts.isEmpty
                        ? 'Review'
                        : 'Review (${_drafts.length})',
                primary: false,
                onTap: _merging || _submitting ? null : _review,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GsButton(
                _merging ? 'Merging...' : 'Merge',
                onTap: _merging || _submitting || _drafts.isNotEmpty
                    ? null
                    : _mergePr,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// One changed file as a slab that folds its diff away when tapped.
class _DiffFile extends StatefulWidget {
  final Map<String, dynamic> file;
  final void Function(String path, int line, String side) onComment;
  final Set<String> drafted;
  const _DiffFile(
      {required this.file, required this.drafted, required this.onComment});

  @override
  State<_DiffFile> createState() => _DiffFileState();
}

class _DiffFileState extends State<_DiffFile>
    with AutomaticKeepAliveClientMixin {
  bool _open = true;

  @override
  bool get wantKeepAlive => true;

  /// Diff lines; tapping one drafts a comment on it.
  List<Widget> _lines(Gs g, String patch) {
    final path = widget.file['filename'].toString();
    return [
      for (final l in parsePatch(patch))
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: l.line == null
              ? null
              : () => widget.onComment(path, l.line!, l.side),
          child: Container(
            color: widget.drafted.contains(
                    _PrDetailScreenState._key(path, l.line ?? -1, l.side))
                ? g.muted.withValues(alpha: 0.2)
                : null,
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              l.text,
              style: g.code.copyWith(
                fontSize: 11.5,
                color: l.text.startsWith('+')
                    ? const Color(0xFF22C55E)
                    : l.text.startsWith('-')
                        ? Gs.danger
                        : g.muted,
              ),
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final g = Gs.of(context);
    final f = widget.file;
    final patch = (f['patch'] ?? '').toString();
    return Container(
      decoration: BoxDecoration(
        color: g.surface,
        borderRadius: BorderRadius.circular(Gs.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Pressable(
            label: '${_open ? 'Collapse' : 'Expand'} ${f['filename']}',
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(Gs.m),
              child: Row(
                children: [
                  Expanded(
                    child: Text((f['filename'] ?? '').toString(),
                        style: g.code.copyWith(fontWeight: FontWeight.w600)),
                  ),
                  Text('+${f['additions'] ?? 0}',
                      style: g.code.copyWith(color: const Color(0xFF16A34A))),
                  const SizedBox(width: Gs.s),
                  Text('-${f['deletions'] ?? 0}',
                      style: g.code.copyWith(color: Gs.danger)),
                ],
              ),
            ),
          ),
          if (_open && patch.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(Gs.m, 0, Gs.m, Gs.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _lines(g, patch),
              ),
            ),
        ],
      ),
    );
  }
}
