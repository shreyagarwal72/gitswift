import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/github_link.dart';

void main() {
  test('finds a link in shared text', () {
    expect(githubLink('see https://github.com/a/b/issues/3.').toString(),
        'https://github.com/a/b/issues/3');
    expect(githubLink('https://evil.example/github.com/a/b'), isNull);
  });
}
