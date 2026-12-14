import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:markdown/markdown.dart' as md;
import '../services/link_router.dart';
import '../theme/app_theme.dart';
import 'code_theme.dart';
import 'colors.dart';
import 'components.dart';
import 'icons.dart';
import 'shell.dart';
import 'surface.dart';
import 'text_input.dart';
import 'tokens.dart';

/// Default handler for links in rendered content: http and https links go
/// through the app's link router, everything else is ignored.
Future<void> openHtmlLink(String url) async {
  if (url.startsWith('#')) return;
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return;
  if (uri.scheme == 'https' || uri.scheme == 'http') openLink(url);
}

/// Renders an HTML fragment without Material: headings, paragraphs, inline
/// styles, links, lists with task checkboxes, highlighted code blocks, block
/// quotes, tables, images (also SVG and data URIs), rules and `<details>`.
class GsHtml extends StatefulWidget {
  final String html;
  final Uri? baseUrl;
  final String? token;
  final bool selectable;
  final Future<void> Function(String url)? onTapUrl;
  final TextStyle? textStyle;
  final Color? linkColor;

  const GsHtml({
    super.key,
    required this.html,
    this.baseUrl,
    this.token,
    this.selectable = false,
    this.onTapUrl,
    this.textStyle,
    this.linkColor,
  });

  @override
  State<GsHtml> createState() => _GsHtmlState();
}

class _GsHtmlState extends State<GsHtml> {
  final List<GestureRecognizer> _recognizers = [];

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final g = Gs.of(context);
    final base = g.body.copyWith(height: 1.5).merge(widget.textStyle);
    final r = _Renderer(
      g: g,
      base: base,
      baseUrl: widget.baseUrl,
      token: widget.token,
      linkColor: widget.linkColor ?? g.accentText,
      recognizers: _recognizers,
      onTapUrl: widget.onTapUrl ?? openHtmlLink,
    );
    final frag = html_parser.parseFragment(widget.html);
    Widget out = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: r.blocks(frag.nodes, _S(base)),
    );
    if (widget.selectable) out = GsSelectable(child: out);
    return out;
  }
}

/// Markdown to widgets: `markdown` makes the HTML, [GsHtml] draws it.
class GsMarkdownHtml {
  static String convert(String data) => md.markdownToHtml(
        data,
        extensionSet: md.ExtensionSet.gitHubFlavored,
      );
}

class _S {
  final TextStyle style;
  final TextAlign? align;
  final String? link;
  const _S(this.style, {this.align, this.link});
  _S copy({TextStyle? style, TextAlign? align, String? link}) => _S(
      style ?? this.style,
      align: align ?? this.align,
      link: link ?? this.link);
}

const _blockTags = {
  'p', 'div', 'section', 'article', 'main', 'header', 'footer', 'nav',
  'aside', 'center', 'figure', 'figcaption', 'h1', 'h2', 'h3', 'h4', 'h5',
  'h6', 'ul', 'ol', 'li', 'blockquote', 'pre', 'hr', 'table', 'details',
  'summary', 'dl', 'dt', 'dd', 'address', 'form', 'fieldset',
};

class _Renderer {
  final Gs g;
  final TextStyle base;
  final Uri? baseUrl;
  final String? token;
  final Color linkColor;
  final List<GestureRecognizer> recognizers;
  final Future<void> Function(String) onTapUrl;

  _Renderer({
    required this.g,
    required this.base,
    required this.baseUrl,
    required this.token,
    required this.linkColor,
    required this.recognizers,
    required this.onTapUrl,
  });

  Map<String, String>? get _headers => token != null && token!.isNotEmpty
      ? {'Authorization': 'Bearer $token'}
      : null;

  TextAlign? _alignOf(dom.Element e, TextAlign? inherited) {
    final a = (e.attributes['align'] ??
            RegExp(r'text-align\s*:\s*(\w+)')
                .firstMatch(e.attributes['style'] ?? '')
                ?.group(1))
        ?.toLowerCase();
    switch (a) {
      case 'center':
        return TextAlign.center;
      case 'right':
        return TextAlign.right;
      case 'left':
        return TextAlign.left;
    }
    if (e.localName == 'center') return TextAlign.center;
    return inherited;
  }

  // ---- blocks ----------------------------------------------------------

