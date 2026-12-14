import 'package:flutter/widgets.dart';
import 'package:markdown/markdown.dart' as md;
import 'brightness.dart';
import 'gs_html.dart';
import 'tokens.dart';

/// Resolves `<picture>` elements by picking the `<source>` matching
/// `prefers-color-scheme: dark` or `light`, placing its `srcset` into `<img>`.
String resolvePictures(String html, bool dark) {
  final targetScheme = dark ? 'dark' : 'light';
  final pictureRegex = RegExp(
    r'<picture\b[^>]*>([\s\S]*?)<\/picture>',
    caseSensitive: false,
  );

  return html.replaceAllMapped(pictureRegex, (match) {
    final inner = match.group(1) ?? '';
    final sourceRegex = RegExp(r'<source\b([^>]*)>', caseSensitive: false);
    String? matchedSrc;

    for (final s in sourceRegex.allMatches(inner)) {
      final attrs = s.group(1) ?? '';
      final mediaMatch = RegExp(
        r'''media\s*=\s*["']([^"']*)["']''',
        caseSensitive: false,
      ).firstMatch(attrs);
      final media = mediaMatch?.group(1) ?? '';
      if (media.contains('prefers-color-scheme') &&
          media.contains(targetScheme)) {
        final srcsetMatch = RegExp(
          r'''srcset\s*=\s*["']([^"']*)["']''',
          caseSensitive: false,
        ).firstMatch(attrs);
        if (srcsetMatch != null) {
          matchedSrc = srcsetMatch.group(1)?.split(',').first.trim().split(' ').first;
          break;
        }
      }
    }

    final imgMatch = RegExp(r'<img\b([^>]*)>', caseSensitive: false).firstMatch(inner);
    if (imgMatch == null) return '';

    final imgAttrs = imgMatch.group(1) ?? '';
    if (matchedSrc == null || matchedSrc.isEmpty) {
      return '<img$imgAttrs>';
    }

    if (RegExp(r'''src\s*=\s*["'][^"']*["']''', caseSensitive: false)
        .hasMatch(imgAttrs)) {
      final updated = imgAttrs.replaceFirst(
        RegExp(r'''src\s*=\s*["'][^"']*["']''', caseSensitive: false),
        'src="$matchedSrc"',
      );
      return '<img$updated>';
    }
    return '<img src="$matchedSrc"$imgAttrs>';
  });
}

class ReadmeView extends StatelessWidget {
  final String markdown;
  final String owner;
  final String repo;
  final String branch;
  final String? token;

  const ReadmeView({
    super.key,
    required this.markdown,
    required this.owner,
    required this.repo,
    this.branch = 'main',
    this.token,
  });

  String _preprocessMarkdown(String input, bool isDark) {
    var out = resolvePictures(input, isDark);
    out = out.replaceAllMapped(
      RegExp(r'^[ \t]{4,}(<(?:picture|source|img|div|p|table|tr|td|th|a|br|hr|/picture|/div|/p|/table|/tr|/td|/th|/a)\b)',
          multiLine: true, caseSensitive: false),
      (m) => m.group(1)!,
    );
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = GsBrightness.of(context) == Brightness.dark;
    final preprocessed = _preprocessMarkdown(markdown, isDark);
    final rawHtml = md.markdownToHtml(
      preprocessed,
      extensionSet: md.ExtensionSet.gitHubWeb,
      encodeHtml: false,
    );
    final html = resolvePictures(rawHtml, isDark);
    return GsHtml(
      html: html,
      baseUrl: Uri.parse(
        'https://raw.githubusercontent.com/$owner/$repo/$branch/',
      ),
      token: token,
      linkColor: isDark ? const Color(0xFFFB923C) : const Color(0xFFC2410C),
      textStyle: const TextStyle(fontSize: Gs.fsBody, height: 1.5),
    );
  }
}
