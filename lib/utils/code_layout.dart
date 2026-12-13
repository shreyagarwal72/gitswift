/// Width of [line] in monospace columns. Wide characters such as CJK and
/// emoji count as two.
int columnsOf(String line) {
  var n = 0;
  for (final rune in line.runes) {
    n += rune >= 0x1100 ? 2 : 1;
  }
  return n;
}

/// Cuts [line] into pieces of at most [columns] columns.
List<String> wrapLine(String line, int columns) {
  if (columns < 2 || columnsOf(line) <= columns) return [line];
  final parts = <String>[];
  var part = StringBuffer();
  var used = 0;
  for (final rune in line.runes) {
    final w = rune >= 0x1100 ? 2 : 1;
    if (used + w > columns) {
      parts.add(part.toString());
      part = StringBuffer();
      used = 0;
    }
    part.writeCharCode(rune);
    used += w;
  }
  parts.add(part.toString());
  return parts;
}
