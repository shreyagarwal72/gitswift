/// Classic-token scopes GitSwift uses.
const requiredScopes = [
  'repo', 'workflow', 'notifications', 'read:user', 'read:org', 'gist',
];

/// Broader scopes that include a required one.
const _includedIn = {
  'notifications': ['repo'],
  'read:user': ['user'],
  'read:org': ['write:org', 'admin:org'],
};

/// Null when GitHub sent no scope header (fine-grained and app tokens).
List<String>? missingScopes(String? header) {
  if (header == null) return null;
  final have = header.split(',').map((s) => s.trim()).toSet();
  return [
    for (final scope in requiredScopes)
      if (!have.contains(scope) &&
          !(_includedIn[scope] ?? const <String>[]).any(have.contains))
        scope,
  ];
}

/// GitHub website for an API base (github.com or Enterprise).
String webBaseOf(String apiBase) => apiBase == 'https://api.github.com'
    ? 'https://github.com'
    : apiBase.replaceFirst(RegExp(r'/api/v3/?$'), '');
