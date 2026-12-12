import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import 'issue_screen.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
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

  @override
  void initState() {
    super.initState();
    _filesFuture = widget.github.getPullRequestFiles(
      widget.owner,
      widget.repo,
      widget.number,
    );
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

  Future<String?> _askText(String title) async {
    var text = '';
    final send = await showGsDialog<bool>(
      context,
      title: title,
      content: GsInput(
          hint: 'Write a comment', maxLines: 5, onChanged: (v) => text = v),
      actions: (ctx) => [
        GsButton('Send', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    return send == true && text.trim().isNotEmpty ? text.trim() : null;
  }

  Future<void> _requestChanges() async {
    final body = await _askText('Request changes');
    if (body == null || !mounted) return;
    await runAction(
      context,
      () => widget.github.submitPrReview(
        owner: widget.owner,
        repo: widget.repo,
        prNumber: widget.number,
        event: 'REQUEST_CHANGES',
        body: body,
      ),
      success: 'Changes requested',
    );
  }

  Future<void> _lineComment(String path, int line, String side) async {
    final body = await _askText('Comment on line $line');
    if (body == null || !mounted) return;
    await runAction(
      context,
      () async => widget.github.addPrLineComment(
        owner: widget.owner,
        repo: widget.repo,
        prNumber: widget.number,
        body: body,
        commitId: await widget.github
            .getPrHeadSha(widget.owner, widget.repo, widget.number),
        path: path,
        line: line,
        side: side,
      ),
      success: 'Comment added',
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'PR #${widget.number}',
      actions: [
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
        GsIconButton(GsGlyph.edit,
            label: 'Request changes', onTap: _requestChanges),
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
                    return _DiffFile(file: files[index], onComment: _lineComment);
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
                'Approve',
                primary: false,
                onTap: _merging
                    ? null
                    : () => runAction(
                          context,
                          () => widget.github.submitPrReview(
                            owner: widget.owner,
                            repo: widget.repo,
                            prNumber: widget.number,
                            event: 'APPROVE',
                          ),
                          success: 'Pull Request approved!',
                        ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GsButton(
                _merging ? 'Merging...' : 'Merge',
                onTap: _merging ? null : _mergePr,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One changed file as a slab that folds its diff away when tapped.
class _DiffFile extends StatefulWidget {
  final Map<String, dynamic> file;
  final void Function(String path, int line, String side) onComment;
  const _DiffFile({required this.file, required this.onComment});

  @override
  State<_DiffFile> createState() => _DiffFileState();
}

class _DiffFileState extends State<_DiffFile>
    with AutomaticKeepAliveClientMixin {
  bool _open = true;

  @override
  bool get wantKeepAlive => true;

  /// Diff lines; holding one comments on its line number in the file.
  List<Widget> _lines(Gs g, String patch) {
    final hunk = RegExp(r'^@@ -(\d+)(?:,\d+)? \+(\d+)');
    var oldLine = 0, newLine = 0;
    final out = <Widget>[];
    for (final line in patch.split('\n')) {
      final m = hunk.firstMatch(line);
      int? target;
      var side = 'RIGHT';
      if (m != null) {
        oldLine = int.parse(m[1]!);
        newLine = int.parse(m[2]!);
      } else if (line.startsWith('-')) {
        target = oldLine++;
        side = 'LEFT';
      } else if (line.startsWith('+')) {
        target = newLine++;
      } else if (!line.startsWith('\\')) {
        oldLine++;
        target = newLine++;
      }
      final at = target, on = side;
      out.add(GestureDetector(
        onLongPress: at == null
            ? null
            : () => widget.onComment(
                widget.file['filename'].toString(), at, on),
        child: Text(
          line,
          style: g.code.copyWith(
            fontSize: 11.5,
            color: line.startsWith('+')
                ? const Color(0xFF22C55E)
                : line.startsWith('-')
                    ? Gs.danger
                    : g.muted,
          ),
        ),
      ));
    }
    return out;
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
