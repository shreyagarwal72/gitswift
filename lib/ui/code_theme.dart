import 'package:flutter/widgets.dart';
import '../theme/app_theme.dart';

/// Orange-based syntax colours for light, dark and AMOLED. Every text colour
/// is at least 4.5:1 on every background here (see code_theme_test.dart).
class CodeColors {
  final Color plain, keyword, string, number, comment, type;
  final Color background, picked, addBg, delBg, addWord, delWord, addSign, delSign;

  const CodeColors._({
    required this.plain,
    required this.keyword,
    required this.string,
    required this.number,
    required this.comment,
    required this.type,
    required this.background,
    required this.picked,
    required this.addBg,
    required this.delBg,
    required this.addWord,
    required this.delWord,
    required this.addSign,
    required this.delSign,
  });

  static const light = CodeColors._(
    plain: Color(0xFF1F1A17),
    keyword: Color(0xFF9A3412),
    string: Color(0xFF713F12),
    number: Color(0xFF92400E),
    comment: Color(0xFF5F554E),
    type: Color(0xFF7C2D12),
    background: Color(0xFFF5F3F1),
    picked: Color(0xFFE7E2DE),
    addBg: Color(0xFFDCFCE7),
    delBg: Color(0xFFFEE4E2),
    addWord: Color(0xFFBBF7D0),
    delWord: Color(0xFFFECDCA),
    addSign: Color(0xFF116329),
    delSign: Color(0xFFA5170F),
  );

  static const dark = CodeColors._(
    plain: Color(0xFFF7F5F3),
    keyword: Color(0xFFFF9A52),
    string: Color(0xFFFFC98A),
    number: Color(0xFFFFB35C),
    comment: Color(0xFFB8AAA0),
    type: Color(0xFFFFDDB5),
    background: Color(0xFF1E1E1E),
    picked: Color(0xFF38332F),
    addBg: Color(0xFF102A19),
    delBg: Color(0xFF35171A),
    addWord: Color(0xFF17462A),
    delWord: Color(0xFF5C2024),
    addSign: Color(0xFF6EE7A0),
    delSign: Color(0xFFFFB0AA),
  );

  static const amoled = CodeColors._(
    plain: Color(0xFFF7F5F3),
    keyword: Color(0xFFFF9A52),
    string: Color(0xFFFFC98A),
    number: Color(0xFFFFB35C),
    comment: Color(0xFFB0A298),
    type: Color(0xFFFFDDB5),
    background: Color(0xFF0D0D0D),
    picked: Color(0xFF26221F),
    addBg: Color(0xFF08200F),
    delBg: Color(0xFF280D10),
    addWord: Color(0xFF113A20),
    delWord: Color(0xFF4F181C),
    addSign: Color(0xFF6EE7A0),
    delSign: Color(0xFFFFB0AA),
  );

  static CodeColors of(BuildContext context) =>
      MediaQuery.platformBrightnessOf(context) == Brightness.light
          ? light
          : (AppTheme.amoled.value ? amoled : dark);
}

enum CodeKind { plain, keyword, string, number, comment, type }

typedef CodeToken = ({int start, int end, CodeKind kind});

enum CodeLanguage { plain, cLike, hash, markup, dashes }

CodeLanguage languageOf(String fileName) {
  final ext = fileName.split('.').last.toLowerCase();
  return switch (ext) {
    'txt' || 'md' || 'markdown' || 'text' || 'log' || 'csv' => CodeLanguage.plain,
    'py' || 'python' || 'sh' || 'bash' || 'shell' || 'yml' || 'yaml' ||
    'rb' || 'ruby' || 'toml' || 'properties' || 'dockerfile' =>
      CodeLanguage.hash,
    'html' || 'xml' || 'svg' || 'vue' => CodeLanguage.markup,
    'sql' || 'lua' || 'hs' => CodeLanguage.dashes,
    _ => CodeLanguage.cLike,
  };
}

const _keywords =
    'abstract|and|as|async|await|bool|break|case|catch|class|const|continue|'
    'def|default|do|double|elif|else|enum|export|extends|false|False|final|'
    'finally|fn|for|from|func|function|if|implements|import|in|int|interface|'
    'is|let|match|mod|new|nil|None|not|null|or|override|package|private|'
    'protected|public|pub|return|static|struct|super|switch|this|throw|trait|'
    'true|True|try|type|typedef|use|val|var|void|when|while|with|yield|'
    'SELECT|FROM|WHERE|select|where';

