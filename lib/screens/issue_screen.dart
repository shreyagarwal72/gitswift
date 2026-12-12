import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../services/github_service.dart';
import '../utils/markdown_helper.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import 'detail_screen.dart';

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
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add comment'),
        content: TextField(maxLines: 5, onChanged: (v) => text = v),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Comment'),
          ),
        ],
      ),
    );
    if (send != true || text.trim().isEmpty || !mounted) return;
    final ok = await runAction(
      context,
      () => widget.github.addIssueComment(
          widget.owner, widget.repo, widget.number, text.trim()),
    );
    if (ok && mounted) setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('#${widget.number}'),
        actions: [
          IconButton(
            tooltip: 'Open on GitHub',
            onPressed: () => openUrl(
                'https://github.com/${widget.owner}/${widget.repo}/issues/${widget.number}'),
            icon: const Icon(Icons.open_in_browser_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _comment,
        child: const Icon(Icons.add_comment_rounded),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _thread,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorView(
                error: snapshot.error, onRetry: () => setState(_load));
          }
          final thread = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
            children: [
              Text((thread.first['title'] ?? '').toString(),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              for (final entry in thread) ...[
                const Divider(height: 32),
                Text((entry['user']?['login'] ?? '').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                MarkdownBody(
                  data: cleanGitHubMarkdown(
                      (entry['body'] ?? '_No description_').toString()),
                  onTapLink: (_, href, __) => openUrl(href ?? ''),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
