import 'package:dio/dio.dart';
import '../utils/pr_checks.dart';
import 'github_service.dart';
import 'github_tools.dart' show Json;

/// Pull request calls for checks, reviewers, branch updates, auto-merge and
/// draft state.
extension GitHubPr on GitHubService {
  /// Check runs plus legacy commit statuses of [sha]. The legacy status is
  /// optional: some tokens and servers refuse it while check runs work.
  Future<PrChecks> getPrChecks(String o, String r, String sha) async {
    final runs = <Json>[];
    for (var page = 1; page <= 5; page++) {
      final res = await http.get('/repos/$o/$r/commits/$sha/check-runs',
          queryParameters: {'per_page': 100, 'page': page});
      final list = (res.data['check_runs'] as List?) ?? const [];
      runs.addAll([for (final e in list) Json.from(e as Map)]);
      if (list.length < 100) break;
    }
    var combined = <String, dynamic>{};
    try {
      final res = await http.get('/repos/$o/$r/commits/$sha/status');
      combined = Json.from(res.data as Map);
    } on DioException catch (_) {}
    return PrChecks.parse(runs, combined);
  }

  /// Oldest first. One page is enough for a summary.
  Future<List<Json>> getPrCommits(String o, String r, int n) async {
    final res = await http.get('/repos/$o/$r/pulls/$n/commits',
        queryParameters: {'per_page': 100});
    return [for (final e in res.data as List) Json.from(e as Map)];
  }

  Future<List<Json>> getPrReviews(String o, String r, int n) async {
    final out = <Json>[];
    for (var page = 1; page <= 5; page++) {
      final res = await http.get('/repos/$o/$r/pulls/$n/reviews',
          queryParameters: {'per_page': 100, 'page': page});
      final list = res.data as List;
      out.addAll([for (final e in list) Json.from(e as Map)]);
      if (list.length < 100) break;
    }
    return out;
  }

  Future<void> requestReviewers(String o, String r, int n, List<String> users) =>
      http.post('/repos/$o/$r/pulls/$n/requested_reviewers',
          data: {'reviewers': users});

  Future<void> removeReviewers(String o, String r, int n, List<String> users) =>
      http.delete('/repos/$o/$r/pulls/$n/requested_reviewers',
          data: {'reviewers': users});

  /// Merges the base branch into the PR branch. [expectedHeadSha] makes
  /// GitHub refuse the update when someone pushed in the meantime.
  Future<void> updatePrBranch(String o, String r, int n,
          {String? expectedHeadSha}) =>
      http.put('/repos/$o/$r/pulls/$n/update-branch', data: {
        if (expectedHeadSha != null) 'expected_head_sha': expectedHeadSha,
      });

  /// [method] is `merge`, `squash` or `rebase`, as in the REST API.
  Future<void> enableAutoMerge(String nodeId, String method) => graphql(r'''
        mutation($id: ID!, $m: PullRequestMergeMethod!) {
          enablePullRequestAutoMerge(
              input: {pullRequestId: $id, mergeMethod: $m}) {
            pullRequest { number }
          }
        }''', {'id': nodeId, 'm': method.toUpperCase()});

  Future<void> disableAutoMerge(String nodeId) => graphql(r'''
        mutation($id: ID!) {
          disablePullRequestAutoMerge(input: {pullRequestId: $id}) {
            pullRequest { number }
          }
        }''', {'id': nodeId});

  /// Flips a pull request between draft and ready for review.
  Future<void> setPrDraft(String nodeId, {required bool draft}) => graphql(
      draft
          ? r'''
        mutation($id: ID!) {
          convertPullRequestToDraft(input: {pullRequestId: $id}) {
            pullRequest { number }
          }
        }'''
          : r'''
        mutation($id: ID!) {
          markPullRequestReadyForReview(input: {pullRequestId: $id}) {
            pullRequest { number }
          }
        }''',
      {'id': nodeId});

