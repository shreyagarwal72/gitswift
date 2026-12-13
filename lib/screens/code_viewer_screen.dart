import 'package:flutter/material.dart';
import '../ui/readme_view.dart';
import 'package:flutter/services.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import '../ui/icons.dart';
import '../widgets/file_menu.dart';
import 'file_tools_screen.dart';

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

  /// Lines picked for a link with an anchor.
  int? _line, _endLine;

  /// First tap picks a line, a second one a range, a third starts over.
  void _pickLine(int n) => setState(() {
        if (_line == null || _endLine != null) {
          _line = n;
          _endLine = null;
        } else if (n == _line) {
          _line = null;
        } else {
          _endLine = n;
        }
      });

  bool _picked(int n) {
    final a = _line;
    if (a == null) return false;
    final b = _endLine ?? a;
    return n >= (a < b ? a : b) && n <= (a < b ? b : a);
  }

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
    final msg = await showGsDialog<String>(
      context,
      title: 'Commit Changes',
      content: GsInput(controller: msgCtrl, hint: 'Commit message'),
      actions: (ctx) => [
        GsButton('Commit', onTap: () => Navigator.pop(ctx, msgCtrl.text.trim())),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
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
        showGsToast(context, 'Committed to repository!');
      }
    } catch (e) {
      if (mounted) {
        showGsToast(context, friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _committing = false);
    }
  }

  Future<void> _delete() async {
    final sure = await gsConfirm(
      context,
      'Delete ${widget.fileName}?',
      message: 'This commits the deletion to the repository.',
      confirm: 'Delete',
    );
    if (!sure || !mounted) return;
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
    final leave = await gsConfirm(
      context,
      'Discard unsaved changes?',
      confirm: 'Discard',
      cancel: 'Keep editing',
    );
    if (leave && mounted) {
      _editorController.text = _saved;
      setState(() => _editing = false);
    }
  }

  Widget _buildEditor() {
    final g = Gs.of(context);
    final symbols = _isMarkdown
        ? ['# ', '**', '_', '`', '- ', '[](url)', '```\n']
        : ['  ', '{', '}', '(', ')', '[', ']', ';', '=', '"'];
    return Column(
      children: [
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(Gs.m, 0, Gs.m, Gs.s),
            decoration: BoxDecoration(
              color: g.sunken,
              borderRadius: BorderRadius.circular(Gs.radius),
            ),
            child: TextField(
              controller: _editorController,
              undoController: _undo,
              onChanged: (_) => setState(() {}),
              maxLines: null,
              expands: true,
              autocorrect: false,
              enableSuggestions: false,
              cursorColor: Gs.accent,
              style: g.code.copyWith(fontSize: 13, height: 1.5),
              decoration: const InputDecoration(
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16),
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Gs.s),
          child: Row(
            children: [
              GsIconButton(GsGlyph.undo, label: 'Undo', onTap: _undo.undo),
              GsIconButton(GsGlyph.redo, label: 'Redo', onTap: _undo.redo),
              for (final s in symbols)
                Padding(
                  padding: const EdgeInsets.only(left: Gs.s),
                  child: Pressable(
                    onTap: () => _insert(s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Gs.m, vertical: 10),
                      decoration: BoxDecoration(
                        color: g.sunken,
                        borderRadius: BorderRadius.circular(Gs.pill),
                      ),
                      child: Text(s.trim().isEmpty ? 'Tab' : s.trim(),
                          style: g.code),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Gs.s),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentText = _editorController.text;
    final lines = currentText.split('\n');
    final g = Gs.of(context);

    return PopScope(
      canPop: !_editing || _editorController.text == _saved,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: GsScaffold(
        title: widget.fileName,
        actions: [
          if (_isMarkdown && !_editing)
            GsIconButton(
              _previewMd ? GsGlyph.code : GsGlyph.eye,
              label: _previewMd ? 'View Raw' : 'Preview Markdown',
              onTap: () => setState(() => _previewMd = !_previewMd),
            ),
          if (_canCommit)
            GsIconButton(
              _editing ? GsGlyph.close : GsGlyph.edit,
              label: _editing ? 'Cancel Edit' : 'Edit File',
              onTap: () => setState(() {
                if (_editing) _editorController.text = _saved;
                _editing = !_editing;
              }),
            ),
          if (_editing)
            _committing
                ? const SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(child: GsSpinner(size: 18)),
                  )
                : GsIconButton(
                    GsGlyph.check,
                    label: 'Commit',
                    color: Gs.accent,
                    onTap: _commitChanges,
                  ),
          if (_canCommit && !_editing)
            GsIconButton(
              GsGlyph.trash,
              label: 'Delete file',
              onTap: _delete,
            ),
          if (!_editing &&
              widget.github != null &&
              widget.owner != null &&
              widget.repo != null &&
              widget.path != null)
            GsIconButton(
              GsGlyph.more,
              label: 'File actions',
              onTap: () {
                final tools = FileToolsScreen(
                  github: widget.github!,
                  owner: widget.owner!,
                  repo: widget.repo!,
                  path: widget.path!,
                  branch: widget.branch,
                  content: _saved,
                );
                showFileMenu(context,
                    github: widget.github!,
                    owner: widget.owner!,
                    repo: widget.repo!,
                    path: widget.path!,
                    ref: widget.branch,
                    line: _previewMd ? null : _line,
                    endLine: _previewMd ? null : _endLine,
                    tools: tools);
              },
            ),
          GsIconButton(
            GsGlyph.copy,
            label: 'Copy',
            onTap: () {
              Clipboard.setData(ClipboardData(text: currentText));
              showGsToast(context, 'Copied to clipboard');
            },
          ),
        ],
        body: _editing
            ? _buildEditor()
            : _previewMd
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: ReadmeView(
                      markdown: currentText,
                      owner: widget.owner ?? '',
                      repo: widget.repo ?? '',
                      branch: widget.branch ?? 'main',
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
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _pickLine(i + 1),
                                child: Container(
                                  width: 40,
                                  color: _picked(i + 1)
                                      ? Gs.accent.withValues(alpha: 0.25)
                                      : null,
                                  child: Text(
                                    '${i + 1}',
                                    style: g.code.copyWith(
                                        fontSize: 12, color: g.muted),
                                  ),
                                ),
                              ),
                              Text(
                                lines[i],
                                style: g.code.copyWith(height: 1.5),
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
