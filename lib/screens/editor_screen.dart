import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/conflicts.dart';
import '../widgets/common.dart';
import 'api_list_screen.dart';

/// Colours strings, comments, numbers and common keywords.
class CodeController extends TextEditingController {
  CodeController({super.text});

  static final _token = RegExp(
      r'''(//[^\n]*|#[^\n]*)|("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|\b(\d+(?:\.\d+)?)\b|\b(abstract|async|await|break|case|catch|class|const|continue|def|else|enum|export|extends|final|for|from|fun|function|if|implements|import|in|interface|let|new|null|package|return|static|switch|this|throw|try|type|val|var|void|while|with|yield|true|false)\b''');

  @override
  TextSpan buildTextSpan(
      {required BuildContext context,
      TextStyle? style,
      required bool withComposing}) {
    // Large files are shown plain to keep typing fast.
    if (text.length > 20000) return TextSpan(style: style, text: text);
    const colors = [
      Color(0xFF6B7280),
      Color(0xFF16A34A),
      Color(0xFF2563EB),
      Color(0xFFD97706),
    ];
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in _token.allMatches(text)) {
      if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
      final kind = [1, 2, 3, 4].firstWhere((i) => m[i] != null);
      spans.add(
          TextSpan(text: m[0], style: TextStyle(color: colors[kind - 1])));
      at = m.end;
    }
    spans.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: style, children: spans);
  }
}

/// Edit several files and save them as one commit.
class EditorScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final String? branch;
  const EditorScreen(
      {super.key,
      required this.github,
      required this.owner,
      required this.repo,
      this.branch});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final Map<String, CodeController> _files = {};
  String? _current;
  bool _busy = false;

  /// Text each file had when opened; null for a new file.
  final Map<String, String?> _original = {};
  bool _wasDirty = false;

  List<String> get _changed => [
        for (final e in _files.entries)
          if (e.value.text != _original[e.key]) e.key
      ];

  void _onEdit() {
    final dirty = _changed.isNotEmpty;
    if (dirty != _wasDirty && mounted) setState(() => _wasDirty = dirty);
  }

  @override
  void dispose() {
    for (final c in _files.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _open() async {
    final v = await askFields(context, 'Open or create file', ['Path'],
        action: 'Open');
    if (v == null || v[0].isEmpty || !mounted) return;
    final path = v[0];
    if (_files.containsKey(path)) {
      setState(() => _current = path);
      return;
    }
    var content = '';
    var missing = false;
    final ok = await runAction(context, () async {
      try {
        content = await widget.github.getFileContent(
            widget.owner, widget.repo, path,
            ref: widget.branch);
      } catch (e) {
        // A missing file starts empty; anything else is a real error.
        if (!e.toString().contains('404')) rethrow;
        missing = true;
      }
    });
    if (!ok || !mounted) return;
    if (missing) {
      final create = await gsConfirm(context, 'Create a new file?',
          message: '$path does not exist on this branch.', confirm: 'Create');
      if (!create || !mounted) return;
    }
    setState(() {
      _original[path] = missing ? null : content;
      _files[path] = CodeController(text: content)..addListener(_onEdit);
      _current = path;
      _wasDirty = _changed.isNotEmpty;
    });
  }

  Future<void> _resolve() async {
    final controller = _files[_current];
    if (controller == null) return;
    final List<Chunk> chunks;
    try {
      chunks = parseConflicts(controller.text);
    } on FormatException catch (e) {
      showGsToast(context, e.message, error: true);
      return;
    }
    if (!chunks.any((c) => c.theirs != null)) {
      showGsToast(context, 'No conflict markers in this file.');
      return;
    }
    final result = await Navigator.push<String>(
        context, gsRoute(ConflictScreen(chunks: chunks)));
    if (result != null && mounted) controller.text = result;
  }

  Future<void> _confirmLeave() async {
    final leave = await gsConfirm(context, 'Discard unsaved changes?',
        confirm: 'Discard', cancel: 'Keep editing');
    if (leave && mounted) Navigator.pop(context);
  }

  Future<void> _commit() async {
    final changed = _changed;
    if (changed.isEmpty) {
      showGsToast(context, 'Nothing has changed.');
      return;
    }
    final v = await askFields(
        context, 'Commit ${changed.length} file(s)', ['Message'],
        action: 'Commit');
    if (v == null || v[0].isEmpty || !mounted) return;
    setState(() => _busy = true);
    final ok = await runAction(
        context,
        () => widget.github.commitFiles(
              owner: widget.owner,
              repo: widget.repo,
              branch: widget.branch,
              message: v[0],
              files: {
                for (final path in changed)
                  path: utf8.encode(_files[path]!.text)
              },
            ),
        buzz: true,
      success: 'Committed');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return PopScope(
      canPop: !_wasDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: GsScaffold(
      title: 'Editor',
      actions: [
        GsIconButton(GsGlyph.add, label: 'Open file', onTap: _open),
        GsIconButton(GsGlyph.merge,
            label: 'Resolve conflicts', onTap: _resolve),
      ],
      bottom: _files.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.all(Gs.m),
              child: GsButton('Commit',
                  loading: _busy, onTap: _busy ? null : _commit),
            ),
      body: _current == null
          ? const Padding(
              padding: EdgeInsets.all(Gs.l),
              child: GsState('Tap + to open a file'))
          : Column(children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final path in _files.keys)
                    Padding(
                      padding: const EdgeInsets.only(left: Gs.s),
                      child: Pressable(
                        label: path,
                        onTap: () => setState(() => _current = path),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: path == _current
                                ? Gs.accent
                                : Gs.of(context).sunken,
                            borderRadius: BorderRadius.circular(Gs.pill),
                          ),
                          child: Text(path.split('/').last,
                              style: Gs.of(context).body.copyWith(
                                  color: path == _current
                                      ? Gs.onAccent
                                      : Gs.of(context).text)),
                        ),
                      ),
                    ),
                ]),
              ),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: TextField(
                    key: ValueKey(_current),
                    controller: _files[_current],
                    expands: true,
                    maxLines: null,
                    autocorrect: false,
                    enableSuggestions: false,
                    textAlignVertical: TextAlignVertical.top,
                    style: g.code,
                    decoration: const InputDecoration(
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(Gs.m)),
                  ),
                ),
              ),
            ]),
      ),
    );
  }
}

