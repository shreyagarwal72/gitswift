import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/services/github_pr.dart';
import 'package:gitswift/services/github_service.dart';
import 'package:gitswift/utils/pr_checks.dart';

class Call {
  final String method;
  final String path;
  final Object? body;
  Call(this.method, this.path, this.body);
}

/// Answers from a route table and records every call.
class FakeAdapter implements HttpClientAdapter {
  final calls = <Call>[];
  final Map<String, Object> routes;
  FakeAdapter(this.routes);

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls.add(Call(options.method, options.path, options.data));
    final key = '${options.method} ${options.path}';
    final hit = routes[key];
    if (hit is int) {
      return ResponseBody.fromString('{"message":"nope"}', hit,
          headers: {Headers.contentTypeHeader: ['application/json']});
    }
    return ResponseBody.fromString(jsonEncode(hit ?? {}), 200,
        headers: {Headers.contentTypeHeader: ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}

GitHubService service(FakeAdapter a) {
  final s = GitHubService(token: 't');
  s.http.httpClientAdapter = a;
  return s;
}

void main() {
  test('mergePullRequest sends the method, message and expected sha', () async {
    final a = FakeAdapter({});
    await service(a).mergePullRequest('o', 'r', 7,
        method: 'squash', title: 'T', message: 'M', sha: 'abc');
    final c = a.calls.single;
    expect(c.method, 'PUT');
    expect(c.path, '/repos/o/r/pulls/7/merge');
    expect(c.body,
        {'merge_method': 'squash', 'commit_title': 'T', 'commit_message': 'M', 'sha': 'abc'});
  });

  test('mergePullRequest with no options sends no body', () async {
    final a = FakeAdapter({});
    await service(a).mergePullRequest('o', 'r', 7);
    expect(a.calls.single.body, isNull);
  });

  test('getPrChecks combines check runs and legacy status', () async {
    final a = FakeAdapter({
      'GET /repos/o/r/commits/sha1/check-runs': {
        'check_runs': [
          {'name': 'build', 'status': 'completed', 'conclusion': 'failure'}
        ]
      },
      'GET /repos/o/r/commits/sha1/status': {
        'statuses': [
          {'context': 'ci', 'state': 'success'}
        ]
      },
    });
    final checks = await service(a).getPrChecks('o', 'r', 'sha1');
    expect(checks.items.map((i) => i.name), ['build', 'ci']);
    expect(checks.overall, CheckOverall.failure);
  });

  test('getPrChecks still works when the legacy status is refused', () async {
    final a = FakeAdapter({
      'GET /repos/o/r/commits/sha1/check-runs': {
        'check_runs': [
          {'name': 'build', 'status': 'completed', 'conclusion': 'success'}
        ]
      },
      'GET /repos/o/r/commits/sha1/status': 403,
    });
    final checks = await service(a).getPrChecks('o', 'r', 'sha1');
    expect(checks.overall, CheckOverall.success);
  });

  test('getPrChecks surfaces a refused check-runs call', () async {
    final a = FakeAdapter({'GET /repos/o/r/commits/sha1/check-runs': 403});
    expect(service(a).getPrChecks('o', 'r', 'sha1'),
        throwsA(isA<DioException>()));
  });

  test('reviewers: request and remove send the right bodies', () async {
    final a = FakeAdapter({});
    final s = service(a);
    await s.requestReviewers('o', 'r', 3, ['ann', 'bob']);
    await s.removeReviewers('o', 'r', 3, ['ann']);
    expect(a.calls[0].method, 'POST');
    expect(a.calls[0].path, '/repos/o/r/pulls/3/requested_reviewers');
    expect(a.calls[0].body, {'reviewers': ['ann', 'bob']});
    expect(a.calls[1].method, 'DELETE');
    expect(a.calls[1].body, {'reviewers': ['ann']});
  });

  test('updatePrBranch passes the expected head sha', () async {
    final a = FakeAdapter({});
    await service(a).updatePrBranch('o', 'r', 3, expectedHeadSha: 'abc');
    expect(a.calls.single.method, 'PUT');
    expect(a.calls.single.path, '/repos/o/r/pulls/3/update-branch');
    expect(a.calls.single.body, {'expected_head_sha': 'abc'});
  });

  test('draft and auto-merge go through GraphQL with the node id', () async {
    final a = FakeAdapter({
      'POST /graphql': {'data': {}},
    });
    final s = service(a);
    await s.setPrDraft('PR_1', draft: true);
    await s.setPrDraft('PR_1', draft: false);
    await s.enableAutoMerge('PR_1', 'squash');
    await s.disableAutoMerge('PR_1');
    final bodies = [for (final c in a.calls) c.body as Map];
    expect(bodies[0]['query'], contains('convertPullRequestToDraft'));
    expect(bodies[1]['query'], contains('markPullRequestReadyForReview'));
    expect(bodies[2]['query'], contains('enablePullRequestAutoMerge'));
    expect(bodies[2]['variables'], {'id': 'PR_1', 'm': 'SQUASH'});
    expect(bodies[3]['query'], contains('disablePullRequestAutoMerge'));
  });

  test('a GraphQL error becomes an exception', () async {
    final a = FakeAdapter({
      'POST /graphql': {
        'errors': [
          {'message': 'Pull request is in clean status'}
        ]
      },
    });
    expect(service(a).enableAutoMerge('PR_1', 'merge'), throwsException);
  });

  test('parseRollups keeps one state per PR and skips PRs without checks', () {
    final out = parseRollups({
      'repository': {
        'pullRequests': {
          'nodes': [
            {
              'number': 1,
              'commits': {
                'nodes': [
                  {'commit': {'statusCheckRollup': {'state': 'SUCCESS'}}}
                ]
              }
            },
            {
              'number': 2,
              'commits': {
                'nodes': [
                  {'commit': {'statusCheckRollup': null}}
                ]
              }
            },
            {'number': 3, 'commits': {'nodes': []}},
          ]
        }
      }
    });
    expect(out, {1: 'SUCCESS'});
    expect(parseRollups({}), isEmpty);
  });
}
