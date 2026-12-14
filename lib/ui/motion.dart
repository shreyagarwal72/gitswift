import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../services/device_prefs.dart';
import 'icons.dart';
import 'tokens.dart';

/// Shared motion tokens: durations, curves, and reduce-motion helper.
class GsMotion {
  GsMotion._();

  static const fast = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 380);

  static const standard = Curves.easeOutCubic;
  static const emphasized = Curves.easeInOutCubicEmphasized;

  static bool reduced(BuildContext context) =>
      reduceMotion.value || MediaQuery.of(context).disableAnimations;

  static Duration of(BuildContext context, Duration normal) =>
      reduced(context) ? Duration.zero : normal;
}

/// Smoothly crossfades between loading skeletons and loaded content.
class GsCrossfade extends StatelessWidget {
  final Widget child;
  const GsCrossfade({super.key, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: GsMotion.of(context, GsMotion.base),
        switchInCurve: GsMotion.standard,
        switchOutCurve: GsMotion.standard,
        child: child,
      );
}

/// Counts up an integer stat smoothly on first mount.
class GsCountUp extends StatelessWidget {
  final int value;
  final TextStyle? style;
  const GsCountUp(this.value, {super.key, this.style});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
        tween: IntTween(begin: 0, end: value),
        duration: GsMotion.of(context, GsMotion.slow),
        curve: GsMotion.standard,
        builder: (_, v, __) => Text('$v', style: style),
      );
}

/// Capped stagger entrance for list items on first load.
class GsStagger extends StatelessWidget {
  final int index;
  final Widget child;
  const GsStagger({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (GsMotion.reduced(context) || index > 8) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 180 + (index * 28)),
      curve: GsMotion.standard,
      builder: (_, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: c),
      ),
      child: child,
    );
  }
}

/// Fade + size transition for [AnimatedList] inserts and removals.
class GsAnimatedListItem extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;
  const GsAnimatedListItem({
    super.key,
    required this.animation,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (GsMotion.reduced(context)) return child;
    final curved = CurvedAnimation(parent: animation, curve: GsMotion.standard);
    return SizeTransition(
      sizeFactor: curved,
      child: FadeTransition(opacity: curved, child: child),
    );
  }
}

/// Octo Pull: custom pull-to-refresh. The child must be scrollable.
class GsRefresh extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  const GsRefresh({super.key, required this.onRefresh, required this.child});

  @override
  State<GsRefresh> createState() => _GsRefreshState();
}

enum _Phase { idle, pull, loading, done }

class _GsRefreshState extends State<GsRefresh>
    with SingleTickerProviderStateMixin {
  static const _trigger = 84.0, _max = 130.0, _hold = 84.0;
  late final AnimationController _spin = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));
  double _pull = 0;
  _Phase _phase = _Phase.idle;

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (_phase == _Phase.loading || _phase == _Phase.done) return false;
    if (n is OverscrollNotification &&
        n.dragDetails != null &&
        n.overscroll < 0) {
      // Resistance grows as the pull gets longer.
      _move(-n.overscroll * 0.55);
    } else if (n is ScrollUpdateNotification) {
      final delta = n.scrollDelta ?? 0;
      if (n.dragDetails == null) {
        _release();
      } else if (n.metrics.extentBefore == 0 && delta < 0) {
        _move(-delta * 0.55);
      } else if (_pull > 0 && delta > 0) {
        _move(-delta);
      }
    } else if (n is ScrollEndNotification) {
      _release();
    }
    return false;
  }

  void _move(double by) {
    final next = (_pull + by).clamp(0.0, _max).toDouble();
    if (_pull < _trigger && next >= _trigger) buzz(HapticFeedback.mediumImpact);
    setState(() {
      _pull = next;
      _phase = next > 0 ? _Phase.pull : _Phase.idle;
    });
  }

  Future<void> _release() async {
    if (_phase != _Phase.pull) return;
    if (_pull < _trigger) {
      setState(() {
        _pull = 0;
        _phase = _Phase.idle;
      });
      return;
    }
    setState(() {
      _pull = _hold;
      _phase = _Phase.loading;
    });
    if (!MediaQuery.of(context).disableAnimations) _spin.repeat();
    try {
      await Future.wait<void>([
        widget.onRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 600)),
      ]);
    } finally {
      if (mounted) {
        _spin.stop();
        setState(() => _phase = _Phase.done);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (mounted) {
          setState(() {
            _pull = 0;
            _phase = _Phase.idle;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dragging = _phase == _Phase.pull;
    final still = MediaQuery.of(context).disableAnimations;
    return NotificationListener<OverscrollIndicatorNotification>(
        onNotification: (n) {
          if (n.leading) n.disallowIndicator();
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _pull),
            duration: dragging || still
                ? Duration.zero
                : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: widget.child,
            builder: (context, offset, child) => ClipRect(
              child: Stack(
                children: [
                  if (offset > 0)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: offset,
                      child: _header(context, offset),
                    ),
                  Transform.translate(offset: Offset(0, offset), child: child),
                ],
              ),
            ),
          ),
        ),
    );
  }

  Widget _header(BuildContext context, double offset) {
    final t = (offset / _trigger).clamp(0.0, 1.0);
    return OverflowBox(
      maxHeight: _max,
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        height: 76,
        child: Center(
          child: _phase == _Phase.done
              ? Semantics(
                  label: 'Refreshed',
                  child: const GsIcon(GsGlyph.check,
                      size: 36, color: Gs.success))
              : commitLinePull.value
                  ? CustomPaint(
                      size: const Size(60, 68),
                      painter: _CommitPainter(
                          _phase == _Phase.loading ? null : t,
                          _spin,
                          Gs.accent),
                    )
                  : Opacity(
                      opacity: t,
                      // Follows the finger, then springs back on release.
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                            end: _phase == _Phase.pull ? _pull / _max : 0.25),
                        duration: _phase == _Phase.pull ||
                                MediaQuery.of(context).disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 500),
                        curve: Curves.elasticOut,
                        builder: (_, stretch, __) => CustomPaint(
                          size: const Size(72, 76),
                          painter: _PullOctoPainter(stretch, _spin,
                              _phase == _Phase.loading, Gs.accent),
                        ),
                      ),
                    ),
        ),
      ),
    );
  }
}

