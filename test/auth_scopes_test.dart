import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/services/auth_service.dart';
import 'package:gitswift/utils/token_scopes.dart';

void main() {
  test('default sign-in asks for no risky scope', () {
    final scopes = AuthService.scopesFor({}).split(' ');
    for (final risky in ['delete_repo', 'admin:org', 'admin:public_key']) {
      expect(scopes, isNot(contains(risky)));
    }
    expect(missingScopes(scopes.join(',')), isEmpty);
  });

  test('extras are added only when chosen', () {
    expect(AuthService.scopesFor({'Delete repositories'}).split(' '),
        contains('delete_repo'));
  });
}
