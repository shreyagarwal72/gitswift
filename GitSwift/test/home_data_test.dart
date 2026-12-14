import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/services/home_data.dart';

void main() {
  test('layout survives saving', () {
    final layout = const HomeLayout()
        .move(HomeSection.feed, -1)
        .togglePin('a/b')
        .copyWith(hidden: {HomeSection.shortcuts});
    final back = HomeLayout.decode(layout.encode());
    expect(back.order, layout.order);
    expect(back.order[2], HomeSection.feed);
    expect(back.hidden, {HomeSection.shortcuts});
    expect(back.pins, ['a/b']);
  });

  test('bad or old data gives a usable layout', () {
    expect(HomeLayout.decode('oops').order, HomeSection.values);
    final old =
        HomeLayout.decode('{"order":["feed","gone"],"hidden":[],"pins":[]}');
    expect(old.order.first, HomeSection.feed);
    expect(old.order.toSet(), HomeSection.values.toSet());
  });

  test('pins stop at the limit and can be removed', () {
    var layout = const HomeLayout();
    for (var i = 0; i < maxPins + 2; i++) {
      layout = layout.togglePin('me/$i');
    }
    expect(layout.pins.length, maxPins);
    expect(layout.togglePin('me/0').pins.length, maxPins - 1);
  });

  test('only the newest finished run per workflow counts', () {
    Json run(int flow, String conclusion,
            {String branch = 'main', String status = 'completed'}) =>
        {
          'workflow_id': flow,
          'conclusion': conclusion,
          'head_branch': branch,
          'status': status,
        };
    final failed = failingRuns([
      run(1, '', status: 'in_progress'),
      run(1, 'failure'),
      run(2, 'success'),
      run(2, 'failure'),
      run(3, 'failure', branch: 'feature'),
    ], 'main');
    expect(failed.map((r) => r['workflow_id']), [1]);
  });
}
