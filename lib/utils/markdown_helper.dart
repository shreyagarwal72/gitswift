/// Cleans common GitHub README HTML tags so flutter_markdown_plus renders
/// them cleanly instead of displaying literal `<br/>` or `<div>` tags.
String cleanGitHubMarkdown(String raw) {
  var md = raw;
  md = md.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
  md = md.replaceAll(RegExp(r'</?(div|p|center|span)[^>]*>', caseSensitive: false), '\n');
  md = md.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return md.trim();
}
