import 'dart:convert';
import 'package:dio/dio.dart';
import 'cache_service.dart';
import 'disk_cache.dart';
import 'net_util.dart';
import '../screens/link_list_screen.dart' show LinkItem;

class GitHubService {
  static const defaultApi = 'https://api.github.com';

  final Dio _dio;
  final CacheService _cache;
  final String _scope;
  final Map<String, ({String etag, dynamic data})> _etagCache = {};
  int? rateLimitRemaining;
  DateTime? rateLimitReset;

  GitHubService({
    String? token,
    String apiBase = defaultApi,
    CacheService? cache,
    void Function()? onUnauthorized,
  })
      : _cache = cache ?? CacheService(),
        _scope = DiskCache.scopeOf('$apiBase|$token'),
        _dio = Dio(
          BaseOptions(
            baseUrl: apiBase,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
            headers: {
              'Accept': 'application/vnd.github+json',
              if (apiBase == defaultApi) 'X-GitHub-Api-Version': '2026-03-10',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
          ),
        ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.method == 'GET') {
            final cached = _etagCache[options.uri.toString()];
            if (cached != null) {
              options.headers['If-None-Match'] = cached.etag;
            }
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          final rem = int.tryParse(
              response.headers.value('x-ratelimit-remaining') ?? '');
          if (rem != null) rateLimitRemaining = rem;
          final reset = int.tryParse(
              response.headers.value('x-ratelimit-reset') ?? '');
          if (reset != null) {
            rateLimitReset =
                DateTime.fromMillisecondsSinceEpoch(reset * 1000);
          }
          final etag = response.headers.value('etag');
          if (response.statusCode == 200 && etag != null && etag.isNotEmpty) {
            _etagCache[response.requestOptions.uri.toString()] = (
              etag: etag,
              data: response.data,
            );
          }
          handler.next(response);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 304) {
            final cached = _etagCache[error.requestOptions.uri.toString()];
            if (cached != null) {
              return handler.resolve(
                Response(
                  requestOptions: error.requestOptions,
                  statusCode: 200,
                  data: cached.data,
                ),
              );
            }
          }
          if (error.response?.statusCode == 401) onUnauthorized?.call();
          handler.next(error);
        },
      ),
    );
  }
  String get apiBase => _dio.options.baseUrl;

  /// Forgets everything held in memory, e.g. when its account is left.
  void clearCache() => _cache.clear();

  /// For the tool calls in `github_tools.dart`.
  Dio get http => _dio;

  Future<Map<String, dynamic>> graphql(String query,
          [Map<String, dynamic> variables = const {}]) =>
      _graphql(query, variables);

  /// Does not count against the limit.
  Future<({Map<String, dynamic> limits, String? scopes})> getRateLimit() async {
    final res = await _dio.get('/rate_limit');
    return (
      limits: Map<String, dynamic>.from(res.data['resources'] as Map),
      scopes: res.headers.value('x-oauth-scopes'),
    );
  }

  /// Page 1 keeps the plain cache key, so saved offline copies still load.
  static String _suffix(int page) => page == 1 ? '' : '_p$page';

  static String _encodePath(String path) =>
      path.split('/').map(Uri.encodeComponent).join('/');

  /// Network first. A successful response is saved to disk; when the device
  /// is offline the last saved copy is returned instead.
  Future<T> _withDisk<T>(
      String key, Future<T> Function() fetch, T Function(dynamic) decode) async {
    final diskKey = '$_scope/$key';
    try {
      final value = await fetch();
      DiskCache.instance.write(diskKey, value);
      offlineNow.value = false;
      return value;
    } catch (e) {
      if (!isOfflineError(e)) rethrow;
      final saved = await DiskCache.instance.read(diskKey);
      if (saved == null) rethrow;
      offlineNow.value = true;
      return decode(saved);
    }
  }

  static List<Map<String, dynamic>> _decodeList(dynamic raw) =>
      (raw as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<List<Map<String, dynamic>>> _listWithDisk(String key,
          Future<List<Map<String, dynamic>>> Function() fetch) =>
      _withDisk(key, fetch, _decodeList);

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

  Future<Map<String, dynamic>> updateAuthenticatedUser({
    String? name,
    String? bio,
    String? company,
    String? location,
    String? blog,
  }) async {
    final res = await _dio.patch('/user', data: {
      if (name != null) 'name': name,
      if (bio != null) 'bio': bio,
      if (company != null) 'company': company,
      if (location != null) 'location': location,
      if (blog != null) 'blog': blog,
    });
    final data = Map<String, dynamic>.from(res.data as Map);
    _cache.set('auth_user', data);
    return data;
  }

  Future<List<Map<String, dynamic>>> getUserList(
    String path, {
    int page = 1,
    int perPage = 30,
  }) async {
    final res = await _dio.get(path, queryParameters: {
      'page': page,
      'per_page': perPage,
    });
    return (res.data as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getUserRepos({
    int perPage = 25,
    int page = 1,
    bool refresh = false,
  }) async {
    final key = 'user_repos_$perPage${_suffix(page)}';
    if (!refresh) {
      final cached = _cache.get<List<Map<String, dynamic>>>(key);
      if (cached != null) return cached;
    }
    final data = await _listWithDisk(key, () async {
      final res = await _dio.get(
        '/user/repos',
        queryParameters: {
          'sort': 'updated',
          'per_page': perPage,
          'page': page
        },
      );
      return List<Map<String, dynamic>>.from(res.data);
    });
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

  /// One page of a repository search. [sort] is `stars`, `forks`, `updated`
  /// or null for best match. GitHub serves at most the first 1000 results.
  Future<List<Map<String, dynamic>>> searchReposPage(
    String query, {
    String? sort,
    int page = 1,
    int perPage = 20,
  }) async {
    final res = await _dio.get(
      '/search/repositories',
      queryParameters: {
        'q': query,
        if (sort != null) 'sort': sort,
        'order': 'desc',
        'per_page': perPage,
        'page': page,
      },
    );
    return List<Map<String, dynamic>>.from(res.data['items']);
  }

  Future<List<Map<String, dynamic>>> getNotifications({
    bool participating = false,
    bool all = false,
    bool refresh = false,
    int page = 1,
  }) async {
    final key = 'notifications_${participating}_$all${_suffix(page)}';
    if (!refresh) {
      final cached = _cache.get<List<Map<String, dynamic>>>(key);
      if (cached != null) return cached;
    }
    final data = await _listWithDisk(key, () async {
      final res = await _dio.get(
        '/notifications',
        queryParameters: {
          'all': all,
          'participating': participating,
          'per_page': 30,
          'page': page
        },
      );
      return List<Map<String, dynamic>>.from(res.data);
    });
    _cache.set(key, data, ttl: const Duration(minutes: 1));
    return data;
  }

  Future<void> markNotificationRead(String threadId) async {
    await _dio.patch('/notifications/threads/$threadId');
    _cache.invalidatePrefix('notifications_');
  }

  Future<List<Map<String, dynamic>>> getRepoContents(
    String owner,
    String repo, {
    String path = '',
    String? ref,
  }) =>
      _listWithDisk('contents_${owner}_${repo}_${ref}_$path', () async {
        final res = await _dio.get(
          '/repos/$owner/$repo/contents/${_encodePath(path)}',
          queryParameters: {if (ref != null) 'ref': ref},
        );
        if (res.data is List) {
          return List<Map<String, dynamic>>.from(res.data);
        }
        return [Map<String, dynamic>.from(res.data)];
      });

  Future<List<String>> getRepoTree(
    String owner,
    String repo, {
    String ref = 'HEAD',
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/git/trees/${Uri.encodeComponent(ref)}',
      queryParameters: {'recursive': 1},
    );
    final tree = res.data['tree'] as List? ?? const [];
    return [
      for (final e in tree)
        if (e is Map && e['type'] == 'blob' && e['path'] != null)
          e['path'].toString(),
    ];
  }

  Future<String> getFileContent(
    String owner,
    String repo,
    String path, {
    String? ref,
  }) =>
      _withDisk<String>('file_${owner}_${repo}_${ref}_$path',
          () => _fetchFileContent(owner, repo, path, ref: ref),
          (raw) => raw.toString());

  Future<String> _fetchFileContent(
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
    final decoded = await _withDisk<String>(key, () async {
      final res = await _dio.get('/repos/$owner/$repo/readme',
          queryParameters: {if (ref != null) 'ref': ref});
      final encoded =
          (res.data['content'] ?? '').toString().replaceAll('\n', '');
      return encoded.isEmpty
          ? ''
          : utf8.decode(base64.decode(encoded), allowMalformed: true);
    }, (raw) => raw.toString());
    _cache.set(key, decoded);
    return decoded;
  }

  Future<List<Map<String, dynamic>>> getPullRequestFiles(
    String owner,
    String repo,
    int number,
  ) =>
      _listWithDisk('pr_files_${owner}_${repo}_$number', () async {
        final files = <Map<String, dynamic>>[];
        // GitHub lists at most 3000 files, 100 per page.
        for (var page = 1; page <= 30; page++) {
          final res = await _dio.get('/repos/$owner/$repo/pulls/$number/files',
              queryParameters: {'per_page': 100, 'page': page});
          final batch = List<Map<String, dynamic>>.from(res.data);
          files.addAll(batch);
          if (batch.length < 100) break;
        }
        return files;
      });

  /// [method] is `merge`, `squash` or `rebase`; null uses GitHub's default.
  /// [sha] makes GitHub refuse the merge if the head moved since it was seen.
  Future<void> mergePullRequest(
    String owner,
    String repo,
    int number, {
    String? method,
    String? title,
    String? message,
    String? sha,
  }) async {
    final data = <String, dynamic>{
      if (method != null) 'merge_method': method,
      if (title != null) 'commit_title': title,
      if (message != null) 'commit_message': message,
      if (sha != null) 'sha': sha,
    };
    await _dio.put('/repos/$owner/$repo/pulls/$number/merge',
        data: data.isEmpty ? null : data);
  }

  Future<List<Map<String, dynamic>>> getIssues(
    String owner,
    String repo, {
    String state = 'open',
    int page = 1,
  }) =>
      _listWithDisk('issues_${owner}_${repo}_$state${_suffix(page)}', () async {
        final res = await _dio.get(
          '/repos/$owner/$repo/issues',
          queryParameters: {'state': state, 'per_page': 30, 'page': page},
        );
        return List<Map<String, dynamic>>.from(res.data);
      });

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
    String repo, {
    int page = 1,
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/actions/runs',
      queryParameters: {'per_page': 30, 'page': page},
    );
    return List<Map<String, dynamic>>.from(res.data['workflow_runs'] ?? []);
  }

  /// Re-runs only the failed jobs of a run.
  Future<void> rerunFailedJobs(String owner, String repo, int runId) async {
    await _dio.post('/repos/$owner/$repo/actions/runs/$runId/rerun-failed-jobs');
  }

  Future<void> rerunWorkflow(String owner, String repo, int runId) async {
    await _dio.post('/repos/$owner/$repo/actions/runs/$runId/rerun');
  }

  /// Jobs (with their steps) of one workflow run.
  Future<List<Map<String, dynamic>>> getRunJobs(
      String owner, String repo, int runId) async {
    final res = await _dio.get('/repos/$owner/$repo/actions/runs/$runId/jobs',
        queryParameters: {'per_page': 50, 'filter': 'latest'});
    return List<Map<String, dynamic>>.from(res.data['jobs'] ?? []);
  }

  Future<List<Map<String, dynamic>>> getRunArtifacts(
      String owner, String repo, int runId) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/actions/runs/$runId/artifacts',
      queryParameters: {'per_page': 50},
    );
    return List<Map<String, dynamic>>.from(res.data['artifacts'] ?? []);
  }

  /// Plain-text log of one job. GitHub answers with a redirect to a signed
  /// storage URL; the token must not be sent there, so the redirect is
  /// followed by hand with a clean client.
  Future<String> getJobLogs(String owner, String repo, int jobId) async {
    final first = await _dio.get<String>(
      '/repos/$owner/$repo/actions/jobs/$jobId/logs',
      options: Options(
        followRedirects: false,
        responseType: ResponseType.plain,
        validateStatus: (c) => c != null && c < 400,
      ),
    );
    final location = first.headers.value('location');
    if (first.statusCode == 302 && location != null) {
      final uri = Uri.parse(location);
      if (uri.scheme != 'https') {
        throw const FormatException('Refused a non-HTTPS log link.');
      }
      final res = await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        responseType: ResponseType.plain,
      )).get<String>(location);
      return res.data ?? '';
    }
    return first.data ?? '';
  }

  Future<void> cancelWorkflowRun(String owner, String repo, int runId) async {
    await _dio.post('/repos/$owner/$repo/actions/runs/$runId/cancel');
  }

  Future<List<Map<String, dynamic>>> getWorkflows(
      String owner, String repo) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/actions/workflows',
      queryParameters: {'per_page': 50},
    );
    return List<Map<String, dynamic>>.from(res.data['workflows'] ?? []);
  }

  Future<void> dispatchWorkflow(
    String owner,
    String repo,
    Object workflowId,
    String ref, {
    Map<String, String>? inputs,
  }) async {
    await _dio.post(
      '/repos/$owner/$repo/actions/workflows/$workflowId/dispatches',
      data: {
        'ref': ref,
        if (inputs != null && inputs.isNotEmpty) 'inputs': inputs,
      },
    );
  }

  Future<void> deleteWorkflowRun(String owner, String repo, int runId) async {
    await _dio.delete('/repos/$owner/$repo/actions/runs/$runId');
  }

  Future<void> createBranch(
      String owner, String repo, String branch, String sha) async {
    await _dio.post('/repos/$owner/$repo/git/refs', data: {
      'ref': 'refs/heads/$branch',
      'sha': sha,
    });
  }

  Future<void> deleteBranch(String owner, String repo, String branch) async {
    await _dio.delete(
        '/repos/$owner/$repo/git/refs/heads/${Uri.encodeComponent(branch)}');
  }

  Future<Map<String, dynamic>> updateRepo(
      String owner, String repo, Map<String, dynamic> data) async {
    final res = await _dio.patch('/repos/$owner/$repo', data: data);
    return Map<String, dynamic>.from(res.data);
  }

  Future<void> deleteRepo(String owner, String repo) async {
    await _dio.delete('/repos/$owner/$repo');
  }

  Future<void> replaceTopics(
      String owner, String repo, List<String> topics) async {
    await _dio.put('/repos/$owner/$repo/topics', data: {'names': topics});
  }

  Future<List<Map<String, dynamic>>> getCollaborators(
      String owner, String repo) async {
    final res = await _dio.get('/repos/$owner/$repo/collaborators',
        queryParameters: {'per_page': 100});
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> addCollaborator(String owner, String repo, String username,
      {String permission = 'push'}) async {
    await _dio.put('/repos/$owner/$repo/collaborators/$username',
        data: {'permission': permission});
  }

  Future<void> removeCollaborator(
      String owner, String repo, String username) async {
    await _dio.delete('/repos/$owner/$repo/collaborators/$username');
  }

  Future<List<Map<String, dynamic>>> getPendingInvitations(
      String owner, String repo) async {
    final res = await _dio.get('/repos/$owner/$repo/invitations',
        queryParameters: {'per_page': 100});
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> cancelInvitation(
      String owner, String repo, int invitationId) async {
    await _dio.delete('/repos/$owner/$repo/invitations/$invitationId');
  }

  Future<List<Map<String, String>>> getIssueTemplates(
      String owner, String repo) async {
    try {
      final res = await _dio.get('/repos/$owner/$repo/contents/.github/ISSUE_TEMPLATE');
      if (res.data is! List) return const [];
      final out = <Map<String, String>>[];
      for (final item in res.data as List) {
        if (item is! Map) continue;
        final name = (item['name'] ?? '').toString();
        if (name == 'config.yml' || name == 'config.yaml') continue;
        if (!name.endsWith('.md') && !name.endsWith('.yml') && !name.endsWith('.yaml')) {
          continue;
        }
        try {
          final fileRes = await _dio.get('/repos/$owner/$repo/contents/${item['path']}');
          final raw = (fileRes.data['content'] ?? '').toString().replaceAll('\n', '');
          final text = utf8.decode(base64Decode(raw));
          out.add(_parseIssueTemplate(name, text));
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static Map<String, String> _parseIssueTemplate(String fileName, String text) {
    var title = fileName.replaceAll(RegExp(r'\.(md|ya?ml)$'), '');
    var about = '';
    var issueTitle = '';
    var body = text;
    if (text.startsWith('---')) {
      final end = text.indexOf('\n---', 3);
      if (end != -1) {
        final fm = text.substring(3, end);
        body = text.substring(end + 4).trimLeft();
        for (final line in fm.split('\n')) {
          final idx = line.indexOf(':');
          if (idx == -1) continue;
          final k = line.substring(0, idx).trim();
          final v = line.substring(idx + 1).trim().replaceAll(RegExp(r'''^["']|["']$'''), '');
          if (k == 'name' && v.isNotEmpty) title = v;
          if (k == 'about' && v.isNotEmpty) about = v;
          if (k == 'title' && v.isNotEmpty) issueTitle = v;
        }
      }
    } else if (fileName.endsWith('.yml') || fileName.endsWith('.yaml')) {
      for (final line in text.split('\n')) {
        final idx = line.indexOf(':');
        if (idx == -1) continue;
        final k = line.substring(0, idx).trim();
        final v = line.substring(idx + 1).trim().replaceAll(RegExp(r'''^["']|["']$'''), '');
        if (k == 'name' && v.isNotEmpty) title = v;
        if (k == 'description' && v.isNotEmpty) about = v;
        if (k == 'title' && v.isNotEmpty) issueTitle = v;
      }
    }
    return {
      'name': title,
      'about': about,
      'title': issueTitle,
      'body': body,
    };
  }

  Future<String?> getPrTemplate(String owner, String repo) async {
    for (final path in const [
      '.github/PULL_REQUEST_TEMPLATE.md',
      '.github/pull_request_template.md',
    ]) {
      try {
        final res = await _dio.get('/repos/$owner/$repo/contents/$path');
        final raw = (res.data['content'] ?? '').toString().replaceAll('\n', '');
        if (raw.isNotEmpty) return utf8.decode(base64Decode(raw));
      } catch (_) {}
    }
    return null;
  }

  static const gistsPerPage = 30;

  Future<List<Map<String, dynamic>>> getUserGists({int page = 1}) async {
    final res = await _dio.get('/gists',
        queryParameters: {'per_page': gistsPerPage, 'page': page});
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<void> starRepo(String owner, String repo) async {
    await _dio.put('/user/starred/$owner/$repo');
  }

  Future<List<Map<String, dynamic>>> getCommits(
    String owner,
    String repo, {
    String? sha,
    int page = 1,
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/commits',
      queryParameters: {
        if (sha != null) 'sha': sha,
        'per_page': 30,
        'page': page
      },
    );
    return List<Map<String, dynamic>>.from(res.data);
  }

  /// Latest 30 commits that touched [path]. Renames are not followed.
  Future<List<Map<String, dynamic>>> getFileHistory(
      String owner, String repo, String path,
      {String? ref}) async {
    final res = await _dio.get('/repos/$owner/$repo/commits', queryParameters: {
      'path': path,
      if (ref != null) 'sha': ref,
      'per_page': 30,
    });
    return List<Map<String, dynamic>>.from(res.data);
  }

  /// One file's patch in a commit; empty when GitHub sends none.
  Future<String> getCommitPatch(
      String owner, String repo, String sha, String path) async {
    final res = await _dio.get('/repos/$owner/$repo/commits/$sha');
    for (final file in res.data['files'] as List? ?? const []) {
      if (file['filename'] == path) return (file['patch'] ?? '').toString();
    }
    return '';
  }

  /// Blame ranges. GraphQL, so it needs a token.
  Future<List<Map<String, dynamic>>> getBlame(
      String owner, String repo, String path,
      {String? ref}) async {
    final data = await _graphql(r"""
      query($owner: String!, $repo: String!, $ref: String!, $path: String!) {
        repository(owner: $owner, name: $repo) {
          object(expression: $ref) { ... on Commit {
            blame(path: $path) { ranges {
              startingLine endingLine
              commit { oid abbreviatedOid messageHeadline author { name } }
            } }
          } }
        }
      }""",
        {'owner': owner, 'repo': repo, 'ref': ref ?? 'HEAD', 'path': path});
    return _decodeList(data['repository']?['object']?['blame']?['ranges'] ?? []);
  }

  Future<List<Map<String, dynamic>>> getStarred({int page = 1}) async {
    final res = await _dio.get('/user/starred',
        queryParameters: {'sort': 'updated', 'per_page': 50, 'page': page});
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getReleases(
    String owner,
    String repo, {
    int page = 1,
  }) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/releases',
      queryParameters: {'per_page': 30, 'page': page},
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

  Future<List<Map<String, dynamic>>> searchIssues(String query,
      {int page = 1}) async {
    final res = await _dio.get(
      '/search/issues',
      queryParameters: {'q': query, 'per_page': 30, 'page': page},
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
    bool draft = false,
  }) async {
    await _dio.post(
      '/repos/$owner/$repo/pulls',
      data: {
        'title': title,
        'head': head,
        'base': base,
        'body': body,
        if (draft) 'draft': true,
      },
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
    String? commitId,
    List<Map<String, dynamic>> comments = const [],
  }) async {
    await _dio.post(
      '/repos/$owner/$repo/pulls/$prNumber/reviews',
      data: {
        'event': event,
        if (body.isNotEmpty) 'body': body,
        if (commitId != null) 'commit_id': commitId,
        if (comments.isNotEmpty) 'comments': comments,
      },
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

  /// Like [getLatestRelease] but reports failures, so a caller can tell
  /// "no release yet" (null) from "could not reach GitHub" (throws).
  Future<Map<String, dynamic>?> fetchLatestRelease(
      String owner, String repo) async {
    try {
      final res = await _dio.get('/repos/$owner/$repo/releases/latest');
      return Map<String, dynamic>.from(res.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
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
          String owner, String repo, int number) =>
      _withDisk<Map<String, dynamic>>('issue_${owner}_${repo}_$number',
          () async {
        final res = await _dio.get('/repos/$owner/$repo/issues/$number');
        return Map<String, dynamic>.from(res.data);
      }, (raw) => Map<String, dynamic>.from(raw as Map));

  Future<List<Map<String, dynamic>>> getIssueComments(
      String owner, String repo, int number) =>
      _listWithDisk('issue_comments_${owner}_${repo}_$number', () async {
        final res = await _dio.get(
            '/repos/$owner/$repo/issues/$number/comments',
            queryParameters: {'per_page': 100});
        return List<Map<String, dynamic>>.from(res.data);
      });

  Future<void> addIssueComment(
      String owner, String repo, int number, String body) async {
    await _dio.post('/repos/$owner/$repo/issues/$number/comments',
        data: {'body': body});
  }

  Future<void> updateIssue(String owner, String repo, int number,
      {String? state, List<String>? labels, List<String>? assignees}) async {
    await _dio.patch('/repos/$owner/$repo/issues/$number', data: {
      if (state != null) 'state': state,
      if (labels != null) 'labels': labels,
      if (assignees != null) 'assignees': assignees,
    });
  }

  Future<Map<String, dynamic>> getPull(
      String owner, String repo, int number) async {
    final res = await _dio.get('/repos/$owner/$repo/pulls/$number');
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> compareRefs(
      String owner, String repo, String base, String head) async {
    final res = await _dio.get('/repos/$owner/$repo/compare/${_encodePath(base)}...${_encodePath(head)}');
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> createRelease(
    String owner,
    String repo, {
    required String tagName,
    required String name,
    String body = '',
    bool prerelease = false,
    bool draft = false,
  }) async {
    final res = await _dio.post('/repos/$owner/$repo/releases', data: {
      'tag_name': tagName,
      'name': name,
      'body': body,
      'prerelease': prerelease,
      'draft': draft,
    });
    return Map<String, dynamic>.from(res.data);
  }

  /// Auto-generate release notes using GitHub's release notes API.
  Future<Map<String, dynamic>> generateReleaseNotes(
    String owner,
    String repo, {
    required String tagName,
    String? targetCommitish,
    String? previousTagName,
  }) async {
    final res = await _dio.post(
      '/repos/$owner/$repo/releases/generate-notes',
      data: {
        'tag_name': tagName,
        if (targetCommitish != null && targetCommitish.isNotEmpty)
          'target_commitish': targetCommitish,
        if (previousTagName != null && previousTagName.isNotEmpty)
          'previous_tag_name': previousTagName,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }

  /// Update an existing release (tag, title, notes, draft/prerelease flags).
  Future<Map<String, dynamic>> updateRelease(
    String owner,
    String repo,
    int releaseId, {
    String? tagName,
    String? name,
    String? body,
    bool? prerelease,
    bool? draft,
  }) async {
    final res = await _dio.patch(
      '/repos/$owner/$repo/releases/$releaseId',
      data: {
        if (tagName != null) 'tag_name': tagName,
        if (name != null) 'name': name,
        if (body != null) 'body': body,
        if (prerelease != null) 'prerelease': prerelease,
        if (draft != null) 'draft': draft,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }

  /// Upload a binary asset to an existing GitHub release.
  Future<Map<String, dynamic>> uploadReleaseAsset(
    String owner,
    String repo,
    int releaseId, {
    required String fileName,
    required List<int> bytes,
    String contentType = 'application/octet-stream',
  }) async {
    final url =
        'https://uploads.github.com/repos/$owner/$repo/releases/$releaseId/assets?name=${Uri.encodeQueryComponent(fileName)}';
    final res = await _dio.post(
      url,
      data: Stream.fromIterable([bytes]),
      options: Options(
        headers: {
          'Content-Type': contentType,
          'Content-Length': bytes.length,
        },
      ),
    );
    return Map<String, dynamic>.from(res.data);
  }

  /// Get repository GitHub Actions workflow permissions.
  Future<Map<String, dynamic>> getWorkflowPermissions(
    String owner,
    String repo,
  ) async {
    final res = await _dio.get('/repos/$owner/$repo/actions/permissions/workflow');
    return Map<String, dynamic>.from(res.data);
  }

  /// Update repository GitHub Actions workflow permissions.
  Future<void> updateWorkflowPermissions(
    String owner,
    String repo, {
    required String defaultWorkflowPermissions,
    required bool canApprovePullRequestReviews,
  }) async {
    await _dio.put(
      '/repos/$owner/$repo/actions/permissions/workflow',
      data: {
        'default_workflow_permissions': defaultWorkflowPermissions,
        'can_approve_pull_request_reviews': canApprovePullRequestReviews,
      },
    );
  }

  Future<List<Map<String, dynamic>>> getTimeline(
      String owner, String repo, int number) async {
    final res = await _dio.get(
      '/repos/$owner/$repo/issues/$number/timeline',
      queryParameters: {'per_page': 100},
      options: Options(headers: {'Accept': 'application/vnd.github.mockingbird-preview+json'}),
    );
    return (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getClosers(
      String owner, String repo, int number) async {
    final data = await _graphql(r'''
      query($o: String!, $r: String!, $n: Int!) {
        repository(owner: $o, name: $r) {
          issue(number: $n) {
            timelineItems(itemTypes: [CLOSED_EVENT], first: 10) {
              nodes {
                ... on ClosedEvent {
                  createdAt
                  closer {
                    ... on PullRequest { number }
                    ... on Commit { abbreviatedOid }
                  }
                }
              }
            }
          }
        }
      }''', {'o': owner, 'r': repo, 'n': number});
    final nodes = data['repository']?['issue']?['timelineItems']?['nodes'] as List? ?? const [];
    return nodes.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<String> getPrHeadSha(String owner, String repo, int number) async {
    final res = await _dio.get('/repos/$owner/$repo/pulls/$number');
    return res.data['head']['sha'].toString();
  }

  Future<Map<String, dynamic>> getRepo(String owner, String repo) =>
      _withDisk<Map<String, dynamic>>('repo_${owner}_$repo', () async {
        final res = await _dio.get('/repos/$owner/$repo');
        return Map<String, dynamic>.from(res.data);
      }, (raw) => Map<String, dynamic>.from(raw as Map));

  /// A user or an organisation.
  Future<Map<String, dynamic>> getUser(String login) async {
    final res = await _dio.get('/users/${Uri.encodeComponent(login)}');
    return Map<String, dynamic>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getUserPublicRepos(String login) async {
    final res = await _dio.get(
        '/users/${Uri.encodeComponent(login)}/repos',
        queryParameters: {'sort': 'pushed', 'per_page': 30});
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getOrgRepos(String org) async {
    final res = await _dio.get('/orgs/${Uri.encodeComponent(org)}/repos',
        queryParameters: {'sort': 'pushed', 'per_page': 30});
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<Map<String, dynamic>> getRun(
      String owner, String repo, String runId) async {
    final res = await _dio.get('/repos/$owner/$repo/actions/runs/$runId');
    return Map<String, dynamic>.from(res.data);
  }

  /// The full commit, with changed files and their patches.
  Future<Map<String, dynamic>> getCommit(
      String owner, String repo, String sha) async {
    final res = await _dio.get('/repos/$owner/$repo/commits/$sha');
    return Map<String, dynamic>.from(res.data);
  }

  /// A release by tag, or the latest one when [tag] is 'latest'.
  Future<Map<String, dynamic>> getRelease(
      String owner, String repo, String tag) async {
    final path = tag == 'latest'
        ? '/repos/$owner/$repo/releases/latest'
        : '/repos/$owner/$repo/releases/tags/${_encodePath(tag)}';
    final res = await _dio.get(path);
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> getGist(String id) async {
    final res = await _dio.get('/gists/${Uri.encodeComponent(id)}');
    return Map<String, dynamic>.from(res.data);
  }

  Future<void> followUser(String login) async {
    await _dio.put('/user/following/$login');
  }

  Future<void> watchRepo(String owner, String repo) async {
    await _dio.put('/repos/$owner/$repo/subscription',
        data: {'subscribed': true});
  }

  Future<void> forkRepo(String owner, String repo) async {
    await _dio.post('/repos/$owner/$repo/forks');
  }

  Future<void> markThreadDone(String threadId) async {
    await _dio.delete('/notifications/threads/$threadId');
    _cache.invalidatePrefix('notifications_');
  }

  Future<void> muteThread(String threadId) async {
    await _dio.put('/notifications/threads/$threadId/subscription',
        data: {'ignored': true});
    _cache.invalidatePrefix('notifications_');
  }

  Future<Map<String, dynamic>> _graphql(String query,
      [Map<String, dynamic> variables = const {}]) async {
    final res = await _dio
        .post(
        // Enterprise serves GraphQL beside, not under, /api/v3.
        _dio.options.baseUrl == defaultApi
            ? '/graphql'
            : _dio.options.baseUrl.replaceFirst('/api/v3', '/api/graphql'),
        data: {'query': query, 'variables': variables});
    final errors = res.data['errors'] as List?;
    if (errors != null && errors.isNotEmpty) {
      throw Exception(errors.first['message']);
    }
    return Map<String, dynamic>.from(res.data['data']);
  }

  Future<Map<String, dynamic>> getPinnedAndContributions() async {
    final data = await _graphql(r"""
      query { viewer {
        pinnedItems(first: 6, types: REPOSITORY) {
          nodes { ... on Repository { nameWithOwner stargazerCount url } }
        }
        contributionsCollection { contributionCalendar {
          totalContributions
          weeks { contributionDays { contributionCount } }
        } }
      } }""");
    return Map<String, dynamic>.from(data['viewer']);
  }

  Future<List<LinkItem>> getMilestones(String owner, String repo) async {
    final res = await _dio.get('/repos/$owner/$repo/milestones');
    return [
      for (final m in res.data as List)
        (
          title: m['title'].toString(),
          subtitle: '${m['open_issues']} open, ${m['closed_issues']} closed',
          url: m['html_url'].toString(),
        )
    ];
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
    // Keep each file's mode, so scripts stay executable.
    final modes = <String, String>{};
    try {
      final old = await _dio.get('$base/git/trees/${commit.data['tree']['sha']}',
          queryParameters: {'recursive': '1'});
      for (final e in old.data['tree'] as List) {
        if (e['type'] == 'blob') modes['${e['path']}'] = '${e['mode']}';
      }
    } catch (_) {
      // Fall back to a normal file.
    }
    final tree = <Map<String, dynamic>>[];
    for (final file in files.entries) {
      final blob = await _dio.post('$base/git/blobs', data: {
        'content': base64Encode(file.value),
        'encoding': 'base64',
      });
      tree.add({
        'path': file.key,
        'mode': modes[file.key] ?? '100644',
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
}
