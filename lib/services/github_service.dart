import 'dart:convert';
import 'package:dio/dio.dart';
import 'cache_service.dart';

class GitHubService {
  final Dio _dio;
  final CacheService _cache;

  GitHubService({
    String? token,
    CacheService? cache,
    void Function()? onUnauthorized,
  })
      : _cache = cache ?? CacheService(),
        _dio = Dio(
          BaseOptions(
            baseUrl: 'https://api.github.com',
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
            headers: {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2026-03-10',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
          ),
        ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) {
          if (error.response?.statusCode == 401) onUnauthorized?.call();
          handler.next(error);
        },
      ),
    );
  }
  static String _encodePath(String path) =>
      path.split('/').map(Uri.encodeComponent).join('/');

  Future<Map<String, dynamic>> getAuthenticatedUser(
      {bool refresh = false}) async {
    const key = 'auth_user';
    if (!refresh) {
      final cached = _cache.get<Map<String, dynamic>>(key);
      if (cached != null) return cached;
    }
    final res = await _dio.get('/user');
    final data = Map<String, dynamic>.from(res.data);
    _cache.set(key, data);
    return data;
  }

  Future<List<Map<String, dynamic>>> getUserRepos({
    int perPage = 25,
    bool refresh = false,
  }) async {
    final key = 'user_repos_$perPage';
    if (!refresh) {
      final cached = _cache.get<List<Map<String, dynamic>>>(key);
      if (cached != null) return cached;
    }
    final res = await _dio.get(
      '/user/repos',
      queryParameters: {'sort': 'updated', 'per_page': perPage},
    );
    final data = List<Map<String, dynamic>>.from(res.data);
    _cache.set(key, data);
    return data;
  }

  Future<List<Map<String, dynamic>>> searchRepos(
    String query, {
    bool refresh = false,
  }) async {
    final key = 'search_$query';
    if (!refresh) {
      final cached = _cache.get<List<Map<String, dynamic>>>(key);
      if (cached != null) return cached;
    }
    final res = await _dio.get(
      '/search/repositories',
      queryParameters: {'q': query, 'sort': 'stars', 'per_page': 20},
    );
    final data = List<Map<String, dynamic>>.from(res.data['items']);
    _cache.set(key, data, ttl: const Duration(minutes: 2));
    return data;
  }

  Future<List<Map<String, dynamic>>> getNotifications({
    bool participating = false,
    bool refresh = false,
  }) async {
    final key = 'notifications_$participating';
    if (!refresh) {
      final cached = _cache.get<List<Map<String, dynamic>>>(key);
      if (cached != null) return cached;
    }
    final res = await _dio.get(
      '/notifications',
      queryParameters: {'participating': participating, 'per_page': 30},
    );
    final data = List<Map<String, dynamic>>.from(res.data);
    _cache.set(key, data, ttl: const Duration(minutes: 1));
    return data;
  }

  Future<void> markNotificationRead(String threadId) async {
    await _dio.patch('/notifications/threads/$threadId');
    _cache.invalidate('notifications_false');
    _cache.invalidate('notifications_true');
  }

  Future<List<Map<String, dynamic>>> getRepoContents(
    String owner,
    String repo, {
    String path = '',
    String? ref,
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/contents/${_encodePath(path)}',
      queryParameters: {if (ref != null) 'ref': ref},
    );
    if (res.data is List) {
      return List<Map<String, dynamic>>.from(res.data);
    }
    return [Map<String, dynamic>.from(res.data)];
  }

  Future<String> getFileContent(
    String owner,
    String repo,
    String path, {
    String? ref,
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/contents/${_encodePath(path)}',
      queryParameters: {if (ref != null) 'ref': ref},
    );
    final encoded = (res.data['content'] ?? '').toString().replaceAll('\n', '');
    if (encoded.isEmpty) {
      // Files over 1 MB come back without content. Never treat that as empty.
      if ((res.data['size'] ?? 0) != 0) {
        throw const FormatException('File is too large to open here.');
      }
      return '';
    }
    // Strict decoding: editing a lossily decoded binary file would corrupt it.
    return utf8.decode(base64.decode(encoded));
  }

  Future<String> getRepoReadme(String owner, String repo, {String? ref}) async {
    final key = 'readme_${owner}_${repo}_$ref';
    final cached = _cache.get<String>(key);
    if (cached != null) return cached;
    final res = await _dio.get('/repos/$owner/$repo/readme',
        queryParameters: {if (ref != null) 'ref': ref});
    final encoded = (res.data['content'] ?? '').toString().replaceAll('\n', '');
    final decoded = encoded.isEmpty
        ? ''
        : utf8.decode(base64.decode(encoded), allowMalformed: true);
    _cache.set(key, decoded);
    return decoded;
  }

  Future<List<Map<String, dynamic>>> getPullRequests(
    String owner,
    String repo, {
    String state = 'open',
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/pulls',
      queryParameters: {'state': state, 'per_page': 25},
    );
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getPullRequestFiles(
    String owner,
    String repo,
    int number,
  ) async {
    final res = await _dio.get('/repos/$owner/$repo/pulls/$number/files');
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> mergePullRequest(String owner, String repo, int number) async {
    await _dio.put('/repos/$owner/$repo/pulls/$number/merge');
  }

  Future<List<Map<String, dynamic>>> getIssues(
    String owner,
    String repo, {
    String state = 'open',
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/issues',
      queryParameters: {'state': state, 'per_page': 25},
    );
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> createIssue(
    String owner,
    String repo,
    String title,
    String body,
  ) async {
    await _dio.post(
      '/repos/$owner/$repo/issues',
      data: {'title': title, 'body': body},
    );
  }

  Future<List<Map<String, dynamic>>> getWorkflowRuns(
    String owner,
    String repo,
  ) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/actions/runs',
      queryParameters: {'per_page': 15},
    );
    return List<Map<String, dynamic>>.from(res.data['workflow_runs'] ?? []);
  }

  Future<void> rerunWorkflow(String owner, String repo, int runId) async {
    await _dio.post('/repos/$owner/$repo/actions/runs/$runId/rerun');
  }

  Future<List<Map<String, dynamic>>> getUserGists() async {
    final res = await _dio.get('/gists', queryParameters: {'per_page': 20});
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> starRepo(String owner, String repo) async {
    await _dio.put('/user/starred/$owner/$repo');
  }

  Future<List<Map<String, dynamic>>> getCommits(
    String owner,
    String repo, {
    String? sha,
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/commits',
      queryParameters: {if (sha != null) 'sha': sha, 'per_page': 20},
    );
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getReleases(
    String owner,
    String repo,
  ) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/releases',
      queryParameters: {'per_page': 15},
    );
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> createRepo(
    String name,
    String description, {
    bool isPrivate = false,
  }) async {
    await _dio.post(
      '/user/repos',
      data: {
        'name': name,
        'description': description,
        'private': isPrivate,
      },
    );
    _cache.clear();
  }

  Future<void> createGist(
    String filename,
    String content,
    String description,
  ) async {
    await _dio.post(
      '/gists',
      data: {
        'description': description,
        'public': false,
        'files': {
          filename: {'content': content}
        },
      },
    );
  }

  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    final res = await _dio.get(
      '/search/users',
      queryParameters: {'q': query, 'per_page': 20},
    );
    return List<Map<String, dynamic>>.from(res.data['items'] ?? []);
  }

  Future<List<Map<String, dynamic>>> searchIssues(String query) async {
    final res = await _dio.get(
      '/search/issues',
      queryParameters: {'q': query, 'per_page': 20},
    );
    return List<Map<String, dynamic>>.from(res.data['items'] ?? []);
  }

  Future<String> updateFileContent({
    required String owner,
    required String repo,
    required String path,
    required String content,
    required String message,
    String? sha,
    String? branch,
  }) async {
    final res = await _dio.put(
      '/repos/$owner/$repo/contents/${_encodePath(path)}',
      data: {
        'message': message,
        'content': base64Encode(utf8.encode(content)),
        if (sha != null) 'sha': sha,
        if (branch != null) 'branch': branch,
      },
    );
    return (res.data['content']?['sha'] ?? '').toString();
  }

  Future<void> addReaction(
    String owner,
    String repo,
    int issueNumber,
    String content,
  ) async {
    await _dio.post(
      '/repos/$owner/$repo/issues/$issueNumber/reactions',
      data: {'content': content},
    );
  }

  Future<List<Map<String, dynamic>>> searchCode(String query) async {
    final res = await _dio.get(
      '/search/code',
      queryParameters: {'q': query, 'per_page': 20},
    );
    return List<Map<String, dynamic>>.from(res.data['items'] ?? []);
  }

  Future<void> addPrLineComment({
    required String owner,
    required String repo,
    required int prNumber,
    required String body,
    required String commitId,
    required String path,
    required int line,
  }) async {
    await _dio.post(
      '/repos/$owner/$repo/pulls/$prNumber/comments',
      data: {
        'body': body,
        'commit_id': commitId,
        'path': path,
        'line': line,
      },
    );
  }

  Future<Map<String, dynamic>> getRepoTrafficViews(
      String owner, String repo) async {
    final res = await _dio.get('/repos/$owner/$repo/traffic/views');
    return Map<String, dynamic>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getRepoContributors(
      String owner, String repo) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/contributors',
      queryParameters: {'per_page': 15},
    );
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getUserOrgs() async {
    final res = await _dio.get('/user/orgs');
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getBranches(
      String owner, String repo) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/branches',
      queryParameters: {'per_page': 30},
    );
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> createPullRequest({
    required String owner,
    required String repo,
    required String title,
    required String head,
    required String base,
    String body = '',
  }) async {
    await _dio.post(
      '/repos/$owner/$repo/pulls',
      data: {'title': title, 'head': head, 'base': base, 'body': body},
    );
  }

  Future<void> deleteFile({
    required String owner,
    required String repo,
    required String path,
    required String message,
    required String sha,
    String? branch,
  }) async {
    await _dio.delete(
      '/repos/$owner/$repo/contents/${_encodePath(path)}',
      data: {
        'message': message,
        'sha': sha,
        if (branch != null) 'branch': branch,
      },
    );
  }

  Future<void> submitPrReview({
    required String owner,
    required String repo,
    required int prNumber,
    required String event, // APPROVE, REQUEST_CHANGES, COMMENT
    String body = '',
  }) async {
    await _dio.post(
      '/repos/$owner/$repo/pulls/$prNumber/reviews',
      data: {'event': event, if (body.isNotEmpty) 'body': body},
    );
  }

  Future<void> updateRepoSettings({
    required String owner,
    required String repo,
    String? name,
    bool? isPrivate,
    bool? archived,
  }) async {
    await _dio.patch(
      '/repos/$owner/$repo',
      data: {
        if (name != null) 'name': name,
        if (isPrivate != null) 'private': isPrivate,
        if (archived != null) 'archived': archived,
      },
    );
  }

  Future<Map<String, dynamic>?> getLatestRelease(
      String owner, String repo) async {
    try {
      final res = await _dio.get('/repos/$owner/$repo/releases/latest');
      return Map<String, dynamic>.from(res.data);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> getIssue(
      String owner, String repo, int number) async {
    final res = await _dio.get('/repos/$owner/$repo/issues/$number');
    return Map<String, dynamic>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getIssueComments(
      String owner, String repo, int number) async {
    final res = await _dio.get('/repos/$owner/$repo/issues/$number/comments',
        queryParameters: {'per_page': 100});
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> addIssueComment(
      String owner, String repo, int number, String body) async {
    await _dio.post('/repos/$owner/$repo/issues/$number/comments',
        data: {'body': body});
  }

  Future<bool> isStarred(String owner, String repo) async {
    try {
      await _dio.get('/user/starred/$owner/$repo');
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return false;
      rethrow;
    }
  }

  Future<void> unstarRepo(String owner, String repo) async {
    await _dio.delete('/user/starred/$owner/$repo');
  }

  /// Commits several files (text or binary) as one commit.
  Future<void> commitFiles({
    required String owner,
    required String repo,
    required Map<String, List<int>> files,
    required String message,
    String? branch,
    void Function(int done)? onProgress,
  }) async {
    final base = '/repos/$owner/$repo';
    final name =
        branch ?? (await _dio.get(base)).data['default_branch'] as String;
    final ref =
        await _dio.get('$base/git/ref/heads/${_encodePath(name)}');
    final parent = ref.data['object']['sha'];
    final commit = await _dio.get('$base/git/commits/$parent');
    final tree = <Map<String, dynamic>>[];
    for (final file in files.entries) {
      final blob = await _dio.post('$base/git/blobs', data: {
        'content': base64Encode(file.value),
        'encoding': 'base64',
      });
      tree.add({
        'path': file.key,
        'mode': '100644',
        'type': 'blob',
        'sha': blob.data['sha'],
      });
      onProgress?.call(tree.length);
    }
    final newTree = await _dio.post('$base/git/trees',
        data: {'base_tree': commit.data['tree']['sha'], 'tree': tree});
    final newCommit = await _dio.post('$base/git/commits', data: {
      'message': message,
      'tree': newTree.data['sha'],
      'parents': [parent],
    });
    await _dio.patch('$base/git/refs/heads/${_encodePath(name)}',
        data: {'sha': newCommit.data['sha']});
  }

  void clearSessionCache() => _cache.clear();
}
