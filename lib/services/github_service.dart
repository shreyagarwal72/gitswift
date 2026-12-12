import 'package:dio/dio.dart';

class GitHubService {
  final Dio _dio;

  GitHubService({String? token})
      : _dio = Dio(
          BaseOptions(
            baseUrl: 'https://api.github.com',
            headers: {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2026-03-10',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
          ),
        );

  Future<Map<String, dynamic>> getAuthenticatedUser() async {
    final res = await _dio.get('/user');
    return Map<String, dynamic>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> getUserRepos({int perPage = 15}) async {
    final res = await _dio.get(
      '/user/repos',
      queryParameters: {'sort': 'updated', 'per_page': perPage},
    );
    return List<Map<String, dynamic>>.from(res.data);
  }

  Future<List<Map<String, dynamic>>> searchRepos(String query) async {
    final res = await _dio.get(
      '/search/repositories',
      queryParameters: {'q': query, 'sort': 'stars', 'per_page': 15},
    );
    return List<Map<String, dynamic>>.from(res.data['items']);
  }
}