/// Octopus whose tentacles lengthen with the pull and wiggle while loading.
class _PullOctoPainter extends CustomPainter {
  final double stretch;
  final Animation<double> spin;
  final bool loading;
  final Color color;
  _PullOctoPainter(this.stretch, this.spin, this.loading, this.color)
      : super(repaint: spin);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final length = 12 + 30 * stretch.clamp(0.0, 1.2);
    final arm = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5;
    for (var i = -2; i <= 2; i++) {
      final wiggle = loading
          ? math.sin(spin.value * math.pi * 4 + i * 1.3) * 5
          : 0.0;
      final x = cx + i * 7.0;
      canvas.drawPath(
          Path()
            ..moveTo(x, 30)
            ..quadraticBezierTo(x + i * 3 - wiggle, 30 + length * 0.6,
                x + i * 6 + wiggle, 30 + length - i.abs() * 2),
          arm);
    }
    canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, 20), width: 40, height: 36),
        Paint()..color = color);
    for (final dx in const [-8.0, 8.0]) {
      canvas.drawCircle(
          Offset(cx + dx, 23), 5.5, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawCircle(
          Offset(cx + dx, 24), 2.5, Paint()..color = const Color(0xFF121212));
    }
  }

  @override
  bool shouldRepaint(_PullOctoPainter old) =>
      old.stretch != stretch || old.loading != loading || old.color != color;
}

/// Commits appear as the pull grows; while loading a merge branch pulses.
class _CommitPainter extends CustomPainter {
  final double? pulled;
  final Animation<double> spin;
  final Color color;
  _CommitPainter(this.pulled, this.spin, this.color) : super(repaint: spin);

  @override
  void paint(Canvas canvas, Size size) {
    final count = pulled == null ? 3 : (pulled! * 3).floor().clamp(1, 3);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawLine(
        const Offset(30, 8), Offset(30, 14.0 + (count - 1) * 20), line);
    if (pulled == null) {
      canvas.drawPath(
          Path()
            ..moveTo(30, 14)
            ..cubicTo(52, 24, 52, 44, 30, 54),
          line..color = Gs.success);
    }
    final active = (spin.value * 3).floor() % 3;
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(Offset(30, 14.0 + i * 20),
          pulled == null && i == active ? 8 : 6, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_CommitPainter old) =>
      old.pulled != pulled || old.color != color;
}

/// Contribution-graph progress. A null [value] shows a travelling wave.
class GsGridProgress extends StatefulWidget {
  final double? value;
  const GsGridProgress({super.key, this.value});

  @override
  State<GsGridProgress> createState() => _GsGridProgressState();
}

class _GsGridProgressState extends State<GsGridProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(GsGridProgress old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.value == null) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Progress',
        value: widget.value == null
            ? 'Working'
            : '${(widget.value! * 100).round()}%',
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            size: const Size(double.infinity, 46),
            painter: _GridPainter(
                widget.value, _c.value, Gs.accent, Gs.of(context).sunken),
          ),
        ),
      );
}

class _GridPainter extends CustomPainter {
  final double? value;
  final double phase;
  final Color on, off;
  _GridPainter(this.value, this.phase, this.on, this.off);

