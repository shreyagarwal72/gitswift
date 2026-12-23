/// Kind of GitHub page represented by a native [WorkspaceTab].
enum WorkspaceTabKind {
  repo,
  code,
  issues,
  issue,
  pulls,
  pull,
  actions,
  projects,
  wiki,
  insights,
  releases,
  settings,
}

/// Represents a single open tab inside GitSwift's native GitHub web-style
/// workspace.
class WorkspaceTab {
  final String id;
  final String title;
  final WorkspaceTabKind kind;
  final String owner;
  final String repo;
  final String? ref;
  final String? path;
  final int? number;
  final bool useWebView;

  const WorkspaceTab({
    required this.id,
    required this.title,
    required this.kind,
    required this.owner,
    required this.repo,
    this.ref,
    this.path,
    this.number,
    this.useWebView = false,
  });

  String get fullName => '$owner/$repo';

  /// Builds the canonical GitHub web URL for this tab.
  Uri toGithubUrl({String host = 'github.com'}) {
    final base = 'https://$host/$owner/$repo';
    final seg = switch (kind) {
      WorkspaceTabKind.repo => '',
      WorkspaceTabKind.code => path != null && path!.isNotEmpty
          ? '/blob/${ref ?? 'HEAD'}/$path'
          : (ref != null && ref!.isNotEmpty ? '/tree/$ref' : ''),
      WorkspaceTabKind.issues => '/issues',
      WorkspaceTabKind.issue => number != null ? '/issues/$number' : '/issues',
      WorkspaceTabKind.pulls => '/pulls',
      WorkspaceTabKind.pull => number != null ? '/pull/$number' : '/pulls',
      WorkspaceTabKind.actions => '/actions',
      WorkspaceTabKind.projects => '/projects',
      WorkspaceTabKind.wiki => '/wiki',
      WorkspaceTabKind.insights => '/pulse',
      WorkspaceTabKind.releases => '/releases',
      WorkspaceTabKind.settings => '/settings',
    };
    return Uri.parse('$base$seg');
  }

  WorkspaceTab copyWith({
    String? id,
    String? title,
    WorkspaceTabKind? kind,
    String? owner,
    String? repo,
    String? ref,
    String? path,
    int? number,
    bool? useWebView,
  }) =>
      WorkspaceTab(
        id: id ?? this.id,
        title: title ?? this.title,
        kind: kind ?? this.kind,
        owner: owner ?? this.owner,
        repo: repo ?? this.repo,
        ref: ref ?? this.ref,
        path: path ?? this.path,
        number: number ?? this.number,
        useWebView: useWebView ?? this.useWebView,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind.name,
        'owner': owner,
        'repo': repo,
        if (ref != null) 'ref': ref,
        if (path != null) 'path': path,
        if (number != null) 'number': number,
        'useWebView': useWebView,
      };

  factory WorkspaceTab.fromJson(Map<String, dynamic> json) => WorkspaceTab(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        kind: WorkspaceTabKind.values.firstWhere(
          (k) => k.name == json['kind'],
          orElse: () => WorkspaceTabKind.repo,
        ),
        owner: (json['owner'] ?? '').toString(),
        repo: (json['repo'] ?? '').toString(),
        ref: json['ref']?.toString(),
        path: json['path']?.toString(),
        number: json['number'] is int ? json['number'] as int : null,
        useWebView: json['useWebView'] == true,
      );
}
