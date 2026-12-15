import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/ui/components.dart';

import 'gs_test_app.dart';

void main() {
  testWidgets('empty state fills the width but not the height', (tester) async {
    await tester.pumpWidget(gsTestApp(
      home: const Column(children: [
        Expanded(child: GsState('No gists found')),
      ]),
    ));
    final card = tester.getSize(find.byType(GsCard));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(card.width, screen.width);
    expect(card.height, lessThan(screen.height / 2));
  });
}
