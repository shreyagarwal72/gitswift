import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/token_scopes.dart';

void main() {
  test('broader scopes count', () {
    expect(missingScopes('repo, workflow, user, admin:org, gist'), isEmpty);
    expect(missingScopes('repo'),
        ['workflow', 'read:user', 'read:org', 'gist']);
    expect(missingScopes(null), isNull);
  });

  test('web base', () {
    expect(webBaseOf('https://api.github.com'), 'https://github.com');
    expect(webBaseOf('https://ghe.example/api/v3'), 'https://ghe.example');
  });
}
