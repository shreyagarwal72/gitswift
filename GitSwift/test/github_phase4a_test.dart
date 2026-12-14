import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/install/data/download_manager.dart';
import 'package:gitswift/services/downloads.dart';
import 'package:gitswift/services/github_feed.dart';
import 'package:gitswift/services/github_service.dart';

class FakeAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final ResponseBody Function(RequestOptions) answer;
  FakeAdapter(this.answer);

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return answer(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(Object body) => ResponseBody.fromString(jsonEncode(body), 200,
    headers: {
      Headers.contentTypeHeader: ['application/json']
    });

GitHubService service(FakeAdapter a) =>
    GitHubService(token: 't')..http.httpClientAdapter = a;

void main() {
  test('getReceivedEvents asks for the given page', () async {
    final a = FakeAdapter((_) => json([
          {'id': '1'}
        ]));
    final events = await service(a).getReceivedEvents('ann', page: 2);
    expect(events.single['id'], '1');
    expect(a.requests.single.path, '/users/ann/received_events');
    expect(a.requests.single.queryParameters, {'per_page': 30, 'page': 2});
  });

  test('getFileHistory filters commits by path and ref', () async {
    final a = FakeAdapter((_) => json([]));
    await service(a).getFileHistory('o', 'r', 'lib/a.dart', ref: 'dev');
    expect(a.requests.single.path, '/repos/o/r/commits');
    expect(a.requests.single.queryParameters,
        {'path': 'lib/a.dart', 'sha': 'dev', 'per_page': 30});
  });

  test('download addresses', () {
    const api = 'https://api.github.com';
    final zip = DownloadRequest.zip(api, 'o', 'r', 'feature/x');
    expect(zip.url, '$api/repos/o/r/zipball/feature/x');
    expect(zip.fileName, 'r-feature-x.zip');
    final raw = DownloadRequest.raw(api, 'o', 'r', 'a b/c.png', 'dev');
    expect(raw.url, '$api/repos/o/r/contents/a%20b/c.png?ref=dev');
    expect(raw.fileName, 'c.png');
    expect(raw.headers['Accept'], 'application/vnd.github.raw+json');
  });

  test('a zipball follows the redirect without passing on the token',
      () async {
    final a = FakeAdapter((o) => o.uri.host == 'api.github.com'
        ? ResponseBody.fromString('', 302, headers: {
            'location': ['https://codeload.github.com/o/r/zip/main']
          })
        : ResponseBody.fromString('zip', 200));
    final dio = Dio(BaseOptions(followRedirects: false))
      ..httpClientAdapter = a;
    final dir = await Directory.systemTemp.createTemp('gs');
    addTearDown(() => dir.delete(recursive: true));
    final task = DownloadRequest.zip(
            'https://api.github.com', 'o', 'r', 'main')
        .task('1', '${dir.path}/r.zip');
    await DownloadManager(dio: dio).start(task, token: 't');
    expect(task.stage, DownloadStage.ready);
    expect(await File(task.savePath).readAsString(), 'zip');
    expect(a.requests.first.headers['Authorization'], 'Bearer t');
    expect(a.requests.last.uri.host, 'codeload.github.com');
    expect(a.requests.last.headers['Authorization'], isNull);
  });
}