  @override
  void paint(Canvas canvas, Size size) {
    const cols = 16, rows = 3, gap = 4.0;
    final w = (size.width - gap * (cols - 1)) / cols;
    final h = (size.height - gap * (rows - 1)) / rows;
    final filled = ((value ?? 0).clamp(0.0, 1.0) * cols * rows).round();
    for (var c = 0; c < cols; c++) {
      for (var r = 0; r < rows; r++) {
        var color = off;
        if (value == null) {
          final d = (c / cols - phase).abs();
          final near = 1 - (math.min(d, 1 - d) * 5).clamp(0.0, 1.0);
          color = Color.lerp(off, on, near.toDouble())!;
        } else if (c * rows + r < filled) {
          color = on;
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(c * (w + gap), r * (h + gap), w, h),
              const Radius.circular(4)),
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.value != value ||
      old.phase != phase ||
      old.on != on ||
      old.off != off;
}

enum GsStepState { done, running, failed, queued }

/// Workflow steps drawn as commits on a branch.
class GsBranchProgress extends StatefulWidget {
  final List<(String, GsStepState)> steps;
  const GsBranchProgress({super.key, required this.steps});

  @override
  State<GsBranchProgress> createState() => _GsBranchProgressState();
}

class _GsBranchProgressState extends State<GsBranchProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  bool get _running => widget.steps.any((s) => s.$2 == GsStepState.running);

  @override
  void initState() {
    super.initState();
    if (_running) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(GsBranchProgress old) {
    super.didUpdateWidget(old);
    if (_running && !_c.isAnimating) _c.repeat(reverse: true);
    if (!_running) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Color _color(GsStepState s, Color idle) => switch (s) {
        GsStepState.done => Gs.success,
        GsStepState.running => Gs.accent,
        GsStepState.failed => Gs.danger,
        GsStepState.queued => idle,
      };

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final done = widget.steps.where((s) => s.$2 == GsStepState.done).length;
    final running =
        widget.steps.where((s) => s.$2 == GsStepState.running).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (var i = 0; i < widget.steps.length; i++) ...[
              if (i > 0)
                Container(
                    width: 16,
                    height: 3,
                    color: _color(widget.steps[i].$2, g.sunken)),
              AnimatedBuilder(
                animation: _c,
                builder: (_, __) => Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _color(widget.steps[i].$2, g.sunken),
                    boxShadow: widget.steps[i].$2 == GsStepState.running
                        ? [
                            BoxShadow(
                                color: Gs.accent.withValues(alpha: 0.3),
                                spreadRadius: 5 * _c.value)
                          ]
                        : null,
                  ),
                ),
              ),
            ],
          ]),
        ),
        Text(
            running.isNotEmpty
                ? running.first.$1
                : '$done of ${widget.steps.length} steps passed',
            style: g.caption),
      ],
    );
  }
}

/// Segmented language bar. Tap a segment or its name to expand it.
class GsLanguageBar extends StatefulWidget {
  final List<(String, double, Color)> parts;
  const GsLanguageBar({super.key, required this.parts});

  @override
  State<GsLanguageBar> createState() => _GsLanguageBarState();
}

class _GsLanguageBarState extends State<GsLanguageBar> {
  int _picked = 0;

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    void pick(int i) {
      buzz(HapticFeedback.selectionClick);
      setState(() => _picked = i);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 24,
          child: Row(children: [
            for (var i = 0; i < widget.parts.length; i++)
              Expanded(
                flex: math.max(30, (widget.parts[i].$2 * 1000).round()),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => pick(i),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: i == _picked ? 22 : 12,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                          color: widget.parts[i].$3,
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: Gs.s),
        Wrap(spacing: Gs.m, runSpacing: Gs.s, children: [
          for (var i = 0; i < widget.parts.length; i++)
            GestureDetector(
              onTap: () => pick(i),
              child: Text(
                  '${widget.parts[i].$1} ${(widget.parts[i].$2 * 100).toStringAsFixed(1)}%',
                  style: i == _picked
                      ? g.body.copyWith(fontWeight: FontWeight.w700)
                      : g.caption),
            ),
        ]),
      ],
    );
  }
}

/// Fills while held; letting go early cancels.
class GsHoldButton extends StatefulWidget {
  final String text;
  final VoidCallback onConfirmed;
  const GsHoldButton(this.text, {super.key, required this.onConfirmed});

  @override
  State<GsHoldButton> createState() => _GsHoldButtonState();
}

