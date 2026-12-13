import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../utils/emoji_map.dart';
import '../utils/markdown_helper.dart';
import '../utils/timeline.dart';
import 'components.dart';
import 'icons.dart';
import 'tokens.dart';

GsGlyph _glyph(TimelineIcon i) => switch (i) {
      TimelineIcon.label => GsGlyph.release,
      TimelineIcon.person => GsGlyph.person,
      TimelineIcon.reference => GsGlyph.northEast,
      TimelineIcon.closed => GsGlyph.checkCircle,
      TimelineIcon.reopened => GsGlyph.refresh,
      TimelineIcon.rename => GsGlyph.edit,
      TimelineIcon.push => GsGlyph.arrowUp,
      TimelineIcon.review => GsGlyph.eye,
      TimelineIcon.merged => GsGlyph.merge,
      TimelineIcon.commit => GsGlyph.commit,
      TimelineIcon.milestone => GsGlyph.work,
      TimelineIcon.draft => GsGlyph.file,
    };

String _day(DateTime? d) =>
    d == null ? '' : d.toLocal().toIso8601String().substring(0, 10);

/// One comment card, event row or commit list.
class TimelineEntryView extends StatelessWidget {
  final TimelineEntry entry;
  final void Function(String url)? onOpen;
  const TimelineEntryView(this.entry, {super.key, this.onOpen});

  Widget _row(Gs g, TimelineIcon icon, String text,
          {String? url, DateTime? at, bool mono = false}) =>
      Pressable(
        onTap: url == null || onOpen == null ? null : () => onOpen!(url),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gs.s, vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GsIcon(_glyph(icon), size: 16, color: g.muted),
              const SizedBox(width: Gs.s),
              Expanded(
                child: Text(
                  at == null ? text : '$text  ${_day(at)}',
                  style: (mono ? g.code : g.caption)
                      .copyWith(color: url == null ? g.muted : g.text),
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return switch (entry) {
      CommentEntry(:final author, :final body, :final note, :final at) => SizedBox(
          width: double.infinity,
          child: GsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(note == null ? author : '$author $note', style: g.heading),
                if (at != null) Text(_day(at), style: g.caption),
                const SizedBox(height: Gs.s),
                MarkdownBody(
                  data: replaceEmoji(cleanGitHubMarkdown(
                      body.trim().isEmpty ? '_No description_' : body)),
                  onTapLink: (_, href, __) => onOpen?.call(href ?? ''),
                ),
              ],
            ),
          ),
        ),
      EventEntry(:final icon, :final text, :final url, :final at) =>
        _row(g, icon, replaceEmoji(text), url: url, at: at),
      CommitsEntry(:final commits) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final c in commits)
              _row(g, TimelineIcon.commit, '${c.sha}  ${c.message}',
                  url: c.url, mono: true),
          ],
        ),
    };
  }
}
