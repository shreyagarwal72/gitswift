import 'pr_checks.dart';
import 'redact.dart';

/// The text a pull request summary is made from. Each section has its own
/// budget so a long description cannot push the diff out. Text is redacted
/// before it is cut, so a cut never leaves half a secret behind.
String buildPrContext({
  required List<Map<String, dynamic>> files,
  String description = '',
  List<Map<String, dynamic>> commits = const [],
  PrChecks? checks,
}) {
  String cut(String s, int max) =>
      s.length > max ? '${s.substring(0, max)}…' : s;
  final b = StringBuffer();

  final d = redactSecrets(description.trim());
  if (d.isNotEmpty) b.writeln('## Description\n${cut(d, 2000)}\n');

  if (commits.isNotEmpty) {
    b.writeln('## Commits (${commits.length})');
    for (final c in commits.reversed.take(20)) {
      final message = (c['commit']?['message'] ?? '').toString();
      final first = redactSecrets(message).split('\n').first;
      b.writeln('- ${cut(first, 100)}');
    }
    b.writeln();
  }

  if (checks != null && checks.items.isNotEmpty) {
    b.writeln('## CI: ${checks.summary}');
    for (final i in checks.items
        .where((i) => i.state == CheckState.failure)
        .take(10)) {
      b.writeln('- failing: ${cut(i.name, 80)}');
    }
    b.writeln();
  }

  b.writeln('## ${files.length} files changed');
  for (final f in files.take(40)) {
    b.writeln(
        '- ${f['filename']} (+${f['additions'] ?? 0} -${f['deletions'] ?? 0})');
  }

  var budget = 5000;
  for (final f in files) {
    if (budget <= 0) break;
    final patch = redactSecrets((f['patch'] ?? '').toString());
    if (patch.isEmpty) continue;
    final part = cut(patch, budget < 1200 ? budget : 1200);
    b.writeln('\n### ${f['filename']}\n$part');
    budget -= part.length;
  }
  return b.toString();
}
