import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import 'colors.dart';
import 'tokens.dart';

/// Markdown body styled only from GitSwift tokens, so it never depends on a
/// Material theme being in the tree.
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
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final p = g.body.copyWith(height: 1.5);
    TextStyle h(double size) => TextStyle(
        fontSize: size, fontWeight: FontWeight.w800, color: g.text, height: 1.3);
    final codeStyle = g.code.copyWith(backgroundColor: g.sunken);
    return MarkdownBody(
      data: data,
      selectable: selectable,
      onTapLink: onTapLink,
      styleSheet: MarkdownStyleSheet(
        p: p,
        a: p.copyWith(
            color: g.accentText, decoration: TextDecoration.underline),
        em: p.copyWith(fontStyle: FontStyle.italic),
        strong: p.copyWith(fontWeight: FontWeight.w700),
        del: p.copyWith(decoration: TextDecoration.lineThrough),
        h1: h(Gs.fsLarge),
        h2: h(Gs.fsLead + 2),
        h3: h(Gs.fsHeading),
        h4: h(Gs.fsBody),
        h5: h(Gs.fsBody),
        h6: h(Gs.fsSub),
        listBullet: p,
        checkbox: p,
        code: codeStyle,
        blockquote: p.copyWith(color: g.muted),
        tableHead: p.copyWith(fontWeight: FontWeight.w700),
        tableBody: p,
        codeblockPadding: const EdgeInsets.all(12),
        codeblockDecoration: BoxDecoration(
            color: g.sunken, borderRadius: BorderRadius.circular(12)),
        blockquotePadding: const EdgeInsets.only(left: 12),
        blockquoteDecoration: BoxDecoration(
            border: Border(left: BorderSide(color: g.muted, width: 3))),
        horizontalRuleDecoration: BoxDecoration(
            border: Border(top: BorderSide(color: g.muted, width: 1))),
        tableBorder: TableBorder.all(color: g.muted, width: 0.5),
        tableCellsPadding: const EdgeInsets.all(6),
      ),
    );
  }
}
