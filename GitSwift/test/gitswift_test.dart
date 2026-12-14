import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/services/auth_service.dart';
import 'package:gitswift/services/cache_service.dart';
import 'package:gitswift/utils/markdown_helper.dart';

void main() {
  test('CacheService stores and invalidates values', () {
    final cache = CacheService(defaultTtl: const Duration(minutes: 5));
    cache.set('user', 'dev');
    expect(cache.get<String>('user'), 'dev');
    cache.invalidate('user');
    expect(cache.get<String>('user'), isNull);
  });

  test('cleanGitHubMarkdown strips <br/> and <div> tags', () {
    const raw = '<div>Hello</div><br/><br/>World';
    expect(cleanGitHubMarkdown(raw), 'Hello\n\nWorld');
  });

  test('AuthAccount serializes and deserializes cleanly', () {
    const acc = AuthAccount(username: 'shrey', token: 'tok_123');
    final decoded = AuthAccount.fromJson(acc.toJson());
    expect(decoded.username, 'shrey');
    expect(decoded.token, 'tok_123');
  });
}
