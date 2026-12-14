import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'gs_test_app.dart';
import 'package:gitswift/ui/surface.dart';
import 'package:gitswift/utils/code_layout.dart';
import 'package:gitswift/utils/time_ago.dart';
import 'package:gitswift/widgets/code_view.dart';
import 'package:gitswift/widgets/paged_list.dart';

void main() {
  test('wrapLine cuts by columns and keeps every character', () {
    expect(wrapLine('abcdefg', 3), ['abc', 'def', 'g']);
    expect(wrapLine('', 3), ['']);
    expect(wrapLine('日本語', 4), ['日本', '語']);
  });

  test('timeAgo', () {
    final now = DateTime.utc(2026, 1, 31);
    expect(timeAgo('2026-01-30T00:00:00Z', now: now), '1d ago');
    expect(timeAgo(null), '');
  });

  testWidgets('CodeView builds only the lines on screen and finds text',
      (tester) async {
    await tester.pumpWidget(gsTestApp(
      home: GsPage(
        body: CodeView(
          lines: [for (var i = 0; i < 5000; i++) 'line $i'],
          picked: (_) => false,
          onPickLine: (_) {},
        ),
      ),
    ));
    expect(find.text('line 0'), findsOneWidget);
    expect(find.text('line 4999'), findsNothing);
    await tester.enterText(find.byType(EditableText), 'line 4999');
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 lines'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PagedList loads the next page on request', (tester) async {
    await tester.pumpWidget(gsTestApp(
      home: GsPage(
        body: PagedList<int>(
          pageSize: 2,
          fetch: (page, _) async => page == 1 ? [1, 2] : [3],
          itemBuilder: (_, n) => Text('item $n'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('item 3'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
  });
}
