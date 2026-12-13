import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/ui/floating_text.dart';

Widget _wrap(String text) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 200,
          child: FloatingText(text, style: const TextStyle(fontSize: 28)),
        ),
      ),
    );

void main() {
  testWidgets('a short name stays still', (tester) async {
    await tester.pumpWidget(_wrap('dev'));
    await tester.pumpAndSettle();
    expect(find.text('dev'), findsOneWidget);
  });

  testWidgets('a long name moves', (tester) async {
    const name = 'a-very-long-github-user-name';
    await tester.pumpWidget(_wrap(name));
    final start = tester.getTopLeft(find.text(name)).dx;
    await tester.pump(const Duration(milliseconds: 100));
    final total = tester.widget<Text>(find.text(name));
    expect(total.softWrap, isFalse);
    await tester.pump(const Duration(seconds: 15));
    expect(tester.getTopLeft(find.text(name)).dx, isNot(start));
    expect(tester.takeException(), isNull);
  });
}
