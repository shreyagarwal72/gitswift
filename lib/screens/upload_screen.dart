import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/github_service.dart';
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
    if (result != null && mounted) setState(() => _picked = result.files);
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
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Commit ${files.length} file(s)?'),
        content: SingleChildScrollView(
          child: Text(
              '${files.keys.join('\n')}\n\nExisting files with these paths are overwritten.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Commit'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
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
      success: 'Committed',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.newFile ? 'New file' : 'Upload files')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _folder,
            decoration: const InputDecoration(labelText: 'Folder (empty = root)'),
          ),
          if (widget.newFile) ...[
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'File name'),
            ),
            TextField(
              controller: _text,
              minLines: 8,
              maxLines: null,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: const InputDecoration(labelText: 'Content'),
            ),
          ] else ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.attach_file_rounded),
              label: const Text('Choose files'),
            ),
            for (final f in _picked)
              ListTile(dense: true, title: Text(f.name)),
          ],
          TextField(
            controller: _message,
            decoration: const InputDecoration(labelText: 'Commit message'),
          ),
          const SizedBox(height: 16),
          if (_busy) Text('Uploading, $_done file(s) done'),
          FilledButton(
            onPressed: _busy ? null : _commit,
            child: Text(_busy ? 'Working...' : 'Commit'),
          ),
        ],
      ),
    );
  }
}