  List<Widget> blocks(List<dom.Node> nodes, _S st) {
    final out = <Widget>[];
    var run = <InlineSpan>[];
    void flush() {
      final w = _paragraph(run, st);
      if (w != null) out.add(w);
      run = <InlineSpan>[];
    }

    for (final n in nodes) {
      if (n is dom.Element && _isBlock(n)) {
        flush();
        final w = _block(n, st);
        if (w != null) out.add(w);
      } else {
        inline(n, st, run);
      }
    }
    flush();
    return out;
  }

  bool _isBlock(dom.Element e) =>
      _blockTags.contains(e.localName) ||
      (e.localName == 'a' && e.children.any(_isBlock));

  Widget? _paragraph(List<InlineSpan> spans, _S st) {
    // Drop leading and trailing whitespace-only text.
    while (spans.isNotEmpty &&
        spans.first is TextSpan &&
        (spans.first as TextSpan).text != null &&
        (spans.first as TextSpan).children == null &&
        (spans.first as TextSpan).text!.trim().isEmpty) {
      spans.removeAt(0);
    }
    while (spans.isNotEmpty &&
        spans.last is TextSpan &&
        (spans.last as TextSpan).text != null &&
        (spans.last as TextSpan).children == null &&
        (spans.last as TextSpan).text!.trim().isEmpty) {
      spans.removeLast();
    }
    if (spans.isEmpty) return null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text.rich(
        TextSpan(children: spans, style: st.style),
        textAlign: st.align,
      ),
    );
  }

  Widget? _block(dom.Element e, _S st) {
    final tag = e.localName;
    final align = _alignOf(e, st.align);
    final inner = st.copy(align: align);
    switch (tag) {
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        final level = int.parse(tag!.substring(1));
        const sizes = [Gs.fsLarge, Gs.fsLead + 2, Gs.fsHeading, Gs.fsBody, Gs.fsBody, Gs.fsSub];
        final style = st.style.copyWith(
            fontSize: sizes[level - 1],
            fontWeight: FontWeight.w800,
            height: 1.3);
        final spans = <InlineSpan>[];
        for (final c in e.nodes) {
          inline(c, st.copy(style: style), spans);
        }
        final heading = Text.rich(TextSpan(children: spans, style: style),
            textAlign: align);
        return Semantics(
          header: true,
          child: Padding(
            padding: EdgeInsets.only(top: level <= 2 ? 14 : 8, bottom: 8),
            child: level <= 2
                ? DecoratedBox(
                    decoration: BoxDecoration(
                        border: Border(
                            bottom: BorderSide(color: g.line, width: 1))),
                    child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: SizedBox(
                            width: double.infinity, child: heading)),
                  )
                : SizedBox(width: double.infinity, child: heading),
          ),
        );
      case 'ul':
      case 'ol':
        return _list(e, inner);
      case 'blockquote':
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
                border:
                    Border(left: BorderSide(color: g.line, width: 3))),
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: blocks(
                    e.nodes,
                    inner.copy(
                        style: st.style.copyWith(color: g.muted))),
              ),
            ),
          ),
        );
      case 'pre':
        return _pre(e, st);
      case 'hr':
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: SizedBox(
              height: 1, child: ColoredBox(color: g.line)),
        );
      case 'table':
        return _table(e, inner);
      case 'details':
        return _details(e, inner);
      case 'summary':
        return null;
      default:
        final kids = blocks(e.nodes, inner);
        if (kids.isEmpty) return null;
        return Column(
            crossAxisAlignment: align == TextAlign.center
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.stretch,
            children: kids);
    }
  }

  Widget _list(dom.Element e, _S st) {
    final ordered = e.localName == 'ol';
    var n = int.tryParse(e.attributes['start'] ?? '') ?? 1;
    final items = <Widget>[];
    for (final li in e.children.where((c) => c.localName == 'li')) {
      final box = li.nodes
          .whereType<dom.Element>()
          .where((c) => c.localName == 'input')
          .firstOrNull;
      final task = box != null && box.attributes['type'] == 'checkbox';
      final body = blocks(
          li.nodes
              .where((c) => !(c is dom.Element && c.localName == 'input'))
              .toList(),
          st);
      final marker = task
          ? _check(box.attributes.containsKey('checked'))
          : Text(ordered ? '${n++}.' : '\u2022',
              style: st.style.copyWith(color: g.muted));
      items.add(Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: task ? 28 : 24,
                child: Align(
                    alignment: task
                        ? Alignment.centerLeft
                        : Alignment.topRight,
                    child: Padding(
                        padding: EdgeInsets.only(
                            right: task ? 0 : 6,
                            top: task ? 2 : 0),
                        child: marker))),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: body.map(_tightLast).toList()),
            ),
          ],
        ),
      ));
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, left: 4),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: items),
    );
  }

  Widget _tightLast(Widget w) => w;

  Widget _check(bool on) => Semantics(
        label: on ? 'Done' : 'Not done',
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: 18,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: on ? Gs.accent : null,
              border: on ? null : Border.all(color: g.muted, width: 1.5),
              borderRadius: BorderRadius.circular(5),
            ),
            child: on
                ? const Center(
                    child: GsIcon(GsGlyph.check,
                        size: 12, color: Gs.onAccent))
                : null,
          ),
        ),
      );

  Widget _pre(dom.Element e, _S st) {
    final classes = e.children.isEmpty
        ? e.className
        : e.children.first.className;
    final lang =
        RegExp(r'language-([\w+#-]+)').firstMatch(classes)?.group(1) ?? 'txt';
    return Semantics(
      label: 'Code block',
      child: GsCodeBlock(e.text.replaceAll('\t', '    '), lang),
    );
  }

  Widget _details(dom.Element e, _S st) {
    final summary =
        e.children.where((c) => c.localName == 'summary').firstOrNull;
    final rest =
        e.nodes.where((n) => !(n is dom.Element && n.localName == 'summary'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GsExpandable(
        title: (summary?.text ?? 'Details').trim(),
        initiallyExpanded: e.attributes.containsKey('open'),
        children: blocks(rest.toList(), st),
      ),
    );
  }

  Widget _table(dom.Element e, _S st) {
    final rows = <dom.Element>[];
    void collect(dom.Element el) {
      for (final c in el.children) {
        if (c.localName == 'tr') {
          rows.add(c);
        } else if (const {'thead', 'tbody', 'tfoot'}.contains(c.localName)) {
          collect(c);
        }
      }
    }

    collect(e);
    if (rows.isEmpty) return const SizedBox.shrink();
    final cols = rows
        .map((r) => r.children
            .where((c) => c.localName == 'td' || c.localName == 'th')
            .length)
        .fold<int>(0, (a, b) => a > b ? a : b);
    if (cols == 0) return const SizedBox.shrink();
    final built = <TableRow>[];
    for (final r in rows) {
      final cells = r.children
          .where((c) => c.localName == 'td' || c.localName == 'th')
          .toList();
      final widgets = <Widget>[];
      for (var i = 0; i < cols; i++) {
        if (i >= cells.length) {
          widgets.add(const SizedBox.shrink());
          continue;
        }
        final c = cells[i];
        final head = c.localName == 'th';
        final align = _alignOf(c, head ? TextAlign.start : st.align);
        final style = head
            ? st.style.copyWith(fontWeight: FontWeight.w700)
            : st.style;
        widgets.add(DecoratedBox(
          decoration: BoxDecoration(color: head ? g.sunken : null),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: blocks(c.nodes, st.copy(style: style, align: align))
                    .map((w) => w is Padding
                        ? Padding(padding: EdgeInsets.zero, child: w.child)
                        : w)
                    .toList(),
              ),
            ),
          ),
        ));
      }
      built.add(TableRow(children: widgets));
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: g.line),
          children: built,
        ),
      ),
    );
  }

  // ---- inline ----------------------------------------------------------

  void inline(dom.Node n, _S st, List<InlineSpan> out) {
    if (n is dom.Text) {
      final t = n.text.replaceAll(RegExp(r'\s+'), ' ');
      if (t.isEmpty) return;
      out.add(_text(t, st));
      return;
    }
    if (n is! dom.Element) return;
    final tag = n.localName;
    switch (tag) {
      case 'br':
        out.add(const TextSpan(text: '\n'));
        return;
      case 'img':
        final w = _image(n, st.link);
        if (w != null) {
          out.add(WidgetSpan(
              alignment: PlaceholderAlignment.middle, child: w));
        }
        return;
      case 'input':
        if (n.attributes['type'] == 'checkbox') {
          out.add(WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _check(n.attributes.containsKey('checked')))));
        }
        return;
      case 'script':
      case 'style':
      case 'iframe':
      case 'video':
      case 'audio':
      case 'svg':
        return;
    }
    var style = st.style;
    String? link = st.link;
    switch (tag) {
      case 'strong':
      case 'b':
        style = style.copyWith(fontWeight: FontWeight.w700);
      case 'em':
      case 'i':
      case 'cite':
        style = style.copyWith(fontStyle: FontStyle.italic);
      case 'del':
      case 's':
      case 'strike':
        style = style.copyWith(decoration: TextDecoration.lineThrough);
      case 'u':
      case 'ins':
        style = style.copyWith(decoration: TextDecoration.underline);
      case 'code':
      case 'kbd':
      case 'tt':
      case 'samp':
        style = style.copyWith(
          fontFamily: AppTheme.monoFont,
          fontSize: (style.fontSize ?? Gs.fsBody) * 0.9,
          backgroundColor: g.sunken,
        );
      case 'mark':
        style = style.copyWith(backgroundColor: const Color(0x66FFD54F));
      case 'small':
      case 'sub':
      case 'sup':
        style = style.copyWith(fontSize: (style.fontSize ?? Gs.fsBody) * 0.8);
      case 'a':
        final href = n.attributes['href'];
        if (href != null && href.isNotEmpty) {
          link = _resolve(href);
          style = style.copyWith(color: linkColor);
        }
    }
    final next = st.copy(style: style, link: link);
    if (tag == 'a' && link != null && link != st.link) {
      final rec = TapGestureRecognizer()..onTap = () => onTapUrl(link!);
      recognizers.add(rec);
      final kids = <InlineSpan>[];
      for (final c in n.nodes) {
        inline(c, next, kids);
      }
      out.add(TextSpan(
          children: kids, recognizer: rec, mouseCursor: SystemMouseCursors.click));
      return;
    }
    for (final c in n.nodes) {
      inline(c, next, out);
    }
  }

  InlineSpan _text(String t, _S st) {
    GestureRecognizer? rec;
    if (st.link != null) {
      final url = st.link!;
      rec = TapGestureRecognizer()..onTap = () => onTapUrl(url);
      recognizers.add(rec);
    }
    return TextSpan(text: t, style: st.style, recognizer: rec);
  }

  String _resolve(String url) {
    if (url.startsWith('#') || baseUrl == null) return url;
    final u = Uri.tryParse(url);
    if (u == null || u.hasScheme) return url;
    return baseUrl!.resolveUri(u).toString();
  }

  Widget? _image(dom.Element e, String? link) {
    final raw = e.attributes['src'];
    if (raw == null || raw.isEmpty) return null;
    final url = _resolve(raw);
    final w = double.tryParse(e.attributes['width']?.replaceAll('px', '') ?? '');
    final h = double.tryParse(e.attributes['height']?.replaceAll('px', '') ?? '');
    final alt = e.attributes['alt'] ?? '';
    Widget? img;
    if (url.startsWith('data:')) {
      try {
        final Uint8List bytes = UriData.parse(url).contentAsBytes();
        final mime = UriData.parse(url).mimeType;
        img = mime.contains('svg')
            ? SvgPicture.memory(bytes, width: w, height: h)
            : Image.memory(bytes,
                width: w,
                height: h,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink());
      } catch (_) {
        return null;
      }
    } else if (url.startsWith('http')) {
      final lower = url.toLowerCase();
      img = lower.contains('.svg') || lower.contains('img.shields.io')
          ? SvgPicture.network(url,
              headers: _headers,
              width: w,
              height: h,
              fit: BoxFit.contain,
              placeholderBuilder: (_) => const SizedBox.shrink())
          : Image.network(url,
              headers: _headers,
              width: w,
              height: h,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink());
    } else {
      return null;
    }
    return Builder(
      builder: (context) => Semantics(
        image: true,
        label: alt.isEmpty ? null : alt,
        child: GestureDetector(
          onTap: () {
            if (link != null) {
              onTapUrl(link);
            } else if (url.startsWith('http')) {
              Navigator.push(
                  context,
                  gsRoute(GsImageZoomScreen(url: url, headers: _headers)));
            }
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width - 32),
            child: img,
          ),
        ),
      ),
    );
  }
}

/// Syntax-highlighted code block that scrolls sideways.
class GsCodeBlock extends StatelessWidget {
  final String source;
  final String language;
  const GsCodeBlock(this.source, this.language, {super.key});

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

/// Full-screen pinch-to-zoom view of an image.
class GsImageZoomScreen extends StatelessWidget {
  final String url;
  final Map<String, String>? headers;
  const GsImageZoomScreen({super.key, required this.url, this.headers});

  @override
  Widget build(BuildContext context) {
    return GsPage(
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
