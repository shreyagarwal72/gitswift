import 'package:dio/dio.dart';
import 'cache_service.dart';

class GitHubService {
  final Dio _dio;
  final CacheService _cache;

  GitHubService({String? token, CacheService? cache})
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
        );

  Future<Map<String, dynamic>> getAuthenticatedUser({bool refresh = false}) async {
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
    int perPage = 15,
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
      queryParameters: {'q': query, 'sort': 'stars', 'per_page': 15},
    );
    final data = List<Map<String, dynamic>>.from(res.data['items']);
    _cache.set(key, data, ttl: const Duration(minutes: 2));
    return data;
  }

  void clearSessionCache() => _cache.clear();
}
