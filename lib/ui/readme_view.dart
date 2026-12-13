import 'code_theme.dart';
import '../theme/app_theme.dart';
import '../services/link_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';
import 'tokens.dart';
import 'components.dart';
import 'icons.dart';
import 'shell.dart';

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

class _AuthWidgetFactory extends WidgetFactory {
  final String? token;

  _AuthWidgetFactory(this.token);

  @override
  Widget? buildImageWidget(BuildTree tree, ImageSource src) {
    final url = src.url;
    if (url.startsWith('http')) {
      return Builder(
        builder: (context) => GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              gsRoute(
                _ImageZoomScreen(
                  url: url,
                  headers: token != null && token!.isNotEmpty
                      ? {'Authorization': 'Bearer $token'}
                      : null,
                ),
              ),
            );
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width - 32,
            ),
            child: url.toLowerCase().contains('.svg') ||
                    url.toLowerCase().contains('img.shields.io')
                ? SvgPicture.network(
                    url,
                    headers: token != null && token!.isNotEmpty
                        ? {'Authorization': 'Bearer $token'}
                        : null,
                    fit: BoxFit.contain,
                    placeholderBuilder: (_) => const SizedBox.shrink(),
                  )
                : Image.network(
                    url,
                    headers: token != null && token!.isNotEmpty
                        ? {'Authorization': 'Bearer $token'}
                        : null,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
          ),
        ),
      );
    }
    return super.buildImageWidget(tree, src);
  }
}

class _ImageZoomScreen extends StatelessWidget {
  final String url;
  final Map<String, String>? headers;

  const _ImageZoomScreen({required this.url, this.headers});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Gs.obsidian,
      body: Stack(
        children: [
          Center(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.network(url, headers: headers),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: GsIconButton(GsGlyph.back,
                  label: 'Back',
                  color: Colors.white,
                  onTap: () => Navigator.maybePop(context)),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeBlock extends StatelessWidget {
  final String source;
  final String language;
  const _CodeBlock(this.source, this.language);

  @override
  Widget build(BuildContext context) {
    final colors = CodeColors.of(context);
    final lines = source.trimRight().split('\n');
    final tokens = tokenize(lines, languageOf('x.$language'));
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: Gs.s),
      padding: const EdgeInsets.all(Gs.m),
      decoration: BoxDecoration(
          color: colors.background, borderRadius: BorderRadius.circular(12)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text.rich(
          TextSpan(children: [
            for (var i = 0; i < lines.length; i++) ...[
              if (i > 0) const TextSpan(text: '\n'),
              codeSpan(lines[i], tokens[i], colors),
            ],
          ]),
          style: TextStyle(
              fontFamily: AppTheme.monoFont,
              fontSize: Gs.fsSub,
              height: 1.5,
              color: colors.plain),
        ),
      ),
    );
  }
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final preprocessed = _preprocessMarkdown(markdown, isDark);
    final rawHtml = md.markdownToHtml(
      preprocessed,
      extensionSet: md.ExtensionSet.gitHubWeb,
      encodeHtml: false,
    );
    final html = resolvePictures(rawHtml, isDark);
    final linkColor = isDark ? '#FB923C' : '#C2410C';
    final textColor = isDark ? '#FFFFFF' : '#121212';
    final codeBg = isDark ? '#1E1E1E' : '#F5F6F8';

    return HtmlWidget(
      html,
      baseUrl: Uri.parse(
        'https://raw.githubusercontent.com/$owner/$repo/$branch/',
      ),
      factoryBuilder: () => _AuthWidgetFactory(token),
      customWidgetBuilder: (element) {
        if (element.localName != 'pre') return null;
        final classes = element.children.isEmpty
            ? element.className
            : element.children.first.className;
        final name = RegExp(r'language-([\w+#-]+)').firstMatch(classes)?.group(1);
        return _CodeBlock(element.text.replaceAll('\t', '    '), name ?? 'txt');
      },
      textStyle: TextStyle(
        color: isDark ? Colors.white : Gs.obsidian,
        fontSize: Gs.fsBody,
        height: 1.5,
      ),
      customStylesBuilder: (element) {
        if (element.localName == 'a') {
          return {'color': linkColor, 'text-decoration': 'none'};
        }
        if (element.localName == 'code' || element.localName == 'pre') {
          return {
            'font-family': AppTheme.monoFont,
            'font-size': '13px',
            'background-color': codeBg,
            'color': textColor,
            'padding': '6px',
          };
        }
        if (element.localName == 'table') {
          return {'display': 'block', 'overflow-x': 'auto'};
        }
        return null;
      },
      onTapUrl: (url) async {
        if (url.startsWith('#')) return true;
        final uri = Uri.tryParse(url);
        if (uri == null || !uri.hasScheme) return true;
        if (uri.scheme == 'https' || uri.scheme == 'http') {
          openLink(url);
        } else {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        return true;
      },
    );
  }
}
