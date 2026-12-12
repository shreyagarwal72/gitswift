import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/diff_parser.dart';

void main() {
  test('numbers both sides across hunks', () {
    final lines = parsePatch('@@ -3,2 +3,2 @@\n a\n-b\n+c\n'
        '\\ No newline at end of file\n@@ -10 +12 @@\n+d\n');
    expect([for (final l in lines) l.line],
        [null, 3, 4, 4, null, null, 12]);
    expect(lines[2].side, 'LEFT');
    expect(lines[3].side, 'RIGHT');
  });
}
