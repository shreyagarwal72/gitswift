import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'gs_test_app.dart';
import 'package:gitswift/ui/surface.dart';
import 'package:gitswift/ui/gs_markdown_editor.dart';

class _Store implements DraftStore {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String text) async {
    if (text.trim().isEmpty) {
      data.remove(key);
    } else {
      data[key] = text;
    }
  }
}

Widget _wrap(Widget child) =>
    gsTestApp(home: GsPage(body: SingleChildScrollView(child: child)));

void main() {
  testWidgets('toolbar formats and Preview renders markdown', (tester) async {
    final c = TextEditingController();
    await tester.pumpWidget(
        _wrap(GsMarkdownEditor(controller: c, drafts: _Store())));
    await tester.tap(find.text('B'));
    await tester.pump();
    expect(c.text, '**bold**');
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownBody), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets('mention and emoji suggestions insert on tap', (tester) async {
    final c = TextEditingController();
    await tester.pumpWidget(_wrap(GsMarkdownEditor(
        controller: c,
        drafts: _Store(),
        mentions: () async => ['octocat', 'hubot'])));
    await tester.enterText(find.byType(EditableText), '@oc');
    await tester.pumpAndSettle();
    expect(find.text('@hubot'), findsNothing);
    await tester.tap(find.text('@octocat'));
    await tester.pump();
    expect(c.text, '@octocat ');

    await tester.enterText(find.byType(EditableText), ':rock');
    await tester.pumpAndSettle();
    await tester.tap(find.text('🚀  :rocket:'));
    await tester.pump();
    expect(c.text, ':rocket: ');
  });

  testWidgets('issue search is debounced', (tester) async {
    final queries = <String>[];
    final c = TextEditingController();
    await tester.pumpWidget(_wrap(GsMarkdownEditor(
        controller: c,
        drafts: _Store(),
        searchIssues: (q) async {
          queries.add(q);
          return [(number: 7, title: 'Crash on start')];
        })));
    await tester.enterText(find.byType(EditableText), '#cr');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(EditableText), '#cra');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(queries, ['cra']);
    await tester.tap(find.text('#7  Crash on start'));
    await tester.pump();
    expect(c.text, '#7 ');
  });

  testWidgets('a draft survives leaving the editor', (tester) async {
    final store = _Store();
    Widget editor(TextEditingController c) => _wrap(
        GsMarkdownEditor(controller: c, draftKey: 'k', drafts: store));
    await tester.pumpWidget(editor(TextEditingController()));
    await tester.enterText(find.byType(EditableText), 'half written');
    await tester.pumpWidget(_wrap(const SizedBox()));
    expect(store.data['k'], 'half written');

    final again = TextEditingController();
    await tester.pumpWidget(editor(again));
    await tester.pump();
    expect(again.text, 'half written');
  });
}
