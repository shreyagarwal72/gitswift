import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'gs_test_app.dart';
import 'package:gitswift/ui/splash/splash_gate.dart';
import 'package:gitswift/ui/splash/splash_painter.dart';

void main() {
  Widget app(bool ready, VoidCallback onDone) => gsTestApp(
        home: SplashGate(
            ready: ready, onDone: onDone, child: const Text('home')),
      );

  final splash = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is SplashPainter);

  testWidgets('splash waits for the session, then leaves', (tester) async {
    var done = 0;
    await tester.pumpWidget(app(false, () => done++));
    await tester.pumpAndSettle();
    expect(splash, findsOneWidget);
    expect(done, 0);

    await tester.pumpWidget(app(true, () => done++));
    await tester.pumpAndSettle();
    expect(splash, findsNothing);
    expect(find.text('home'), findsOneWidget);
    expect(done, 1);
  });
}
