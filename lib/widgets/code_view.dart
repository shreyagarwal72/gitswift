import '../ui/code_theme.dart';
import '../theme/app_theme.dart';
import 'package:flutter/widgets.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';
import '../utils/code_layout.dart';
import '../utils/find_lines.dart';

/// Read-only code with line numbers, search, word wrap and text size.
/// Only the lines on screen are built, so large files stay smooth.
class CodeView extends StatefulWidget {
  final List<String> lines;
  final bool Function(int line) picked;
  final ValueChanged<int> onPickLine;

  /// File name, used to pick the syntax rules.
  final String fileName;

  const CodeView({
    super.key,
    required this.lines,
    required this.picked,
    required this.onPickLine,
    this.fileName = '',
  });

  @override
  State<CodeView> createState() => _CodeViewState();
}

class _CodeViewState extends State<CodeView> {
  final _scroll = ScrollController();
  bool _wrap = false;
  double _size = Gs.fsSub;
  List<int> _matches = const [];
  int _match = 0;

  late final List<String> _shown = [
    for (final line in widget.lines) line.replaceAll('\t', '    ')
  ];
  late final int _longest =
      _shown.fold(0, (w, line) => columnsOf(line) > w ? columnsOf(line) : w);

  late final List<List<CodeToken>> _tokens =
      tokenize(_shown, languageOf(widget.fileName));

  /// Filled during build; used to jump to a match.
  List<double> _offsets = const [];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _search(String query) {
    setState(() {
      _matches = findLines(widget.lines, query);
      _match = 0;
    });
    _jump();
  }

  void _step(int by) {
    if (_matches.isEmpty) return;
    setState(() => _match = (_match + by) % _matches.length);
    _jump();
  }

  void _jump() {
    if (_matches.isEmpty || !_scroll.hasClients) return;
    final line = _matches[_match];
    if (line >= _offsets.length) return;
    _scroll.jumpTo(
        (_offsets[line] - 80).clamp(0.0, _scroll.position.maxScrollExtent));
  }

  Widget _button(String text, String label, VoidCallback onTap,
      {bool on = false}) {
    final g = Gs.of(context);
    return Pressable(
      label: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: Gs.s),
        decoration: BoxDecoration(
          color: on ? Gs.accent : g.sunken,
          borderRadius: BorderRadius.circular(Gs.pill),
        ),
        child: Text(text,
            style: g.caption.copyWith(color: on ? Gs.onAccent : g.text)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final code = CodeColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final style = g.code.copyWith(fontSize: _size, height: 1.5);
    final strut = StrutStyle(
        fontSize: _size,
        height: 1.5,
        fontFamily: AppTheme.monoFont,
        forceStrutHeight: true);
    final painter = TextPainter(
      text: TextSpan(text: '0' * 100, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final char = painter.width / 100;
    painter.dispose();
    final row = scaler.scale(_size) * 1.5;
    final gutter = char * ('${_shown.length}'.length + 1) + Gs.s;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gs.m, 0, Gs.m, Gs.s),
          child: Row(
            children: [
              Expanded(
                child: GsSearchField(hint: 'Find in file', onChanged: _search),
              ),
              const SizedBox(width: Gs.s),
              _button('A-', 'Smaller text',
                  () => setState(() => _size = (_size - 1).clamp(10.0, 22.0))),
              const SizedBox(width: 4),
              _button('A+', 'Bigger text',
                  () => setState(() => _size = (_size + 1).clamp(10.0, 22.0))),
              const SizedBox(width: 4),
              _button('Wrap', 'Word wrap', () => setState(() => _wrap = !_wrap),
                  on: _wrap),
            ],
          ),
        ),
        if (_matches.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GsIconButton(GsGlyph.arrowUp,
                  label: 'Previous match', onTap: () => _step(-1)),
              Text('${_match + 1} of ${_matches.length} lines',
                  style: g.caption),
              GsIconButton(GsGlyph.chevronDown,
                  label: 'Next match', onTap: () => _step(1)),
            ],
          ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final columns =
                ((box.maxWidth - gutter - Gs.l * 2) / char).floor() - 1;
            final rows = [
              for (final line in _shown)
                _wrap ? wrapLine(line, columns) : [line]
            ];
            var top = Gs.m;
            _offsets = [
              for (final parts in rows) (top += parts.length * row) - parts.length * row
            ];
            final full = gutter + char * (_longest + 2) + Gs.l * 2;
            final width =
                _wrap || full < box.maxWidth ? box.maxWidth : full;
            final found = _matches.isEmpty ? -1 : _matches[_match];
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                height: box.maxHeight,
                child: ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(
                      horizontal: Gs.l, vertical: Gs.m),
                  itemCount: rows.length,
                  itemExtentBuilder: (i, _) =>
                      i < rows.length ? rows[i].length * row : null,
                  itemBuilder: (context, i) => Container(
                    color: i == found
                        ? Gs.accent.withValues(alpha: 0.18)
                        : null,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onPickLine(i + 1),
                          child: Container(
                            width: gutter,
                            color: widget.picked(i + 1)
                                ? Gs.accent.withValues(alpha: 0.25)
                                : null,
                            child: Text('${i + 1}',
                                maxLines: 1,
                                strutStyle: strut,
                                style: style.copyWith(color: g.muted)),
                          ),
                        ),
                        Expanded(
                          child: Text.rich(
                              codeSpan(_shown[i], _tokens[i], code, rows[i]),
                              softWrap: false,
                              strutStyle: strut,
                              style: style),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
