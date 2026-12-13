import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'components.dart';
import 'icons.dart';
import 'tokens.dart';

/// Spring-morph capsule toggle (replaces the Material Switch).
class GsToggle extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  const GsToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  @override
  State<GsToggle> createState() => _GsToggleState();
}

class _GsToggleState extends State<GsToggle> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final off = g.dark ? const Color(0xFF4A4A4A) : const Color(0xFFA1A1A6);
    return Semantics(
      toggled: widget.value,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onChanged(!widget.value);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 56,
          height: 32,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: widget.value ? Gs.accent : off,
            borderRadius: BorderRadius.circular(16),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment:
                widget.value ? Alignment.centerRight : Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: _pressed ? 28 : 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x26000000),
                      blurRadius: 4,
                      offset: Offset(0, 2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bordered group of rows with hairline dividers, like the toggle list in the
/// design sheet.
class GsGroupCard extends StatelessWidget {
  final List<Widget> children;
  const GsGroupCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Container(
      decoration: BoxDecoration(
        color: g.surface,
        borderRadius: BorderRadius.circular(Gs.radius - 4),
        border: Border.all(color: g.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: g.line),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Label on the left, [GsToggle] on the right. Tapping the row toggles it.
class GsToggleRow extends StatelessWidget {
  final String title;
  final GsGlyph? glyph;
  final bool value;
  final ValueChanged<bool> onChanged;

  const GsToggleRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.glyph,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Pressable(
      label: title,
      onTap: () => onChanged(!value),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: Gs.m + 2, vertical: 10),
        child: Row(
          children: [
            if (glyph != null) ...[
              GsIcon(glyph!, color: g.muted),
              const SizedBox(width: Gs.m),
            ],
            Expanded(
              child: Text(title,
                  style: g.body
                      .copyWith(fontSize: Gs.fsHeading, fontWeight: FontWeight.w600)),
            ),
            GsToggle(value: value, onChanged: onChanged, semanticLabel: title),
          ],
        ),
      ),
    );
  }
}

/// Segmented pill control with a sliding obsidian selection.
class GsSegmented extends StatelessWidget {
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const GsSegmented({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final n = options.length;
    return Container(
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: g.sunken,
        borderRadius: BorderRadius.circular(Gs.pill),
      ),
      child: Stack(
        children: [
          if (n > 1)
            AnimatedAlign(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment(-1 + 2 * selectedIndex / (n - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: g.dark ? Gs.accent : const Color(0xFF121212),
                    borderRadius: BorderRadius.circular(Gs.pill),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selectedIndex,
                    label: options[i],
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i == selectedIndex) return;
                        HapticFeedback.selectionClick();
                        onChanged(i);
                      },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontSize: Gs.fsLead,
                            fontWeight: FontWeight.w600,
                            color: i == selectedIndex
                                ? (g.dark ? Gs.onAccent : Colors.white)
                                : g.text,
                          ),
                          child: Text(options[i],
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Thick-track slider: orange fill, obsidian knob, floating value pill while
/// dragging. With [divisions] the value snaps to equal steps.
class GsSlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final String Function(double)? labelBuilder;

  const GsSlider({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 100,
    this.divisions,
    required this.onChanged,
    this.labelBuilder,
  });

  @override
  State<GsSlider> createState() => _GsSliderState();
}

class _GsSliderState extends State<GsSlider> {
  bool _dragging = false;

  double _snap(double ratio) {
    var r = ratio.clamp(0.0, 1.0).toDouble();
    final d = widget.divisions;
    if (d != null && d > 0) r = (r * d).round() / d;
    return widget.min + r * (widget.max - widget.min);
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final span = widget.max - widget.min;
    final ratio =
        span == 0 ? 0.0 : ((widget.value - widget.min) / span).clamp(0.0, 1.0).toDouble();
    final label = widget.labelBuilder?.call(widget.value) ??
        widget.value.round().toString();
    const knob = 26.0;

    return Semantics(
      slider: true,
      value: label,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          void update(double dx) => widget.onChanged(_snap(dx / width));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => setState(() => _dragging = true),
            onHorizontalDragEnd: (_) => setState(() => _dragging = false),
            onHorizontalDragCancel: () => setState(() => _dragging = false),
            onHorizontalDragUpdate: (d) => update(d.localPosition.dx),
            onTapDown: (d) => update(d.localPosition.dx),
            child: SizedBox(
              height: 52,
              child: Stack(
                alignment: Alignment.centerLeft,
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: g.sunken,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  Container(
                    width: width * ratio,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Gs.accent,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  Positioned(
                    left: (width * ratio - knob / 2).clamp(0.0, width - knob).toDouble(),
                    child: Container(
                      width: knob,
                      height: knob,
                      decoration: BoxDecoration(
                        color: g.dark ? Colors.white : const Color(0xFF121212),
                        shape: BoxShape.circle,
                        border: Border.all(color: g.surface, width: 3),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 6,
                              offset: Offset(0, 2)),
                        ],
                      ),
                    ),
                  ),
                  if (_dragging)
                    Positioned(
                      top: -2,
                      left: (width * ratio - 24).clamp(0.0, width - 48).toDouble(),
                      child: Container(
                        width: 48,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        decoration: BoxDecoration(
                          color: g.text,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(label,
                            style: TextStyle(
                                color: g.bg,
                                fontSize: Gs.fsTiny,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Sync Interval • 30m" heading above a [GsSlider].
class GsSliderField extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String Function(double) format;
  final ValueChanged<double> onChanged;

  const GsSliderField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.format,
    this.min = 0,
    this.max = 100,
    this.divisions,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(label,
                style:
                    g.body.copyWith(fontSize: Gs.fsHeading, fontWeight: FontWeight.w700)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Container(
                width: 4,
                height: 4,
                decoration:
                    BoxDecoration(color: g.muted, shape: BoxShape.circle),
              ),
            ),
            Text(format(value), style: g.body.copyWith(fontSize: Gs.fsHeading)),
          ],
        ),
        const SizedBox(height: Gs.s),
        GsSlider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
          labelBuilder: format,
        ),
      ],
    );
  }
}
