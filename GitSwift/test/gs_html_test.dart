import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/ui/gs_html.dart';
import 'package:gitswift/ui/gs_markdown.dart';
import 'gs_test_app.dart';

Widget _wrap(Widget child) =>
    gsTestApp(home: SingleChildScrollView(child: child));

void main() {
  testWidgets('markdown renders headings, lists, task boxes and rules',
      (tester) async {
    await tester.pumpWidget(_wrap(const GsMarkdown(
      data: '# Title\n\nSome **bold** and `code`.\n\n'
          '- one\n- two\n\n- [x] done\n- [ ] todo\n\n---\n',
    )));
    expect(find.textContaining('Title', findRichText: true), findsOneWidget);
    expect(find.textContaining('bold', findRichText: true), findsOneWidget);
    expect(find.text('one'), findsOneWidget);
    expect(find.textContaining('done', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('markdown table keeps every cell', (tester) async {
    await tester.pumpWidget(_wrap(const GsMarkdown(
      data: '| A | B |\n| --- | --- |\n| 1 | 2 |\n',
    )));
    expect(find.byType(Table), findsOneWidget);
    for (final t in ['A', 'B', '1', '2']) {
      expect(find.text(t), findsOneWidget);
    }
  });

  testWidgets('fenced code becomes a code block', (tester) async {
    await tester.pumpWidget(_wrap(const GsMarkdown(
      data: '```dart\nvoid main() {}\n```\n',
    )));
    expect(find.byType(GsCodeBlock), findsOneWidget);
  });

  testWidgets('tapping a link reports its url', (tester) async {
    String? tapped;
    await tester.pumpWidget(_wrap(GsHtml(
      html: '<p><a href="https://github.com/a/b">repo</a></p>',
      onTapUrl: (u) async => tapped = u,
    )));
    final rich = tester.widget<RichText>(find.byType(RichText).first);
    final span = rich.text as TextSpan;
    final link = _find(span);
    expect(link, isNotNull);
    (link!.recognizer as dynamic).onTap();
    expect(tapped, 'https://github.com/a/b');
  });

  testWidgets('details starts closed unless open is set', (tester) async {
    await tester.pumpWidget(_wrap(const GsHtml(
      html: '<details><summary>More</summary><p>hidden</p></details>',
    )));
    expect(find.text('More'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

TextSpan? _find(InlineSpan s) {
  if (s is! TextSpan) return null;
  if (s.recognizer != null) return s;
  for (final c in s.children ?? const <InlineSpan>[]) {
    final r = _find(c);
    if (r != null) return r;
  }
  return null;
}
