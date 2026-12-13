import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../services/offline_queue.dart';
import '../utils/emoji_map.dart';
import '../utils/markdown_edit.dart';
import '../utils/markdown_helper.dart';
import 'components.dart';
import 'controls.dart';
import 'tokens.dart';

typedef IssueSuggestion = ({int number, String title});

/// Where unsent text is kept between visits.
abstract class DraftStore {
  Future<String?> read(String key);
  Future<void> write(String key, String text);
}

/// Drafts stored with the offline queue, per account.
class QueueDraftStore implements DraftStore {
  const QueueDraftStore();
  @override
  Future<String?> read(String key) => OfflineSync.instance.readDraft(key);
  @override
  Future<void> write(String key, String text) =>
      OfflineSync.instance.writeDraft(key, text);
}

/// Markdown composer: toolbar, preview, autocomplete and drafts.
class GsMarkdownEditor extends StatefulWidget {
  final TextEditingController controller;
  final String hint;

  /// Null turns draft saving off.
  final String? draftKey;
  final DraftStore drafts;

  /// Logins offered after `@`. Loaded on first use.
  final Future<List<String>> Function()? mentions;

  /// Issues offered after `#`, called after [debounce].
  final Future<List<IssueSuggestion>> Function(String query)? searchIssues;
  final Duration debounce;

  const GsMarkdownEditor({
    super.key,
    required this.controller,
    this.hint = 'Write a comment',
    this.draftKey,
    this.drafts = const QueueDraftStore(),
    this.mentions,
    this.searchIssues,
    this.debounce = const Duration(milliseconds: 350),
  });

  @override
  State<GsMarkdownEditor> createState() => _GsMarkdownEditorState();
}

typedef _Option = ({String label, String insert});

class _GsMarkdownEditorState extends State<GsMarkdownEditor> {
  final _focus = FocusNode();
  bool _preview = false;
  List<_Option> _options = const [];
  MdTrigger? _trigger;
  Timer? _searchTimer, _saveTimer;
  Future<List<String>>? _mentions;
  int _request = 0;
  String _lastText = '';

  TextEditingController get _c => widget.controller;

  static const _tools = [
    (MdAction.bold, 'B', 'Bold'),
    (MdAction.italic, 'I', 'Italic'),
    (MdAction.code, '<>', 'Code'),
    (MdAction.codeBlock, '{ }', 'Code block'),
    (MdAction.link, 'Link', 'Link'),
    (MdAction.quote, '“ ”', 'Quote'),
    (MdAction.bullet, '•', 'Bullet list'),
    (MdAction.numbered, '1.', 'Numbered list'),
    (MdAction.task, '☐', 'Task list'),
  ];

  @override
  void initState() {
    super.initState();
    _lastText = _c.text;
    _c.addListener(_changed);
    _restore();
  }

  Future<void> _restore() async {
    final key = widget.draftKey;
    if (key == null || _c.text.isNotEmpty) return;
    final saved = await widget.drafts.read(key);
    // Never overwrite something typed while the draft was loading.
    if (!mounted || saved == null || _c.text.isNotEmpty) return;
    _c.value = TextEditingValue(
        text: saved, selection: TextSelection.collapsed(offset: saved.length));
  }

  void _save() {
    final key = widget.draftKey;
    if (key != null) unawaited(widget.drafts.write(key, _c.text));
  }

