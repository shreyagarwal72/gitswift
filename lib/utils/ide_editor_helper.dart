/// Result of a find-and-replace operation inside the IDE editor.
class ReplaceResult {
  final String text;
  final int count;

  const ReplaceResult({required this.text, required this.count});
}

/// Counts the number of lines in [text] (minimum 1).
int countLines(String text) {
  if (text.isEmpty) return 1;
  return '\n'.allMatches(text).length + 1;
}

/// Generates formatted line number labels (`1`..`n`) for a gutter.
List<String> lineNumberLabels(String text) {
  final n = countLines(text);
  return [for (var i = 1; i <= n; i++) '$i'];
}

/// Replaces occurrences of [query] with [replacement] in [text].
ReplaceResult findAndReplace(
  String text,
  String query,
  String replacement, {
  bool caseSensitive = false,
}) {
  if (query.isEmpty) return ReplaceResult(text: text, count: 0);
  final pattern = RegExp(
    RegExp.escape(query),
    caseSensitive: caseSensitive,
  );
  final matches = pattern.allMatches(text).length;
  if (matches == 0) return ReplaceResult(text: text, count: 0);
  return ReplaceResult(
    text: text.replaceAll(pattern, replacement),
    count: matches,
  );
}

/// Computes the suggested indentation string for a new line after [currentLine].
String nextLineIndent(String currentLine, {int tabSpaces = 2}) {
  final leading = RegExp(r'^[ \t]*').stringMatch(currentLine) ?? '';
  final trimmed = currentLine.trimRight();
  if (trimmed.isEmpty) return leading;
  final last = trimmed[trimmed.length - 1];
  if (last == '{' || last == '(' || last == '[' || last == ':') {
    return '$leading${' ' * tabSpaces}';
  }
  return leading;
}

/// Checks whether `()`, `[]`, and `{}` brackets are balanced in [text].
bool areBracketsBalanced(String text) {
  final stack = <String>[];
  const pairs = {')': '(', ']': '[', '}': '{'};
  for (final ch in text.split('')) {
    if (ch == '(' || ch == '[' || ch == '{') {
      stack.add(ch);
    } else if (pairs.containsKey(ch)) {
      if (stack.isEmpty || stack.removeLast() != pairs[ch]) return false;
    }
  }
  return stack.isEmpty;
}

/// Builds a compact unified-style line diff preview between [before] and [after].
List<String> buildSimpleDiff(String before, String after) {
  final a = before.split('\n');
  final b = after.split('\n');
  final maxLen = a.length > b.length ? a.length : b.length;
  final out = <String>[];
  for (var i = 0; i < maxLen; i++) {
    final oldLine = i < a.length ? a[i] : null;
    final newLine = i < b.length ? b[i] : null;
    if (oldLine == newLine) {
      if (oldLine != null) out.add('  $oldLine');
    } else {
      if (oldLine != null) out.add('- $oldLine');
      if (newLine != null) out.add('+ $newLine');
    }
  }
  return out;
}
