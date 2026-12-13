import 'dart:math' as math;
import 'package:flutter/material.dart';

/// One line of text at its normal size. If it does not fit, it glides to the
/// end and back. With animations off it is cut with "…" instead.
class FloatingText extends StatefulWidget {
  final String text;
  final TextStyle style;
  const FloatingText(this.text, {super.key, required this.style});

  @override
  State<FloatingText> createState() => _FloatingTextState();
}

class _FloatingTextState extends State<FloatingText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final style = DefaultTextStyle.of(context).style.merge(widget.style);
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final overflow = painter.width - box.maxWidth;
        painter.dispose();

        if (overflow <= 0 || MediaQuery.of(context).disableAnimations) {
          _c.stop();
          return Text(widget.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: widget.style);
        }

        // About 30 pixels a second, plus a rest at each end.
        final duration =
            Duration(milliseconds: math.max(3000, (overflow * 50).round()));
        if (!_c.isAnimating || _c.duration != duration) {
          _c.duration = duration;
          _c.repeat(reverse: true);
        }
        const glide = Interval(0.25, 0.75, curve: Curves.easeInOut);
        return ClipRect(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) => Transform.translate(
              offset: Offset(-overflow * glide.transform(_c.value), 0),
              child: child,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              clipBehavior: Clip.none,
              child: Text(widget.text,
                  maxLines: 1, softWrap: false, style: widget.style),
            ),
          ),
        );
      });
}
