class RepoItem {
  final String name;
  final String owner;
  final String description;
  final String language;
  final int stars;
  final int forks;
  final String updatedAt;

  const RepoItem({
    required this.name,
    required this.owner,
    required this.description,
    required this.language,
    required this.stars,
    this.forks = 0,
    this.updatedAt = '2h ago',
  });

  String get fullName => '$owner/$name';
}

enum ActivityType { merged, pullRequest, issue }

class ActivityItem {
  final String title;
  final String repo;
  final String timeAgo;
  final ActivityType type;

  const ActivityItem({
    required this.title,
    required this.repo,
    required this.timeAgo,
    required this.type,
  });
}
