import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'gs_test_app.dart';
import 'package:gitswift/ui/surface.dart';
import 'package:gitswift/ui/controls.dart';
import 'package:gitswift/ui/icons.dart';

Widget _wrap(Widget child) =>
    gsTestApp(home: GsPage(body: Center(child: child)));

void main() {
  testWidgets('every glyph paints in duotone and single colour',
      (tester) async {
    await tester.pumpWidget(_wrap(Wrap(children: [
      for (final g in GsGlyph.values) GsIcon(g),
      for (final g in GsGlyph.values) GsIcon(g, color: const Color(0xFF9E9E9E)),
    ])));
    expect(tester.takeException(), isNull);
    expect(find.byType(GsIcon), findsNWidgets(GsGlyph.values.length * 2));
  });

  testWidgets('GsToggle flips its value on tap', (tester) async {
    var value = false;
    await tester.pumpWidget(_wrap(StatefulBuilder(
      builder: (context, setState) => GsToggle(
        value: value,
        onChanged: (v) => setState(() => value = v),
      ),
    )));
    await tester.tap(find.byType(GsToggle));
    await tester.pumpAndSettle();
    expect(value, isTrue);
  });

  testWidgets('GsSegmented reports the tapped index', (tester) async {
    var index = 0;
    await tester.pumpWidget(_wrap(StatefulBuilder(
      builder: (context, setState) => SizedBox(
        width: 320,
        child: GsSegmented(
          options: const ['All', 'PRs', 'Issues', 'Stars'],
          selectedIndex: index,
          onChanged: (i) => setState(() => index = i),
        ),
      ),
    )));
    await tester.tap(find.text('Issues'));
    await tester.pumpAndSettle();
    expect(index, 2);
  });

  testWidgets('GsSlider snaps to divisions', (tester) async {
    double value = 0;
    await tester.pumpWidget(_wrap(StatefulBuilder(
      builder: (context, setState) => SizedBox(
        width: 300,
        child: GsSlider(
          value: value,
          min: 0,
          max: 60,
          divisions: 4,
          onChanged: (v) => setState(() => value = v),
        ),
      ),
    )));
    await tester.tap(find.byType(GsSlider));
    await tester.pumpAndSettle();
    expect(value, 30);
  });
}
