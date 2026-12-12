/// First github.com link in shared text, if any.
Uri? githubLink(String text) {
  final match =
      RegExp(r'https://(?:www\.)?github\.com/[\w.-]+/[\w.-]+[^\s]*')
          .firstMatch(text);
  if (match == null) return null;
  return Uri.tryParse(match[0]!.replaceFirst(RegExp(r'[.,;:!?)\]]+$'), ''));
}
