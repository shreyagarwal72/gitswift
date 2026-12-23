import 'dart:convert';

/// Helpers for detecting and encoding fenced Mermaid diagram blocks in Markdown.
class MermaidBlock {
  final String source;
  final int start;
  final int end;

  const MermaidBlock({
    required this.source,
    required this.start,
    required this.end,
  });

  /// Encodes the Mermaid diagram definition into a `mermaid.ink` SVG URL.
  String toSvgUrl() {
    final encoded = base64Url.encode(utf8.encode(source.trim()));
    return 'https://mermaid.ink/svg/$encoded';
  }
}

final _mermaidFence = RegExp(
  r'```mermaid[ \t]*\r?\n([\s\S]*?)```',
  multiLine: true,
);

/// Extracts all fenced Mermaid diagram blocks from [markdown].
List<MermaidBlock> extractMermaidBlocks(String markdown) {
  return [
    for (final m in _mermaidFence.allMatches(markdown))
      MermaidBlock(
        source: m.group(1) ?? '',
        start: m.start,
        end: m.end,
      ),
  ];
}

/// Returns true if [markdown] contains at least one fenced Mermaid block.
bool containsMermaid(String markdown) => _mermaidFence.hasMatch(markdown);
