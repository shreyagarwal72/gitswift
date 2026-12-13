/// Pure text editing and autocomplete logic behind the markdown editor.
library;

enum MdAction { bold, italic, code, codeBlock, link, quote, bullet, numbered, task }

typedef MdValue = ({String text, int start, int end});

/// Applies a toolbar [action] to the selection [start]..[end] of [text].
MdValue applyMarkdown(String text, int start, int end, MdAction action) {
  if (start < 0 || end < 0) start = end = text.length;
  if (start > end) (start, end) = (end, start);
  final sel = text.substring(start, end);

  MdValue wrap(String before, String after, String placeholder) {
    final body = sel.isEmpty ? placeholder : sel;
    final next = text.replaceRange(start, end, '$before$body$after');
    final from = start + before.length;
    return (text: next, start: from, end: from + body.length);
  }

  /// Prefixes every line the selection touches.
  MdValue lines(String Function(int i) prefix) {
    final from = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
    // A selection ending right after a newline does not include the next line.
    final last = end > start && text[end - 1] == '\n' ? end - 1 : end;
    var to = text.indexOf('\n', last);
    if (to < 0) to = text.length;
    final block = text.substring(from, to).split('\n');
    final out = [
      for (var i = 0; i < block.length; i++) '${prefix(i)}${block[i]}'
    ].join('\n');
    final next = text.replaceRange(from, to, out);
    final caret = from + out.length;
    return start == end
        ? (text: next, start: caret, end: caret)
        : (text: next, start: from, end: caret);
  }

  switch (action) {
    case MdAction.bold:
      return wrap('**', '**', 'bold');
    case MdAction.italic:
      return wrap('_', '_', 'italic');
    case MdAction.code:
      return wrap('`', '`', 'code');
    case MdAction.codeBlock:
      final lead = start == 0 || text[start - 1] == '\n' ? '' : '\n';
      final tail = end == text.length || text[end] == '\n' ? '' : '\n';
      return wrap('$lead```\n', '\n```$tail', 'code');
    case MdAction.link:
      final label = sel.isEmpty ? 'text' : sel;
      final next = text.replaceRange(start, end, '[$label](url)');
      final url = start + label.length + 3;
      return (text: next, start: url, end: url + 3);
    case MdAction.quote:
      return lines((_) => '> ');
    case MdAction.bullet:
      return lines((_) => '- ');
    case MdAction.numbered:
      return lines((i) => '${i + 1}. ');
    case MdAction.task:
      return lines((_) => '- [ ] ');
  }
}

/// An unfinished `@name`, `#issue` or `:emoji` before the cursor.
typedef MdTrigger = ({String kind, String query, int start});

final _trigger = RegExp(
    r'(?:^|[\s(\[{>])(?:(@)([A-Za-z0-9-]{0,39})|(#)([\w-]{0,50})|(:)([a-z0-9_+-]{2,30}))$');

MdTrigger? findTrigger(String text, int cursor) {
  if (cursor <= 0 || cursor > text.length) return null;
  final head = text.substring(0, cursor);
  // Nothing is suggested inside code.
  if ('```'.allMatches(head).length.isOdd) return null;
  final line = head.substring(head.lastIndexOf('\n') + 1);
  if ('`'.allMatches(line.replaceAll('```', '')).length.isOdd) return null;
  final m = _trigger.firstMatch(line);
  if (m == null) return null;
  final kind = m.group(1) ?? m.group(3) ?? m.group(5)!;
  final query = m.group(2) ?? m.group(4) ?? m.group(6)!;
  return (kind: kind, query: query, start: cursor - query.length - 1);
}

/// Replaces the trigger with [insert] followed by one space.
MdValue applySuggestion(
    String text, MdTrigger trigger, int cursor, String insert) {
  final space = cursor < text.length && text[cursor] == ' ' ? '' : ' ';
  final next = text.replaceRange(trigger.start, cursor, '$insert$space');
  final at = trigger.start + insert.length + 1;
  return (text: next, start: at, end: at);
}

/// Prefix matches first, then substring matches, without duplicates.
List<String> mentionMatches(Iterable<String> logins, String query,
    {int limit = 5}) {
  final q = query.toLowerCase();
  final all = <String, String>{
    for (final l in logins)
      if (l.isNotEmpty) l.toLowerCase(): l
  };
  return [
    for (final e in all.entries)
      if (e.key.startsWith(q)) e.value,
    for (final e in all.entries)
      if (!e.key.startsWith(q) && e.key.contains(q)) e.value,
  ].take(limit).toList();
}