  void _changed() {
    if (_c.text != _lastText) {
      _lastText = _c.text;
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(milliseconds: 400), _save);
    }
    _suggest();
  }

  void _show(List<_Option> options) {
    if (mounted && (options.isNotEmpty || _options.isNotEmpty)) {
      setState(() => _options = options);
    }
  }

  Future<void> _suggest() async {
    final sel = _c.selection;
    final t = sel.isValid && sel.isCollapsed
        ? findTrigger(_c.text, sel.start)
        : null;
    if (t == _trigger) return;
    _trigger = t;
    final request = ++_request;
    _searchTimer?.cancel();
    if (t == null) return _show(const []);

    switch (t.kind) {
      case ':':
        _show([
          for (final e in emojiShortcodes.entries
              .where((e) => e.key.startsWith(t.query))
              .take(5))
            (label: '${e.value}  :${e.key}:', insert: ':${e.key}:'),
        ]);
      case '@':
        final load = widget.mentions;
        if (load == null) return _show(const []);
        List<String> logins;
        try {
          logins = await (_mentions ??= load());
        } catch (_) {
          _mentions = null;
          logins = const [];
        }
        if (!mounted || request != _request) return;
        _show([
          for (final l in mentionMatches(logins, t.query))
            (label: '@$l', insert: '@$l'),
        ]);
      case '#':
        final search = widget.searchIssues;
        _show(const []);
        if (search == null) return;
        _searchTimer = Timer(widget.debounce, () async {
          List<IssueSuggestion> found;
          try {
            found = await search(t.query);
          } catch (_) {
            found = const [];
          }
          // A newer keystroke makes this answer stale.
          if (!mounted || request != _request) return;
          _show([
            for (final i in found.take(5))
              (label: '#${i.number}  ${i.title}', insert: '#${i.number}'),
          ]);
        });
    }
  }

  void _set(MdValue v) {
    _c.value = TextEditingValue(
        text: v.text,
        selection: TextSelection(baseOffset: v.start, extentOffset: v.end));
    _focus.requestFocus();
  }

  void _pick(_Option o) {
    final t = _trigger;
    if (t == null) return;
    _set(applySuggestion(_c.text, t, _c.selection.start, o.insert));
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _saveTimer?.cancel();
    _c.removeListener(_changed);
    _save();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GsSegmented(
          options: const ['Write', 'Preview'],
          selectedIndex: _preview ? 1 : 0,
          onChanged: (i) {
            FocusScope.of(context).unfocus();
            setState(() => _preview = i == 1);
          },
        ),
        const SizedBox(height: Gs.s),
        if (_preview)
          Container(
            constraints: const BoxConstraints(minHeight: 160),
            padding: const EdgeInsets.all(Gs.m),
            decoration: BoxDecoration(
              color: g.surface,
              borderRadius: BorderRadius.circular(Gs.radius),
            ),
            child: _c.text.trim().isEmpty
                ? Text('Nothing to preview', style: g.caption)
                : MarkdownBody(
                    data: replaceEmoji(cleanGitHubMarkdown(_c.text))),
          )
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final (action, glyph, label) in _tools)
                Pressable(
                  label: label,
                  onTap: () => _set(applyMarkdown(
                      _c.text, _c.selection.start, _c.selection.end, action)),
                  child: Container(
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: Gs.s),
                    child: Text(glyph,
                        style: g.heading.copyWith(
                            fontStyle: action == MdAction.italic
                                ? FontStyle.italic
                                : null)),
                  ),
                ),
            ]),
          ),
          if (_options.isNotEmpty)
            GsGroup(children: [
              for (final o in _options)
                Pressable(
                  onTap: () => _pick(o),
                  child: Padding(
                    padding: const EdgeInsets.all(Gs.m),
                    child: Text(o.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: g.body),
                  ),
                ),
            ]),
          const SizedBox(height: Gs.s),
          Container(
            padding: const EdgeInsets.all(Gs.m),
            decoration: BoxDecoration(
              color: g.sunken,
              borderRadius: BorderRadius.circular(Gs.radius),
            ),
            child: TextField(
              controller: _c,
              focusNode: _focus,
              minLines: 6,
              maxLines: 14,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              style: g.body,
              cursorColor: Gs.accent,
              decoration: InputDecoration.collapsed(
                  hintText: widget.hint, hintStyle: g.caption),
            ),
          ),
        ],
      ],
    );
  }
}