  /// CI state of every open PR in one GraphQL call, keyed by PR number.
  /// Values are GitHub's rollup states: SUCCESS, FAILURE, ERROR, PENDING,
  /// EXPECTED. A PR without checks is left out.
  Future<Map<int, String>> getOpenPrRollups(String o, String r) async {
    final data = await graphql(r'''
        query($o: String!, $r: String!) {
          repository(owner: $o, name: $r) {
            pullRequests(first: 50, states: OPEN,
                orderBy: {field: UPDATED_AT, direction: DESC}) {
              nodes {
                number
                commits(last: 1) {
                  nodes { commit { statusCheckRollup { state } } }
                }
              }
            }
          }
        }''', {'o': o, 'r': r});
    return parseRollups(data);
  }
}

/// Pulls `number -> rollup state` out of the [getOpenPrRollups] response.
Map<int, String> parseRollups(Map<String, dynamic> data) {
  final out = <int, String>{};
  final nodes = data['repository']?['pullRequests']?['nodes'];
  if (nodes is! List) return out;
  for (final n in nodes) {
    if (n is! Map) continue;
    final commits = n['commits']?['nodes'];
    if (commits is! List || commits.isEmpty) continue;
    final state = commits.first?['commit']?['statusCheckRollup']?['state'];
    if (state != null && n['number'] is int) {
      out[(n['number'] as num).toInt()] = state.toString();
    }
  }
  return out;
}

/// Review conversations and per-file "viewed" marks. GraphQL only.
extension GitHubPrThreads on GitHubService {
  Future<List<Json>> getReviewThreads(String o, String r, int n) async {
    final out = <Json>[];
    String? cursor;
    for (var page = 0; page < 5; page++) {
      final data = await graphql(r'''
          query($o: String!, $r: String!, $n: Int!, $c: String) {
            repository(owner: $o, name: $r) {
              pullRequest(number: $n) {
                reviewThreads(first: 100, after: $c) {
                  pageInfo { hasNextPage endCursor }
                  nodes {
                    id isResolved isOutdated path line
                    viewerCanResolve viewerCanUnresolve
                    comments(first: 20) {
                      nodes { body author { login } }
                    }
                  }
                }
              }
            }
          }''', {'o': o, 'r': r, 'n': n, 'c': cursor});
      final threads = data['repository']['pullRequest']['reviewThreads'];
      out.addAll([for (final e in threads['nodes'] as List) Json.from(e as Map)]);
      if (threads['pageInfo']['hasNextPage'] != true) break;
      cursor = threads['pageInfo']['endCursor'] as String;
    }
    return out;
  }

  Future<void> setThreadResolved(String id, {required bool resolved}) => graphql(
      resolved
          ? r'''
        mutation($id: ID!) {
          resolveReviewThread(input: {threadId: $id}) { thread { id } }
        }'''
          : r'''
        mutation($id: ID!) {
          unresolveReviewThread(input: {threadId: $id}) { thread { id } }
        }''',
      {'id': id});

  /// Paths this account has marked as viewed.
  Future<Set<String>> getViewedFiles(String o, String r, int n) async {
    final out = <String>{};
    String? cursor;
    for (var page = 0; page < 10; page++) {
      final data = await graphql(r'''
          query($o: String!, $r: String!, $n: Int!, $c: String) {
            repository(owner: $o, name: $r) {
              pullRequest(number: $n) {
                files(first: 100, after: $c) {
                  pageInfo { hasNextPage endCursor }
                  nodes { path viewerViewedState }
                }
              }
            }
          }''', {'o': o, 'r': r, 'n': n, 'c': cursor});
      final files = data['repository']['pullRequest']['files'];
      for (final f in files['nodes'] as List) {
        if (f['viewerViewedState'] == 'VIEWED') out.add(f['path'] as String);
      }
      if (files['pageInfo']['hasNextPage'] != true) break;
      cursor = files['pageInfo']['endCursor'] as String;
    }
    return out;
  }

  Future<void> setFileViewed(String prNodeId, String path,
          {required bool viewed}) =>
      graphql(
          viewed
              ? r'''
        mutation($id: ID!, $p: String!) {
          markFileAsViewed(input: {pullRequestId: $id, path: $p}) {
            clientMutationId
          }
        }'''
              : r'''
        mutation($id: ID!, $p: String!) {
          unmarkFileAsViewed(input: {pullRequestId: $id, path: $p}) {
            clientMutationId
          }
        }''',
          {'id': prNodeId, 'p': path});
}
