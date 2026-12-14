import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/install/data/download_manager.dart';
import 'package:gitswift/services/net_util.dart';
import 'package:gitswift/services/offline_queue.dart';

DioException _offline() => DioException(
    requestOptions: RequestOptions(path: '/'),
    type: DioExceptionType.connectionError);

DioException _http(int code) => DioException(
    requestOptions: RequestOptions(path: '/'),
    type: DioExceptionType.badResponse,
    response: Response(
        requestOptions: RequestOptions(path: '/'), statusCode: code));

void main() {
  test('isOfflineError: no response means offline, an HTTP error does not', () {
    expect(isOfflineError(_offline()), isTrue);
    expect(isOfflineError(_http(404)), isFalse);
    expect(isOfflineError(StateError('x')), isFalse);
  });

  test('queue replays in order and stops at the first offline error', () async {
    final q = OfflineQueue();
    await q.enqueue('comment', {'n': 1}, account: 'me');
    await q.enqueue('comment', {'n': 2}, account: 'me');
    await q.enqueue('comment', {'n': 3}, account: 'me');
    final sent = <int>[];
    final n = await q.flush((a) async {
      if (a.payload['n'] == 2) throw _offline();
      sent.add(a.payload['n'] as int);
    }, account: 'me');
    expect(n, 1);
    expect(sent, [1]);
    expect(q.count, 2);
  });

  test('queue drops a permanently rejected action but keeps server errors',
      () async {
    final q = OfflineQueue();
    await q.enqueue('comment', {'n': 1}, account: 'me');
    await q.enqueue('comment', {'n': 2}, account: 'me');
    await q.flush((a) async {
      throw _http(a.payload['n'] == 1 ? 404 : 503);
    }, account: 'me');
    expect(q.count, 1);
    expect(q.pending.single.payload['n'], 2);
  });

  test('queue never replays an action under another account', () async {
    final q = OfflineQueue();
    await q.enqueue('star', {'owner': 'a', 'repo': 'b', 'star': true},
        account: 'work');
    var called = false;
    await q.flush((a) async => called = true, account: 'personal');
    expect(called, isFalse);
    expect(q.countFor('work'), 1);
  });

  test('a later star of the same repo replaces the earlier one', () async {
    final q = OfflineQueue();
    await q.enqueue('star', {'owner': 'a', 'repo': 'b', 'star': true},
        account: 'me');
    await q.enqueue('star', {'owner': 'a', 'repo': 'b', 'star': false},
        account: 'me');
    expect(q.count, 1);
    expect(q.pending.single.payload['star'], false);
  });

  test('a later state change replaces only the same issue', () async {
    final q = OfflineQueue();
    for (final (n, state) in [(1, 'closed'), (2, 'closed'), (1, 'open')]) {
      await q.enqueue(
          'state', {'owner': 'a', 'repo': 'b', 'number': n, 'state': state},
          account: 'me');
    }
    expect([for (final a in q.pending) a.payload['number']], [2, 1]);
    expect(q.pending.last.payload['state'], 'open');
  });

  test('download manager allows GitHub release hosts only, over https', () {
    final m = DownloadManager();
    expect(m.isAllowedHost(Uri.parse('https://github.com/a/b/releases/x.apk')),
        isTrue);
    expect(
        m.isAllowedHost(
            Uri.parse('https://release-assets.githubusercontent.com/x')),
        isTrue);
    expect(m.isAllowedHost(Uri.parse('http://github.com/x')), isFalse);
    expect(m.isAllowedHost(Uri.parse('https://evil.example.com/x.apk')),
        isFalse);
  });
}
