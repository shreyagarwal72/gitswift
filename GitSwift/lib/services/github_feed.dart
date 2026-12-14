import 'github_service.dart';

/// Home activity feed. GitHub keeps at most 300 events per user.
extension GitHubFeed on GitHubService {
  static const perPage = 30;
  static const maxPages = 10;

  Future<List<Map<String, dynamic>>> getReceivedEvents(String login,
      {int page = 1}) async {
    final res = await http.get(
      '/users/${Uri.encodeComponent(login)}/received_events',
      queryParameters: {'per_page': perPage, 'page': page},
    );
    return [
      for (final e in res.data as List) Map<String, dynamic>.from(e as Map),
    ];
  }
}
