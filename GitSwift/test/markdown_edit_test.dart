import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/emoji_map.dart';
import 'package:gitswift/utils/markdown_edit.dart';

void main() {
  test('wrapping actions keep the selection on the content', () {
    final v = applyMarkdown('a word b', 2, 6, MdAction.bold);
    expect(v.text, 'a **word** b');
    expect(v.text.substring(v.start, v.end), 'word');
    expect(applyMarkdown('', -1, -1, MdAction.italic).text, '_italic_');
    final link = applyMarkdown('go', 0, 2, MdAction.link);
    expect(link.text, '[go](url)');
    expect(link.text.substring(link.start, link.end), 'url');
  });

  test('line actions prefix every selected line', () {
    expect(applyMarkdown('a\nb', 0, 3, MdAction.numbered).text, '1. a\n2. b');
    expect(applyMarkdown('a\nb', 0, 2, MdAction.quote).text, '> a\nb');
    expect(applyMarkdown('a\n', 2, 2, MdAction.task).text, 'a\n- [ ] ');
    expect(applyMarkdown('x', 1, 1, MdAction.codeBlock).text,
        'x\n```\ncode\n```');
  });

  test('triggers are found at word starts and never inside code', () {
    expect(findTrigger('hi @oct', 7)?.query, 'oct');
    expect(findTrigger('#12', 3)?.kind, '#');
    expect(findTrigger(':ro', 3)?.kind, ':');
    expect(findTrigger('me@mail', 7), isNull);
    expect(findTrigger('10:30', 5), isNull);
    expect(findTrigger('`@a', 3), isNull);
    expect(findTrigger('```\n@a', 6), isNull);
  });

  test('suggestions replace the trigger', () {
    final t = findTrigger('cc @oc now', 6)!;
    expect(applySuggestion('cc @oc now', t, 6, '@octocat').text,
        'cc @octocat now');
  });

  test('mentions prefer prefixes and emoji skips code', () {
    expect(mentionMatches(['bob', 'abby', 'Ab', 'ab'], 'b'),
        ['bob', 'abby', 'ab']);
    expect(replaceEmoji(':rocket: `:rocket:` :nope:'), '🚀 `:rocket:` :nope:');
  });
}
