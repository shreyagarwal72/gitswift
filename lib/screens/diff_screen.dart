import 'package:flutter/material.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/diff_parser.dart';
import '../utils/word_diff.dart';

typedef _DiffRow = ({List<Piece>? left, List<Piece>? right, String? header});

/// Pairs each run of removed lines with the added lines that follow it.
List<_DiffRow> _rows(String patch) {
  final out = <_DiffRow>[];
  final removed = <String>[], added = <String>[];
  void flush() {
    final n = removed.length > added.length ? removed.length : added.length;
    for (var i = 0; i < n; i++) {
      if (i < removed.length && i < added.length) {
        final d = wordDiff(removed[i], added[i]);
        out.add((left: d.$1, right: d.$2, header: null));
      } else if (i < removed.length) {
        out.add((
          left: [(text: removed[i], changed: true)],
          right: null,
          header: null
        ));
      } else {
        out.add((
          left: null,
          right: [(text: added[i], changed: true)],
          header: null
        ));
      }
    }
    removed.clear();
    added.clear();
  }

  for (final l in parsePatch(patch)) {
    if (l.text.startsWith('@@')) {
      flush();
      out.add((left: null, right: null, header: l.text));
    } else if (l.text.startsWith('-')) {
      removed.add(l.text.substring(1));
    } else if (l.text.startsWith('+')) {
      added.add(l.text.substring(1));
    } else if (!l.text.startsWith('\\')) {
      flush();
      final same = [
        (text: l.text.isEmpty ? '' : l.text.substring(1), changed: false)
      ];
      out.add((left: same, right: same, header: null));
    }
  }
  flush();
  return out;
}

/// One file at a time; two columns in landscape.
class DiffScreen extends StatefulWidget {
  final List<Map<String, dynamic>> files;
  final int initial;
  const DiffScreen({super.key, required this.files, this.initial = 0});

  @override
  State<DiffScreen> createState() => _DiffScreenState();
}

class _DiffScreenState extends State<DiffScreen> {
  late int _index = widget.initial;

  Widget _line(Gs g, List<Piece>? pieces, Color color, String sign) {
    if (pieces == null) return const SizedBox.shrink();
    final changed = pieces.any((p) => p.changed);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: changed ? sign : ' '),
        for (final p in pieces)
          TextSpan(
              text: p.text,
              style: p.changed
                  ? TextStyle(backgroundColor: color.withValues(alpha: 0.3))
                  : null),
      ]),
      style: g.code.copyWith(fontSize: 11.5, color: changed ? color : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final wide =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final file = widget.files[_index];
    final rows = _rows((file['patch'] ?? '').toString());
    const green = Color(0xFF22C55E);
    return GsScaffold(
      title: '${_index + 1} of ${widget.files.length}',
      actions: [
        GsIconButton(GsGlyph.back, label: 'Previous file', onTap: () {
          if (_index > 0) setState(() => _index--);
        }),
        GsIconButton(GsGlyph.chevronDown, label: 'Next file', onTap: () {
          if (_index < widget.files.length - 1) setState(() => _index++);
        }),
      ],
      body: ListView(
        key: ValueKey(_index),
        padding: const EdgeInsets.all(Gs.m),
        children: [
          Text(file['filename'].toString(), style: g.heading),
          const SizedBox(height: Gs.s),
          if (rows.isEmpty)
            const GsState('No text diff for this file')
          else
            for (final r in rows)
              if (r.header != null)
                Text(r.header!, style: g.code.copyWith(color: g.muted))
              else if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _line(g, r.left, Gs.danger, '-')),
                  const SizedBox(width: Gs.s),
                  Expanded(child: _line(g, r.right, green, '+')),
                ])
              else if (identical(r.left, r.right))
                _line(g, r.left, g.muted, ' ')
              else ...[
                if (r.left != null) _line(g, r.left, Gs.danger, '-'),
                if (r.right != null) _line(g, r.right, green, '+'),
              ],
        ],
      ),
    );
  }
}
