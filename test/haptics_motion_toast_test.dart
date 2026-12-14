import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'gs_test_app.dart';
import 'package:gitswift/ui/surface.dart';
import 'package:gitswift/services/device_prefs.dart';
import 'package:gitswift/ui/components.dart';
import 'package:gitswift/ui/octo_state.dart';
import 'package:gitswift/ui/shell.dart';
import 'package:gitswift/widgets/settings_extras.dart';

Widget _app(Widget child, {bool still = false}) => gsTestApp(
      builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: c!),
      home: GsPage(body: Center(child: child)),
    );

void main() {
  final calls = <MethodCall>[];

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    haptics.value = true;
    calls.clear();
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call);
      return null;
    });
  });

  testWidgets('Haptics is on by default, saved, and silences the buzz',
      (tester) async {
    await loadReduceMotion();
    expect(haptics.value, isTrue);
    await tester.pumpWidget(_app(const HapticsToggle()));
    successBuzz();
    expect(calls, hasLength(1));

    await tester.tap(find.text('Haptics'));
    await tester.pumpAndSettle();
    expect(haptics.value, isFalse);
    calls.clear();
    successBuzz();
    expect(calls, isEmpty);

    haptics.value = true;
    await loadReduceMotion();
    expect(haptics.value, isFalse);
  });

  test('Haptics off silences tap vibrations too', () {
    haptics.value = false;
    buzz(HapticFeedback.selectionClick);
    expect(calls, isEmpty);
  });

  testWidgets('loader stays still with reduced motion', (tester) async {
    await tester.pumpWidget(_app(const GsSpinner(), still: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final (message, error, mood) in [
    ('Starred repository', false, OctoMood.cheering),
    ('The clipboard is empty.', false, OctoMood.calm),
    ('Could not save', true, OctoMood.broken),
  ]) {
    testWidgets('toast shows the $mood octopus without vibrating',
        (tester) async {
      await tester.pumpWidget(_app(
          Builder(
              builder: (context) => GestureDetector(
                  onTap: () => showGsToast(context, message, error: error),
                  child: const Text('Go'))),
          still: true));
      await tester.tap(find.text('Go'));
      await tester.pump();
      expect(find.text(message), findsOneWidget);
      expect(tester.widget<GsOctoState>(find.byType(GsOctoState)).mood, mood);
      expect(calls, isEmpty);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text(message), findsNothing);
    });
  }
}
