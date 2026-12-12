import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Spring-morph capsule toggle with haptic feedback (replaces Material Switch).
class GsMorphToggle extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  const GsMorphToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  @override
  State<GsMorphToggle> createState() => _GsMorphToggleState();
}

class _GsMorphToggleState extends State<GsMorphToggle> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final thumbWidth = _pressed ? 26.0 : 22.0;
    return Semantics(
      toggled: widget.value,
      label: widget.semanticLabel,
      child: GestureDetector(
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
          width: 54,
          height: 30,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: widget.value ? AppColors.orange : AppColors.borderCol(context),
            borderRadius: BorderRadius.circular(15),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment:
                widget.value ? Alignment.centerRight : Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: thumbWidth,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.obsidian.withOpacity(0.15),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sliding obsidian pill segmented control.
class GsSegmentedControl extends StatelessWidget {
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const GsSegmentedControl({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderCol(context)),
      ),
      child: Row(
        children: List.generate(options.length, (i) {
          final active = i == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(i);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? AppColors.obsidian : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  options[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: active ? AppColors.white : AppColors.subtext(context),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Thick-track rounded slider with vibrant orange fill and floating value pill.
class GsSteppedTrackSlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String Function(double)? labelBuilder;

  const GsSteppedTrackSlider({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 100,
    required this.onChanged,
    this.labelBuilder,
  });

  @override
  State<GsSteppedTrackSlider> createState() => _GsSteppedTrackSliderState();
}

class _GsSteppedTrackSliderState extends State<GsSteppedTrackSlider> {
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final ratio = ((widget.value - widget.min) / (widget.max - widget.min))
        .clamp(0.0, 1.0);
    final label = widget.labelBuilder?.call(widget.value) ??
        widget.value.round().toString();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_dragging)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.obsidian,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              onHorizontalDragStart: (_) => setState(() => _dragging = true),
              onHorizontalDragEnd: (_) => setState(() => _dragging = false),
              onHorizontalDragUpdate: (details) {
                final nextRatio =
                    (details.localPosition.dx / width).clamp(0.0, 1.0);
                widget.onChanged(
                    widget.min + nextRatio * (widget.max - widget.min));
              },
              onTapDown: (details) {
                final nextRatio =
                    (details.localPosition.dx / width).clamp(0.0, 1.0);
                widget.onChanged(
                    widget.min + nextRatio * (widget.max - widget.min));
              },
              child: SizedBox(
                height: 32,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.borderCol(context),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    Container(
                      width: width * ratio,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    Positioned(
                      left: (width * ratio - 12).clamp(0.0, width - 24),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: AppColors.obsidian,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.white, width: 2.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
