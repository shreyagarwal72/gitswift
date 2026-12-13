import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/services/auth_service.dart';
import 'package:gitswift/services/disk_cache.dart';
import 'package:gitswift/services/github_service.dart';
import 'package:gitswift/services/offline_queue.dart';

const _api = 'https://api.github.com';
const _storage = FlutterSecureStorage();

/// Answers with [name] as the only repository, or fails as if offline.
class FakeAdapter implements HttpClientAdapter {
  final String name;
  bool offline = false;
  FakeAdapter(this.name);

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (offline) {
      throw DioException.connectionError(
          requestOptions: options, reason: 'offline');
    }
    return ResponseBody.fromString(
        jsonEncode([
          {'name': name}
        ]),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json']
        });
  }

  @override
  void close({bool force = false}) {}
}

GitHubService service(String token, FakeAdapter a) =>
    GitHubService(token: token)..http.httpClientAdapter = a;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('accounts', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    test('a fresh install is signed out', () async {
      expect(await AuthService().activeAccount(), isNull);
    });

    test('the old single token is migrated and stays signed in', () async {
      FlutterSecureStorage.setMockInitialValues({
        'gitswift_pat_token': 't1',
        'gitswift_username': 'ann',
        'gitswift_api': _api,
        'gitswift_saved': '{}',
      });
      final auth = AuthService();
      final account = (await auth.activeAccount())!;
      expect(account.username, 'ann');
      expect(account.token, 't1');
      expect((await auth.getAccounts()).length, 1);
      expect(await _storage.read(key: 'gitswift_pat_token'), isNull);
      expect(await _storage.read(key: AuthService.savedKey(account)), '{}');
    });

    test('migration merges with the older account list', () async {
      FlutterSecureStorage.setMockInitialValues({
        'gitswift_pat_token': 'new',
        'gitswift_username': 'bob',
        'gitswift_accounts': jsonEncode([
          {'username': 'bob', 'token': 'old', 'api': _api},
          {'username': 'ann', 'token': 'a', 'api': _api},
        ]),
      });
      final auth = AuthService();
      final active = (await auth.activeAccount())!;
      expect([active.username, active.token], ['bob', 'new']);
      expect((await auth.getAccounts()).length, 2);
    });

    test('add, switch and remove', () async {
      final auth = AuthService();
      await auth.saveSession(token: 'a', username: 'ann', avatarUrl: 'x');
      await auth.saveSession(token: 'b', username: 'bob');
      expect((await auth.activeAccount())!.username, 'bob');

      final ann = (await auth.getAccounts()).first;
      await auth.switchAccount(ann);
      expect((await auth.activeAccount())!.token, 'a');

      // Removing another account keeps the active one.
      final bob = (await auth.getAccounts()).last;
      expect((await auth.removeAccount(bob.id))!.id, ann.id);

      await auth.saveSession(token: 'b', username: 'bob');
      expect((await auth.removeAccount(bob.id))!.id, ann.id);
      expect(await auth.removeAccount(ann.id), isNull);
      expect(await auth.activeAccount(), isNull);
    });

    test('the same login on two servers is two accounts', () async {
      final auth = AuthService();
      await auth.saveSession(token: 'a', username: 'ann');
      await auth.saveSession(
          token: 'e', username: 'ann', apiBase: 'https://ghe.co/api/v3');
      final all = await auth.getAccounts();
      expect(all.length, 2);
      await auth.removeAccount(all.last.id);
      expect((await auth.activeAccount())!.token, 'a');
    });
  });

  group('isolation', () {
    late Directory dir;
    setUp(() async {
      FlutterSecureStorage.setMockInitialValues({});
      dir = await Directory.systemTemp.createTemp('gs_cache');
      DiskCache.instance.directory = dir;
    });
    tearDown(() => dir.delete(recursive: true));

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 100));

    test('neither cache serves one account to another', () async {
      final a = service('a', FakeAdapter('from-a'));
      expect((await a.getUserRepos()).single['name'], 'from-a');
      await settle();

      final adapter = FakeAdapter('from-b')..offline = true;
      final b = service('b', adapter);
      await expectLater(b.getUserRepos(), throwsA(isA<DioException>()));
      adapter.offline = false;
      expect((await b.getUserRepos()).single['name'], 'from-b');
    });

    test('clearing one scope keeps the other', () async {
      final a = DiskCache.scopeOf('$_api|a'), b = DiskCache.scopeOf('$_api|b');
      await DiskCache.instance.write('$a/x', 1);
      await DiskCache.instance.write('$b/x', 2);
      await DiskCache.instance.clearScope(a);
      expect(await DiskCache.instance.read('$a/x'), isNull);
      expect(await DiskCache.instance.read('$b/x'), 2);
    });

    test('queued writes are replayed only for their own account', () async {
      final q = OfflineQueue();
      await q.enqueue('comment', {'n': 1}, account: '$_api|ann');
      await q.enqueue('comment', {'n': 2}, account: 'bob');
      await q.adopt('bob', '$_api|bob');
      final sent = <Object?>[];
      await q.flush((x) async => sent.add(x.payload['n']),
          account: '$_api|bob');
      expect(sent, [2]);
      expect(q.countFor('$_api|ann'), 1);
    });

    test('a replay stops once the account is left', () async {
      final q = OfflineQueue();
      await q.enqueue('comment', {'n': 1}, account: 'a');
      await q.enqueue('comment', {'n': 2}, account: 'a');
      var left = false;
      final sent = await q.flush((_) async => left = true,
          account: 'a', stop: () => left);
      expect(sent, 1);
      expect(q.count, 1);
    });
  });
}