class _GsHoldButtonState extends State<GsHoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        widget.onConfirmed();
      }
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _cancel() {
    if (_c.status != AnimationStatus.completed) _c.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Semantics(
      button: true,
      label: widget.text,
      // Screen readers activate it directly: holding is not available there.
      onTap: widget.onConfirmed,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) => _c.forward(),
        onPointerUp: (_) => _cancel(),
        onPointerCancel: (_) => _cancel(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Gs.pill),
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => Container(
              height: 56,
              color: g.sunken,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: _c.value,
                      heightFactor: 1,
                      child: ColoredBox(color: Gs.accent),
                    ),
                  ),
                  Text(widget.text, style: g.heading),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Row with a swipe action on each side. The row springs back afterwards.
class GsSwipeRow extends StatefulWidget {
  final Widget child;
  final String? rightLabel;
  final VoidCallback? onSwipeRight;
  final String? leftLabel;
  final VoidCallback? onSwipeLeft;
  const GsSwipeRow({
    super.key,
    required this.child,
    this.rightLabel,
    this.onSwipeRight,
    this.leftLabel,
    this.onSwipeLeft,
  });

  @override
  State<GsSwipeRow> createState() => _GsSwipeRowState();
}

class _GsSwipeRowState extends State<GsSwipeRow> {
  static const _trigger = 90.0;
  double _dx = 0;
  bool _dragging = false;

  void _update(double delta) {
    final next = (_dx + delta).clamp(
        widget.onSwipeLeft == null ? 0.0 : -140.0,
        widget.onSwipeRight == null ? 0.0 : 140.0).toDouble();
    if (_dx.abs() < _trigger && next.abs() >= _trigger) {
      buzz(HapticFeedback.mediumImpact);
    }
    setState(() => _dx = next);
  }

  void _end() {
    final at = _dx;
    setState(() {
      _dx = 0;
      _dragging = false;
    });
    if (at >= _trigger) widget.onSwipeRight?.call();
    if (at <= -_trigger) widget.onSwipeLeft?.call();
  }

  Widget _side(Color color, String label, Alignment align) => Positioned.fill(
        child: ColoredBox(
          color: color,
          child: Align(
            alignment: align,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gs.l),
              child: Text(label,
                  style: const TextStyle(
                      color: Gs.obsidian, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => GestureDetector(
        onHorizontalDragStart: (_) => setState(() => _dragging = true),
        onHorizontalDragUpdate: (d) => _update(d.delta.dx),
        onHorizontalDragEnd: (_) => _end(),
        onHorizontalDragCancel: () => setState(() {
          _dx = 0;
          _dragging = false;
        }),
        child: ClipRect(
          child: Stack(
            children: [
              if (_dx > 0)
                _side(Gs.accent, widget.rightLabel ?? '', Alignment.centerLeft),
              if (_dx < 0)
                _side(Gs.success, widget.leftLabel ?? '', Alignment.centerRight),
              AnimatedContainer(
                duration:
                    _dragging ? Duration.zero : const Duration(milliseconds: 200),
                transform: Matrix4.translationValues(_dx, 0, 0),
                color: Gs.of(context).surface,
                child: widget.child,
              ),
            ],
          ),
        ),
      );
}

/// Long-press menu that fans out around the finger.
class GsRadialMenu extends StatelessWidget {
  final Widget child;
  final List<(String, VoidCallback)> actions;
  const GsRadialMenu({super.key, required this.child, required this.actions});

  Future<void> _open(BuildContext context, Offset at) async {
    buzz(HapticFeedback.mediumImpact);
    final picked = await showGeneralDialog<int>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (ctx, a, _) {
        final g = Gs.of(ctx);
        final size = MediaQuery.of(ctx).size;
        final cx = at.dx.clamp(120.0, math.max(120.0, size.width - 120)).toDouble();
        final cy = at.dy.clamp(150.0, size.height - 60).toDouble();
        return AnimatedBuilder(
          animation: a,
          builder: (_, __) => Stack(children: [
            for (var i = 0; i < actions.length; i++)
              () {
                final step = actions.length == 1 ? 0.0 : i / (actions.length - 1);
                final angle = math.pi * (1.15 + 0.7 * step);
                final r = 96 * Curves.easeOutBack.transform(a.value);
                return Positioned(
                  left: cx + math.cos(angle) * r - 32,
                  top: cy + math.sin(angle) * r - 32,
                  child: Semantics(
                    button: true,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(ctx, i),
                      child: Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: g.sunken,
                            shape: BoxShape.circle,
                            border: Border.all(color: Gs.accent, width: 2)),
                        child: Text(actions[i].$1,
                            style: g.caption.copyWith(
                                color: g.text,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.none)),
                      ),
                    ),
                  ),
                );
              }(),
          ]),
        );
      },
    );
    if (picked != null) actions[picked].$2();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onLongPressStart: (d) => _open(context, d.globalPosition),
        child: child,
      );
}