/// Ours and theirs side by side; returns the resolved text.
class ConflictScreen extends StatefulWidget {
  final List<Chunk> chunks;
  const ConflictScreen({super.key, required this.chunks});

  @override
  State<ConflictScreen> createState() => _ConflictScreenState();
}

class _ConflictScreenState extends State<ConflictScreen> {
  /// Chunk index to chosen text.
  final Map<int, String> _picked = {};

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final conflicts = [
      for (var i = 0; i < widget.chunks.length; i++)
        if (widget.chunks[i].theirs != null) i
    ];
    Widget pane(int i, String title, String text) => Expanded(
          child: GsCard(
            color: _picked[i] == text ? g.sunken : null,
            onTap: () => setState(() => _picked[i] = text),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: g.heading),
                Text(text, style: g.code),
              ],
            ),
          ),
        );
    return GsScaffold(
      title: '${_picked.length} of ${conflicts.length} resolved',
      bottom: _picked.length < conflicts.length
          ? null
          : Padding(
              padding: const EdgeInsets.all(Gs.m),
              child: GsButton('Use result', onTap: () {
                Navigator.pop(context, [
                  for (var i = 0; i < widget.chunks.length; i++)
                    _picked[i] ?? widget.chunks[i].ours
                ].join('\n'));
              }),
            ),
      body: ListView(padding: const EdgeInsets.all(Gs.m), children: [
        for (final i in conflicts) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            pane(i, 'Ours', widget.chunks[i].ours),
            const SizedBox(width: Gs.s),
            pane(i, 'Theirs', widget.chunks[i].theirs!),
          ]),
          const SizedBox(height: Gs.m),
        ],
      ]),
    );
  }
}
