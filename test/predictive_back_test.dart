import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/ui/shell.dart';

import 'gs_test_app.dart';

Future<void> _send(WidgetTester tester, String method, [double? progress]) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.backGesture.name,
      SystemChannels.backGesture.codec.encodeMethodCall(MethodCall(
        method,
        progress == null
            ? null
            : <String, Object>{
                'touchOffset': <double>[5, 300],
                'progress': progress,
                'swipeEdge': 0,
              },
      )),
      (_) {},
    );

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(gsTestApp(
    home: Builder(
      builder: (context) => GestureDetector(
        onTap: () =>
            Navigator.of(context).push(gsRoute<void>(const Text('Second'))),
        child: const Text('First'),
      ),
    ),
  ));
  await tester.tap(find.text('First'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('dragging shows the page below, committing pops', (tester) async {
    await _open(tester);
    await _send(tester, 'startBackGesture', 0);
    await _send(tester, 'updateBackGestureProgress', 0.5);
    await tester.pump();
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    await _send(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsNothing);
    expect(find.text('First'), findsOneWidget);
  });

  testWidgets('cancelling keeps the page', (tester) async {
    await _open(tester);
    await _send(tester, 'startBackGesture', 0);
    await _send(tester, 'updateBackGestureProgress', 0.5);
    await tester.pump();
    await _send(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('First'), findsNothing);
  });
}
