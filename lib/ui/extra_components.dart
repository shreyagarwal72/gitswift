import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../services/device_prefs.dart';
import 'colors.dart';
import 'components.dart';
import 'icons.dart';
import 'shell.dart';
import 'surface.dart';
import 'text_input.dart';
import 'tokens.dart';

enum GsStatusKind { open, merged, draft, fail, running }

/// Unified status pill for PRs, issues, and CI check states.
class GsStatusPill extends StatelessWidget {
  final String label;
  final GsStatusKind kind;
  const GsStatusPill(this.label, {super.key, required this.kind});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      GsStatusKind.open => (const Color(0x2816A34A), const Color(0xFF4ADE80)),
      GsStatusKind.merged => (const Color(0x2E9333EA), const Color(0xFFC084FC)),
      GsStatusKind.draft => (const Color(0x2E8A8A8A), const Color(0xFFB4B4B4)),
      GsStatusKind.fail => (const Color(0x28EF4444), const Color(0xFFF87171)),
      GsStatusKind.running => (
          Gs.accent.withValues(alpha: 0.16),
          Gs.accent,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Gs.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: Gs.fsSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Proportional green/red additions-vs-deletions bar for PRs and diffs.
class GsDiffStatBar extends StatelessWidget {
  final int additions;
  final int deletions;
  const GsDiffStatBar({
    super.key,
    required this.additions,
    required this.deletions,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final total = additions + deletions;
    final addFlex = total == 0 ? 1 : additions;
    final delFlex = total == 0 ? 1 : deletions;
    return Row(
      children: [
        Text('+$additions',
            style: g.code.copyWith(
                color: const Color(0xFF4ADE80), fontWeight: FontWeight.w700)),
        const SizedBox(width: Gs.s),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Gs.pill),
            child: SizedBox(
              height: 8,
              child: total == 0
                  ? ColoredBox(color: g.sunken)
                  : Row(
                      children: [
                        if (addFlex > 0)
                          Expanded(
                            flex: addFlex,
                            child: const ColoredBox(color: Color(0xFF16A34A)),
                          ),
                        if (delFlex > 0)
                          Expanded(
                            flex: delFlex,
                            child: const ColoredBox(color: Gs.danger),
                          ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(width: Gs.s),
        Text('-$deletions',
            style: g.code
                .copyWith(color: Gs.danger, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

/// Code block container with language label and one-tap copy.
class GsCodeBlock extends StatelessWidget {
  final String code;
  final String label;
  const GsCodeBlock({super.key, required this.code, this.label = 'code'});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsSurface(
      color: g.bg,
      borderRadius: BorderRadius.circular(Gs.radius - 4),
      border: Border.all(color: g.line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: g.sunken,
            padding: const EdgeInsets.symmetric(horizontal: Gs.m, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: g.caption),
                Pressable(
                  label: 'Copy code',
                  onTap: () async {
                    GsHaptics.tap();
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) showGsToast(context, 'Copied');
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Gs.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(Gs.pill),
                    ),
                    child: Text(
                      'Copy',
                      style: TextStyle(
                        color: Gs.accent,
                        fontSize: Gs.fsSmall,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(Gs.m),
            child: Text(code, style: g.code),
          ),
        ],
      ),
    );
  }
}

/// Interactive contribution heatmap grid.
class GsContribHeatmap extends StatefulWidget {
  final List<int> counts;
  const GsContribHeatmap({super.key, required this.counts});

  @override
  State<GsContribHeatmap> createState() => _GsContribHeatmapState();
}

class _GsContribHeatmapState extends State<GsContribHeatmap> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (var i = 0; i < widget.counts.length; i++)
              GestureDetector(
                onTap: () {
                  GsHaptics.select();
                  setState(() => _selected = i);
                },
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: _cellColor(g, widget.counts[i]),
                    border: _selected == i
                        ? Border.all(color: g.text, width: 1.5)
                        : null,
                  ),
                ),
              ),
          ],
        ),
        if (_selected != null) ...[
          const SizedBox(height: Gs.s),
          Text(
            '${widget.counts[_selected!]} contributions on day ${_selected! + 1}',
            style: g.caption,
          ),
        ],
      ],
    );
  }

  Color _cellColor(Gs g, int count) {
    if (count <= 0) return g.sunken;
    if (count < 3) return Gs.accent.withValues(alpha: 0.28);
    if (count < 6) return Gs.accent.withValues(alpha: 0.55);
    if (count < 10) return Gs.accent.withValues(alpha: 0.80);
    return Gs.accent;
  }
}

class GsCommandItem {
  final String title;
  final String tag;
  final GsGlyph glyph;
  final VoidCallback onSelect;
  const GsCommandItem({
    required this.title,
    required this.tag,
    required this.glyph,
    required this.onSelect,
  });
}

/// Spotlight-style quick-jump command palette sheet.
Future<void> showGsCommandPalette(
  BuildContext context,
  List<GsCommandItem> items,
) {
  var query = '';
  return showGsSheet<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setSheet) {
        final q = query.trim().toLowerCase();
        final matches = (q.isEmpty
                ? items
                : items.where((i) =>
                    i.title.toLowerCase().contains(q) ||
                    i.tag.toLowerCase().contains(q)))
            .take(30)
            .toList();
        return ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.65),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GsInput(
                hint: 'Jump to repo, PR, or setting...',
                onChanged: (v) => setSheet(() => query = v),
              ),
              const SizedBox(height: Gs.s),
              Flexible(
                child: SingleChildScrollView(
                  child: GsGroup(
                    children: [
                      for (final item in matches)
                        GsRow(
                          glyph: item.glyph,
                          title: item.title,
                          subtitle: item.tag,
                          onTap: () {
                            GsHaptics.select();
                            Navigator.pop(ctx);
                            item.onSelect();
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
    title: 'Quick jump',
  );
}

class GsTimelineEntry {
  final String title;
  final String time;
  final bool highlight;
  const GsTimelineEntry({
    required this.title,
    required this.time,
    this.highlight = false,
  });
}

/// Vertical connected event timeline for PR/Issue activity and commits.
class GsTimeline extends StatelessWidget {
  final List<GsTimelineEntry> entries;
  const GsTimeline({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Column(
      children: [
        for (var i = 0; i < entries.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 20,
                  child: Column(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: BoxDecoration(
                          color: entries[i].highlight ? Gs.accent : g.muted,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (i < entries.length - 1)
                        Expanded(
                          child: Container(width: 2, color: g.line),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: Gs.s),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: Gs.m),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entries[i].title, style: g.body),
                        const SizedBox(height: 2),
                        Text(entries[i].time, style: g.caption),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class GsReactionItem {
  final String emoji;
  final int count;
  final bool active;
  const GsReactionItem(this.emoji, this.count, {this.active = false});
}

/// Interactive emoji reaction pill strip.
class GsReactionBar extends StatelessWidget {
  final List<GsReactionItem> items;
  final ValueChanged<int> onTap;
  const GsReactionBar({super.key, required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Wrap(
      spacing: Gs.s,
      runSpacing: Gs.s,
      children: [
        for (var i = 0; i < items.length; i++)
          Pressable(
            label: '${items[i].emoji} ${items[i].count}',
            onTap: () {
              GsHaptics.select();
              onTap(i);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: items[i].active
                    ? Gs.accent.withValues(alpha: 0.16)
                    : g.sunken,
                borderRadius: BorderRadius.circular(Gs.pill),
                border: Border.all(
                  color: items[i].active ? Gs.accent : g.line,
                ),
              ),
              child: Text(
                '${items[i].emoji} ${items[i].count}',
                style: TextStyle(
                  color: items[i].active ? Gs.accent : g.text,
                  fontSize: Gs.fsSmall,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Horizontal scrollable path breadcrumb bar.
class GsBreadcrumb extends StatelessWidget {
  final List<String> segments;
  final ValueChanged<int> onTap;
  const GsBreadcrumb({super.key, required this.segments, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsSurface(
      color: g.sunken,
      borderRadius: BorderRadius.circular(12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gs.m, vertical: Gs.s),
        child: Row(
          children: [
            for (var i = 0; i < segments.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('/', style: g.caption),
                ),
              GestureDetector(
                onTap: () {
                  GsHaptics.tap();
                  onTap(i);
                },
                child: Text(
                  segments[i],
                  style: TextStyle(
                    color: i == segments.length - 1 ? g.text : g.muted,
                    fontSize: Gs.fsSmall,
                    fontWeight: i == segments.length - 1
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Overlapping circular avatar cluster with +N overflow pill.
class GsAvatarStack extends StatelessWidget {
  final List<String> initials;
  final int maxVisible;
  const GsAvatarStack({
    super.key,
    required this.initials,
    this.maxVisible = 3,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final shown = initials.take(maxVisible).toList();
    final extra = initials.length - shown.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < shown.length; i++)
          Transform.translate(
            offset: Offset(-10.0 * i, 0),
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == 0 ? Gs.accent : g.sunken,
                shape: BoxShape.circle,
                border: Border.all(color: g.surface, width: 2),
              ),
              child: Text(
                shown[i],
                style: TextStyle(
                  color: i == 0 ? Gs.onAccent : g.text,
                  fontSize: Gs.fsSmall,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        if (extra > 0)
          Transform.translate(
            offset: Offset(-10.0 * shown.length, 0),
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: g.sunken,
                shape: BoxShape.circle,
                border: Border.all(color: g.surface, width: 2),
              ),
              child: Text(
                '+$extra',
                style: TextStyle(
                  color: g.muted,
                  fontSize: Gs.fsSmall,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Primary action paired with an attached dropdown trigger.
class GsSplitButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final VoidCallback onDropdown;
  const GsSplitButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.onDropdown,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Gs.accent,
        borderRadius: BorderRadius.circular(Gs.pill),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(
            label: label,
            onTap: () {
              GsHaptics.tap();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                label,
                style: TextStyle(
                  color: Gs.onAccent,
                  fontSize: Gs.fsBody,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          Container(width: 1, height: 22, color: const Color(0x38000000)),
          Pressable(
            label: 'More options',
            onTap: () {
              GsHaptics.select();
              onDropdown();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: GsIcon(GsGlyph.chevronDown, size: 16, color: Gs.onAccent),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean two-column tabular/monospace metadata grid with tap-to-copy.
class GsKeyValueTable extends StatelessWidget {
  final List<(String key, String value)> rows;
  const GsKeyValueTable({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsSurface(
      color: g.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: g.line),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Container(height: 1, color: g.line),
            Pressable(
              label: 'Copy ${rows[i].$1}',
              onTap: () async {
                GsHaptics.tap();
                await Clipboard.setData(ClipboardData(text: rows[i].$2));
                if (context.mounted) {
                  showGsToast(context, 'Copied ${rows[i].$1}');
                }
              },
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: Gs.m, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(rows[i].$1, style: g.caption),
                    Flexible(
                      child: Text(
                        rows[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: g.code,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Horizontal scrollable filter pill strip with optional Clear action.
class GsFilterBar extends StatelessWidget {
  final List<String> options;
  final Set<int> selected;
  final ValueChanged<int> onToggle;
  final VoidCallback? onClear;
  const GsFilterBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onToggle,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Pressable(
              label: options[i],
              onTap: () {
                GsHaptics.select();
                onToggle(i);
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: selected.contains(i) ? Gs.accent : g.sunken,
                  borderRadius: BorderRadius.circular(Gs.pill),
                  border: Border.all(
                    color: selected.contains(i) ? Gs.accent : g.line,
                  ),
                ),
                child: Text(
                  options[i],
                  style: TextStyle(
                    color: selected.contains(i) ? Gs.onAccent : g.text,
                    fontSize: Gs.fsSmall,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
          if (selected.isNotEmpty && onClear != null) ...[
            const SizedBox(width: Gs.s),
            Pressable(
              label: 'Clear filters',
              onTap: () {
                GsHaptics.tap();
                onClear!();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text('Clear', style: g.caption),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact toolbar search input with live match count.
class GsInlineSearch extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final int? matchCount;
  const GsInlineSearch({
    super.key,
    this.hint = 'Filter...',
    required this.onChanged,
    this.matchCount,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Row(
      children: [
        Expanded(child: GsInput(hint: hint, onChanged: onChanged)),
        if (matchCount != null) ...[
          const SizedBox(width: Gs.s),
          Text('$matchCount', style: g.caption),
        ],
      ],
    );
  }
}

enum GsJobStatus { queued, running, passed, failed }

class GsJobStep {
  final String name;
  final GsJobStatus status;
  final String elapsed;
  const GsJobStep(this.name, this.status, this.elapsed);
}

/// Crisp step indicator for CI/Actions job stages.
class GsJobStepper extends StatelessWidget {
  final List<GsJobStep> steps;
  const GsJobStepper({super.key, required this.steps});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Column(
      children: [
        for (final s in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: switch (s.status) {
                      GsJobStatus.passed => const Color(0xFF16A34A),
                      GsJobStatus.failed => Gs.danger,
                      GsJobStatus.running => Gs.accent,
                      GsJobStatus.queued => g.muted,
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(s.name, style: g.body)),
                Text(s.elapsed, style: g.code.copyWith(color: g.muted)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Minimalist typographic empty state for dense utility screens.
class GsEmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final GsGlyph glyph;
  const GsEmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    this.glyph = GsGlyph.search,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gs.xl, horizontal: Gs.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GsIcon(glyph, size: 28, color: g.muted),
          const SizedBox(height: Gs.s),
          Text(title,
              style: g.body.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(subtitle, style: g.caption, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
