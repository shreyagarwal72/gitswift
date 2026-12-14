import 'package:flutter/widgets.dart';
import 'gs_html.dart';

/// Markdown body styled only from GitSwift tokens. The `markdown` package
/// turns it into HTML and [GsHtml] draws it, so no Material widget or theme
/// is involved. Links, code blocks, tables, images and task lists are kept.
class GsMarkdown extends StatelessWidget {
  final String data;
  final bool selectable;
  final void Function(String text, String? href, String title)? onTapLink;

  const GsMarkdown({
    super.key,
    required this.data,
    this.selectable = false,
    this.onTapLink,
  });

  @override
  Widget build(BuildContext context) => GsHtml(
        html: GsMarkdownHtml.convert(data),
        selectable: selectable,
        onTapUrl: (url) async => onTapLink?.call('', url, ''),
      );
}
