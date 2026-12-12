import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/find_lines.dart';

void main() {
  test('finds lines ignoring case', () {
    expect(findLines(['Foo', 'bar', 'a foo b'], 'fOO'), [0, 2]);
    expect(findLines(['a'], ''), isEmpty);
  });
}
