/// One line of a unified diff patch as GitHub returns it.
class DiffLine {
  final String text;

  /// Line number to comment on; null for hunk headers and markers.
  final int? line;

  /// 'LEFT' for removed lines, otherwise 'RIGHT'.
  final String side;

  const DiffLine(this.text, this.line, this.side);
}

List<DiffLine> parsePatch(String patch) {
  final hunk = RegExp(r'^@@ -(\d+)(?:,\d+)? \+(\d+)');
  var oldLine = 0, newLine = 0;
  final lines = patch.split('\n');
  if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
  return [
    for (final text in lines)
      () {
        final m = hunk.firstMatch(text);
        if (m != null) {
          oldLine = int.parse(m[1]!);
          newLine = int.parse(m[2]!);
          return DiffLine(text, null, 'RIGHT');
        }
        if (text.startsWith('\\')) return DiffLine(text, null, 'RIGHT');
        if (text.startsWith('-')) return DiffLine(text, oldLine++, 'LEFT');
        if (!text.startsWith('+')) oldLine++;
        return DiffLine(text, newLine++, 'RIGHT');
      }()
  ];
}
