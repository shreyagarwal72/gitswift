import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../utils/markdown_helper.dart';
import '../widgets/common.dart';

class CodeViewerScreen extends StatefulWidget {
  final String fileName;
  final String content;
  final GitHubService? github;
  final String? owner;
  final String? repo;
  final String? path;
  final String? sha;
  final String? branch;

  const CodeViewerScreen({
    super.key,
    required this.fileName,
    required this.content,
    this.github,
    this.owner,
    this.repo,
    this.path,
    this.sha,
    this.branch,
  });

  @override
  State<CodeViewerScreen> createState() => _CodeViewerScreenState();
}

class _CodeViewerScreenState extends State<CodeViewerScreen> {
  late TextEditingController _editorController;
  bool _editing = false;
  bool _previewMd = false;
  bool _committing = false;
  final _undo = UndoHistoryController();
  late String? _sha = widget.sha;
  late String _saved = widget.content;

  bool get _isMarkdown => widget.fileName.toLowerCase().endsWith('.md');
  bool get _canCommit =>
      widget.github != null &&
      widget.owner != null &&
      widget.repo != null &&
      widget.path != null &&
      widget.sha != null;

  @override
  void initState() {
    super.initState();
    _editorController = TextEditingController(text: widget.content);
    _previewMd = _isMarkdown;
  }

  @override
  void dispose() {
    _editorController.dispose();
    _undo.dispose();
    super.dispose();
  }

  Future<void> _commitChanges() async {
    final msgCtrl =
        TextEditingController(text: 'Update ${widget.fileName} via GitSwift');
    final msg = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Commit Changes'),
        content: TextField(
          controller: msgCtrl,
          decoration: const InputDecoration(hintText: 'Commit message'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, msgCtrl.text.trim()),
            child: const Text('Commit'),
          ),
        ],
      ),
    );
    if (msg == null || msg.isEmpty) return;

    setState(() => _committing = true);
    try {
      final newSha = await widget.github!.updateFileContent(
        owner: widget.owner!,
        repo: widget.repo!,
        path: widget.path!,
        content: _editorController.text,
        message: msg,
        sha: _sha!,
        branch: widget.branch,
      );
      _sha = newSha;
      _saved = _editorController.text;
      if (mounted) {
        setState(() => _editing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Committed to repository!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _committing = false);
    }
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${widget.fileName}?'),
        content: const Text('This commits the deletion to the repository.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final ok = await runAction(
      context,
      () => widget.github!.deleteFile(
        owner: widget.owner!,
        repo: widget.repo!,
        path: widget.path!,
        sha: _sha!,
        branch: widget.branch,
        message: 'Delete ${widget.fileName} via GitSwift',
      ),
      success: 'File deleted',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  void _insert(String text) {
    final value = _editorController.value;
    final sel = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    _editorController.value = TextEditingValue(
      text: value.text.replaceRange(sel.start, sel.end, text),
      selection: TextSelection.collapsed(offset: sel.start + text.length),
    );
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard unsaved changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      _editorController.text = _saved;
      setState(() => _editing = false);
    }
  }

  Widget _buildEditor() {
    final symbols = _isMarkdown
        ? ['# ', '**', '_', '`', '- ', '[](url)', '```\n']
        : ['  ', '{', '}', '(', ')', '[', ']', ';', '=', '"'];
    return Column(
      children: [
        Expanded(
          child: TextField(
            controller: _editorController,
            undoController: _undo,
            onChanged: (_) => setState(() {}),
            maxLines: null,
            expands: true,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              color: AppColors.white,
              height: 1.5,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.all(16),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              IconButton(
                color: AppColors.white,
                onPressed: _undo.undo,
                icon: const Icon(Icons.undo_rounded),
              ),
              IconButton(
                color: AppColors.white,
                onPressed: _undo.redo,
                icon: const Icon(Icons.redo_rounded),
              ),
              for (final s in symbols)
                TextButton(
                  onPressed: () => _insert(s),
                  child: Text(s.trim().isEmpty ? 'Tab' : s.trim()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentText = _editorController.text;
    final lines = currentText.split('\n');

    return PopScope(
      canPop: !_editing || _editorController.text == _saved,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
      backgroundColor: _previewMd && !_editing
          ? AppColors.bg(context)
          : AppColors.obsidian,
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        title: Text(
          widget.fileName,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          if (_isMarkdown && !_editing)
            IconButton(
              tooltip: _previewMd ? 'View Raw' : 'Preview Markdown',
              icon: Icon(
                _previewMd ? Icons.code_rounded : Icons.visibility_rounded,
                size: 20,
              ),
              onPressed: () => setState(() => _previewMd = !_previewMd),
            ),
          if (_canCommit)
            IconButton(
              tooltip: _editing ? 'Cancel Edit' : 'Edit File',
              icon: Icon(
                _editing ? Icons.close_rounded : Icons.edit_rounded,
                size: 20,
              ),
              onPressed: () => setState(() {
                if (_editing) _editorController.text = _saved;
                _editing = !_editing;
              }),
            ),
          if (_editing)
            IconButton(
              tooltip: 'Commit',
              icon: _committing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.orange,
                      ),
                    )
                  : const Icon(Icons.check_rounded, color: AppColors.orange),
              onPressed: _committing ? null : _commitChanges,
            ),
          if (_canCommit && !_editing)
            IconButton(
              tooltip: 'Delete file',
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
              onPressed: _delete,
            ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy_rounded, size: 20),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: currentText));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copied to clipboard')),
              );
            },
          ),
        ],
      ),
      body: _editing
          ? _buildEditor()
          : _previewMd
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: MarkdownBody(
                    data: cleanGitHubMarkdown(currentText),
                    selectable: true,
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(lines.length, (i) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 40,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                            ),
                            Text(
                              lines[i],
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12.5,
                                color: AppColors.white,
                                height: 1.5,
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
    ),
    );
  }
}
