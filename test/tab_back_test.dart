import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/ui/components.dart';
import 'package:gitswift/ui/tab_back.dart';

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

class _Counter extends StatefulWidget {
  const _Counter();
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => setState(() => count++),
        child: Text('Count $count'),
      );
}

class _Shell extends StatefulWidget {
  const _Shell();
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int index = 0;
  final progress = ValueNotifier<double>(0);

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: GsTabStack(
            index: index,
            progress: progress,
            onStart: () {},
            onHome: () => setState(() => index = 0),
            children: const [_Counter(), Text('Explore page')],
          ),
        ),
        GsDock(
          selected: index,
          backProgress: progress,
          onChanged: (i) => setState(() => index = i),
          onAdd: () {},
        ),
      ]);
}

Future<void> _openExplore(WidgetTester tester) async {
  await tester.pumpWidget(gsTestApp(home: const _Shell()));
  await tester.tap(find.text('Count 0'));
  await tester.pump();
  await tester.tap(find.bySemanticsLabel('Explore'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('committing goes Home and Home keeps its state', (tester) async {
    await _openExplore(tester);
    await _send(tester, 'startBackGesture', 0);
    await _send(tester, 'updateBackGestureProgress', 0.6);
    await tester.pump();
    expect(find.text('Count 1'), findsOneWidget);
    expect(find.text('Explore page'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _send(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(find.text('Count 1'), findsOneWidget);
    expect(find.text('Explore page'), findsNothing);
  });

  testWidgets('cancelling stays on the tab', (tester) async {
    await _openExplore(tester);
    await _send(tester, 'startBackGesture', 0);
    await _send(tester, 'updateBackGestureProgress', 0.6);
    await tester.pump();
    await _send(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(find.text('Explore page'), findsOneWidget);
    expect(find.text('Count 1'), findsNothing);
  });
}