/// Tokens for each line. Block comments carry over to the next line.
List<List<CodeToken>> tokenize(List<String> lines, CodeLanguage language) {
  if (language == CodeLanguage.plain) {
    return [for (final _ in lines) const <CodeToken>[]];
  }
  final (String? open, String close, String? single) = switch (language) {
    CodeLanguage.cLike => ('/*', '*/', '//'),
    CodeLanguage.markup => ('<!--', '-->', null),
    CodeLanguage.hash => (null, '', '#'),
    _ => (null, '', '--'),
  };
  final pattern = RegExp([
    if (open != null) '(${RegExp.escape(open)})' else r'((?!))',
    if (single != null) '(${RegExp.escape(single)}.*)' else r'((?!))',
    r'''("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|`[^`]*`)''',
    r'\b(\d[\w.]*)',
    '\\b($_keywords)\\b',
    r'\b([A-Z]\w*)',
    // Consumes other words so digits inside them are not coloured.
    r'\w+',
  ].join('|'));

  var inBlock = false;
  return [
    for (final line in lines)
      () {
        final out = <CodeToken>[];
        var at = 0;
        while (at < line.length) {
          if (inBlock) {
            final end = line.indexOf(close, at);
            final stop = end < 0 ? line.length : end + close.length;
            out.add((start: at, end: stop, kind: CodeKind.comment));
            inBlock = end < 0;
            at = stop;
            continue;
          }
          Match? m;
          for (final found in pattern.allMatches(line, at)) {
            m = found;
            break;
          }
          if (m == null) break;
          if (m[1] != null) {
            inBlock = true;
            out.add((start: m.start, end: m.end, kind: CodeKind.comment));
          } else {
            final kind = m[2] != null
                ? CodeKind.comment
                : m[3] != null
                    ? CodeKind.string
                    : m[4] != null
                        ? CodeKind.number
                        : m[5] != null
                            ? CodeKind.keyword
                            : m[6] != null
                                ? CodeKind.type
                                : null;
            if (kind != null) {
              out.add((start: m.start, end: m.end, kind: kind));
            }
          }
          at = m.end;
        }
        return out;
      }(),
  ];
}

/// Coloured span for [line]. [parts] are its wrapped pieces, joined by line
/// breaks. [marks] are ranges that get the [markColor] background.
TextSpan codeSpan(String line, List<CodeToken> tokens, CodeColors colors,
    [List<String>? parts, List<(int, int)> marks = const [], Color? markColor]) {
  Color color(CodeKind k) => switch (k) {
        CodeKind.plain => colors.plain,
        CodeKind.keyword => colors.keyword,
        CodeKind.string => colors.string,
        CodeKind.number => colors.number,
        CodeKind.comment => colors.comment,
        CodeKind.type => colors.type,
      };
  final cuts = <int>{0, line.length};
  for (final t in tokens) {
    cuts..add(t.start)..add(t.end);
  }
  for (final m in marks) {
    cuts..add(m.$1)..add(m.$2);
  }
  final breaks = <int>{};
  var total = 0;
  for (final p in parts ?? const <String>[]) {
    total += p.length;
    if (total < line.length) breaks.add(total);
  }
  cuts.addAll(breaks);
  final points = cuts.where((c) => c <= line.length).toList()..sort();
  return TextSpan(children: [
    for (var i = 0; i + 1 < points.length; i++) ...[
      if (breaks.contains(points[i])) const TextSpan(text: '\n'),
      TextSpan(
        text: line.substring(points[i], points[i + 1]),
        style: TextStyle(
          color: color(tokens
              .where((t) => t.start <= points[i] && t.end > points[i])
              .map((t) => t.kind)
              .firstWhere((_) => true, orElse: () => CodeKind.plain)),
          backgroundColor:
              marks.any((m) => m.$1 <= points[i] && m.$2 > points[i])
                  ? markColor
                  : null,
        ),
      ),
    ],
  ]);
}

/// One line of a unified diff, including its leading sign.
class DiffText extends StatelessWidget {
  final String text;
  final String path;
  final TextStyle style;
  final bool tint;
  final List<(int, int)> marks;
  const DiffText(this.text, this.path,
      {super.key,
      required this.style,
      this.tint = true,
      this.marks = const []});

  @override
  Widget build(BuildContext context) {
    final c = CodeColors.of(context);
    if (text.startsWith('@@')) {
      return Text(text, style: style.copyWith(color: c.comment));
    }
    final add = text.startsWith('+'), del = text.startsWith('-');
    final signed = add || del || text.startsWith(' ');
    final body = signed ? text.substring(1) : text;
    final line = Text.rich(
      TextSpan(children: [
        if (signed)
          TextSpan(
              text: text[0],
              style: TextStyle(
                  color: add ? c.addSign : (del ? c.delSign : c.plain),
                  fontWeight: FontWeight.w700)),
        codeSpan(
            body,
            tokenize([body], languageOf(path)).first,
            c,
            null,
            [for (final m in marks) (m.$1 - 1, m.$2 - 1)],
            add ? c.addWord : c.delWord),
      ]),
      style: style.copyWith(color: c.plain),
    );
    if (!tint || (!add && !del)) return line;
    return ColoredBox(color: add ? c.addBg : c.delBg, child: line);
  }
}
