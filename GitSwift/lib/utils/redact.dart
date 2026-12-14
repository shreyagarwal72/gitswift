/// Best-effort removal of credentials before text leaves the device.
library;

const _mask = '[REDACTED]';

final _whole = <RegExp>[
  RegExp(r'-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?(-----END [A-Z ]*PRIVATE KEY-----|$)'),
  RegExp(r'gh[pousr]_[A-Za-z0-9]{20,}'),
  RegExp(r'github_pat_[A-Za-z0-9_]{20,}'),
  RegExp(r'\bsk-[A-Za-z0-9_\-]{16,}'),
  RegExp(r'\bgsk_[A-Za-z0-9]{20,}'),
  RegExp(r'AIza[0-9A-Za-z_\-]{30,}'),
  RegExp(r'\bAKIA[0-9A-Z]{16}\b'),
  RegExp(r'\bxox[abprs]-[A-Za-z0-9\-]{10,}'),
  RegExp(r'\beyJ[A-Za-z0-9_\-]{8,}\.[A-Za-z0-9_\-]{8,}\.[A-Za-z0-9_\-]{8,}'),
];

/// `password = "..."`, `API_KEY: '...'`. Only quoted values, so ordinary code
/// such as `token = readToken()` is left alone.
final _assigned = RegExp(
  r'''((?:password|passwd|secret|token|api[_\-]?key)["']?\s*[:=]\s*)(["'])[^"'\s]{8,}\2''',
  caseSensitive: false,
);

/// `https://user:pass@host`
final _urlAuth = RegExp(r'(://[^/\s:@]+:)[^/\s@]+@');

String redactSecrets(String text) {
  var out = text;
  for (final p in _whole) {
    out = out.replaceAll(p, _mask);
  }
  out = out.replaceAllMapped(_assigned, (m) => '${m[1]}${m[2]}$_mask${m[2]}');
  return out.replaceAllMapped(_urlAuth, (m) => '${m[1]}$_mask@');
}
