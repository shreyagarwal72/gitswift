import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Uploads several files, or creates a new one, in a single commit.
class UploadScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final String folder;
  final String? branch;
  final bool newFile;

  const UploadScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.folder,
    this.branch,
    this.newFile = false,
  });

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  late final _folder = TextEditingController(text: widget.folder);
  final _message = TextEditingController(text: 'Add files via GitSwift');
  final _name = TextEditingController();
  final _text = TextEditingController();
  List<PlatformFile> _picked = [];
  bool _busy = false;
  int _done = 0;

  bool _wasDirty = false;

  bool get _dirty =>
      _picked.isNotEmpty || _name.text.isNotEmpty || _text.text.isNotEmpty;

  void _onEdit() {
    if (_dirty != _wasDirty && mounted) setState(() => _wasDirty = _dirty);
  }

  @override
  void initState() {
    super.initState();
    _name.addListener(_onEdit);
    _text.addListener(_onEdit);
  }

  Future<void> _confirmLeave() async {
    final leave = await gsConfirm(context, 'Discard unsaved changes?',
        confirm: 'Discard', cancel: 'Keep editing');
    if (leave && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    for (final c in [_folder, _message, _name, _text]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final result = await FilePicker.platform
        .pickFiles(allowMultiple: true, withData: true);
    if (result != null && mounted) {
      setState(() => _picked = result.files);
      _onEdit();
    }
  }

  Future<void> _commit() async {
    final folder = _folder.text.trim().replaceAll(RegExp(r'^/+|/+$'), '');
    String full(String n) => folder.isEmpty ? n : '$folder/$n';
    final files = <String, List<int>>{
      if (widget.newFile && _name.text.trim().isNotEmpty)
        full(_name.text.trim()): utf8.encode(_text.text),
      for (final f in _picked)
        if (f.bytes != null) full(f.name): f.bytes!,
    };
    if (files.isEmpty) return;
    final sure = await gsConfirm(
      context,
      'Commit ${files.length} file(s)?',
      message:
          '${files.keys.join('\n')}\n\nExisting files with these paths are overwritten.',
      confirm: 'Commit',
    );
    if (!sure || !mounted) return;
    setState(() {
      _busy = true;
      _done = 0;
    });
    final ok = await runAction(
      context,
      () => widget.github.commitFiles(
        owner: widget.owner,
        repo: widget.repo,
        branch: widget.branch,
        files: files,
        message: _message.text.trim().isEmpty
            ? 'Add files via GitSwift'
            : _message.text.trim(),
        onProgress: (n) {
          if (mounted) setState(() => _done = n);
        },
      ),
      buzz: true,
      success: 'Committed',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  Widget _gap() => const SizedBox(height: Gs.m);

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return PopScope(
      canPop: !_wasDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: GsScaffold(
      title: widget.newFile ? 'New file' : 'Upload files',
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          GsInput(controller: _folder, hint: 'Folder (empty = root)'),
          _gap(),
          if (widget.newFile) ...[
            GsInput(controller: _name, hint: 'File name'),
            _gap(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: g.sunken,
                borderRadius: BorderRadius.circular(Gs.radius),
              ),
              child: TextField(
                controller: _text,
                minLines: 8,
                maxLines: null,
                style: g.code,
                cursorColor: Gs.accent,
                decoration: InputDecoration.collapsed(
                    hintText: 'Content', hintStyle: g.caption),
              ),
            ),
          ] else ...[
            GsButton('Choose files', primary: false, onTap: _busy ? null : _pick),
            for (final f in _picked)
              GsRow(glyph: GsGlyph.file, title: f.name),
          ],
          _gap(),
          GsInput(controller: _message, hint: 'Commit message'),
          const SizedBox(height: 16),
          if (_busy)
            Padding(
              padding: const EdgeInsets.only(bottom: Gs.s),
              child: Text('Uploading, $_done file(s) done', style: g.caption),
            ),
          GsButton(
            _busy ? 'Working...' : 'Commit',
            onTap: _busy ? null : _commit,
          ),
        ],
      ),
    ),
    );
  }
}
