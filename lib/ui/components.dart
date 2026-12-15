import '../services/device_prefs.dart';
import 'octo_state.dart';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'dart:ui';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show RenderCustomPaint;
import 'package:flutter/widgets.dart';
import 'colors.dart';
import 'icons.dart';
import 'motion.dart';
import 'surface.dart';
import 'text_input.dart';
import 'tokens.dart';

/// Press-to-shrink feedback used by every tappable component.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  const Pressable({super.key, required this.child, this.onTap, this.label});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) => Semantics(
        button: widget.onTap != null,
        label: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onTap == null ? null : (_) => _set(true),
          onTapUp: widget.onTap == null ? null : (_) => _set(false),
          onTapCancel: widget.onTap == null ? null : () => _set(false),
          onTap: widget.onTap == null
              ? null
              : () {
                  buzz(HapticFeedback.selectionClick);
                  widget.onTap!();
                },
          child: AnimatedScale(
            scale: _down ? 0.96 : 1,
            duration: GsMotion.of(context, GsMotion.fast),
            curve: _down ? GsMotion.standard : Curves.easeOutBack,
            child: widget.child,
          ),
        ),
      );
}

class GsCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  const GsCard({super.key, required this.child, this.color, this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(Gs.m + 2),
          decoration: BoxDecoration(
            color: color ?? Gs.of(context).surface,
            borderRadius: BorderRadius.circular(Gs.radius),
          ),
          child: child,
        ),
      );
}

/// Small text-only button.
class GsTextButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final TextStyle? style;
  const GsTextButton(this.text, {super.key, this.onTap, this.style});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Text(text,
                style: style ??
                    TextStyle(
                        fontSize: Gs.fsSub,
                        fontWeight: FontWeight.w700,
                        color: Gs.of(context).accentText)),
          ),
        ),
      );
}

class GsButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool primary;
  final bool loading;
  const GsButton(this.text,
      {super.key, this.onTap, this.primary = true, this.loading = false});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Pressable(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          decoration: BoxDecoration(
            color: primary ? Gs.accent : g.sunken,
            borderRadius: BorderRadius.circular(Gs.pill),
          ),
          child: loading
              // Keeps the spinner square when the button is stretched.
              ? Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: GsSpinner(color: primary ? Gs.onAccent : g.text))
              : Text(text,
                  textAlign: TextAlign.center,
                  style: g.heading
                      .copyWith(color: primary ? Gs.onAccent : g.text)),
        ),
      ),
    );
  }
}

class GsInput extends StatelessWidget {
  final TextEditingController? controller;
  final String hint;
  final int maxLines;
  final bool obscure;
  final ValueChanged<String>? onChanged;
  const GsInput({
    super.key,
    this.controller,
    required this.hint,
    this.maxLines = 1,
    this.obscure = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: g.sunken,
        borderRadius: BorderRadius.circular(Gs.radius),
      ),
      child: GsTextInput(
        controller: controller,
        maxLines: maxLines,
        obscureText: obscure,
        onChanged: onChanged,
        style: g.body,
        cursorColor: Gs.accent,
        hint: hint,
        hintStyle: g.caption,
      ),
    );
  }
}

/// Segmented pill track with intrinsic-width segments. Use inside a
/// horizontal scroll view for long label lists; use [GsSegmented] when the
/// labels fit in equal columns.
class GsTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const GsTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: g.sunken,
        borderRadius: BorderRadius.circular(Gs.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            Pressable(
              label: labels[i],
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: GsMotion.of(context, GsMotion.fast),
                curve: GsMotion.standard,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: i == selected
                      ? (g.dark ? Gs.accent : const Color(0xFF121212))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(Gs.pill),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: i == selected ? 7 : 0,
                    height: 7,
                    margin: EdgeInsets.only(right: i == selected ? 6 : 0),
                    decoration: BoxDecoration(
                        color: g.dark ? Gs.onAccent : Gs.accent,
                        shape: BoxShape.circle),
                  ),
                  Text(labels[i],
                      style: TextStyle(
                          fontSize: Gs.fsLead,
                          fontWeight: FontWeight.w600,
                          color: i == selected
                              ? (g.dark ? Gs.onAccent : Colors.white)
                              : g.text)),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class GsIconButton extends StatelessWidget {
  final GsGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  const GsIconButton(this.glyph,
      {super.key, required this.label, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) => Pressable(
        label: label,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: GsIcon(glyph, size: 24, color: color)),
        ),
      );
}

/// Tappable list row: leading icon, title, optional subtitle.
class GsRow extends StatelessWidget {
  final GsGlyph? glyph;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final bool mono;
  final bool card;
  final VoidCallback? onTap;
  const GsRow({
    super.key,
    this.glyph,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.mono = false,
    this.card = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Pressable(
      onTap: onTap,
      child: Container(
        decoration: card
            ? BoxDecoration(
                color: g.surface,
                borderRadius: BorderRadius.circular(Gs.radius))
            : null,
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: Gs.m, vertical: 10),
        child: Row(
          children: [
            if (glyph != null) ...[
              GsIcon(glyph!, color: iconColor ?? g.muted),
              const SizedBox(width: Gs.m),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: mono
                          ? g.code
                          : g.body.copyWith(fontWeight: FontWeight.w600)),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: mono ? g.code.copyWith(color: g.muted) : g.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loading placeholder, empty state and error state.
class GsSkeleton extends StatelessWidget {
  final double height;
  const GsSkeleton({super.key, this.height = 80});
  @override
  Widget build(BuildContext context) => _Pulse(height: height);
}

class _Pulse extends StatefulWidget {
  final double height;
  const _Pulse({required this.height});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void initState() {
    super.initState();
    // One sweep, then rest, so the screen can settle.
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Container(
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Gs.radius),
          gradient: LinearGradient(
            begin: Alignment(-3 + 4 * _c.value, 0),
            end: Alignment(-1 + 4 * _c.value, 0),
            colors: [g.sunken, g.line, g.sunken],
          ),
        ),
      ),
    );
  }
}

class GsState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const GsState(this.message, {super.key, this.onRetry});

  @override
  // Full width, natural height, wherever it is placed. Without this the card
  // is only as wide as its text and as tall as the screen.
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: SizedBox(
          width: double.infinity,
          child: GsCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GsOctoState(octoMoodFor(message)),
                const SizedBox(height: Gs.s),
                Text(message,
                    textAlign: TextAlign.center, style: Gs.of(context).caption),
                if (onRetry != null) ...[
                  const SizedBox(height: Gs.m),
                  GsButton('Retry', onTap: onRetry, primary: false),
                ],
              ],
            ),
          ),
        ),
      );
}

/// [title] switches to the obsidian sheet with a drag handle and heading.
Future<T?> showGsSheet<T>(BuildContext context, Widget child,
        {String? title}) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: const Color(0x00000000),
      transitionDuration: GsMotion.of(context, GsMotion.base),
      transitionBuilder: (_, a, __, c) => c,
      pageBuilder: (ctx, anim, __) => _GsDraggableSheet(
        animation: anim,
        title: title,
        child: child,
      ),
    );

class _GsDraggableSheet extends StatefulWidget {
  final Animation<double> animation;
  final String? title;
  final Widget child;
  const _GsDraggableSheet({
    required this.animation,
    required this.title,
    required this.child,
  });

  @override
  State<_GsDraggableSheet> createState() => _GsDraggableSheetState();
}

class _GsDraggableSheetState extends State<_GsDraggableSheet> {
  double _dragY = 0;
  bool _dragging = false;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: widget.animation,
      curve: GsMotion.standard,
    );
    final dragFactor = (1.0 - (_dragY.clamp(0.0, 320.0) / 320.0)).clamp(0.0, 1.0);
    final topRadius = _expanded ? 12.0 : 28.0;

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: AnimatedBuilder(
              animation: curved,
              builder: (_, __) => ColoredBox(
                color: Color.fromRGBO(
                    0, 0, 0, 0.54 * curved.value * dragFactor),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                .animate(curved),
            child: GestureDetector(
              onVerticalDragStart: (_) => setState(() => _dragging = true),
              onVerticalDragUpdate: (d) {
                setState(() {
                  _dragY = (_dragY + d.delta.dy).clamp(-120.0, 600.0);
                });
              },
              onVerticalDragEnd: (d) {
                final vel = d.primaryVelocity ?? 0;
                if (_dragY > 90 || vel > 600) {
                  GsHaptics.select();
                  Navigator.of(context).pop();
                } else if (_dragY < -45 || vel < -500) {
                  GsHaptics.select();
                  setState(() {
                    _dragging = false;
                    _expanded = true;
                    _dragY = 0;
                  });
                } else {
                  setState(() {
                    _dragging = false;
                    if (_dragY > 30) _expanded = false;
                    _dragY = 0;
                  });
                }
              },
              onVerticalDragCancel: () => setState(() {
                _dragging = false;
                _dragY = 0;
              }),
              child: AnimatedContainer(
                duration: _dragging
                    ? Duration.zero
                    : GsMotion.of(context, GsMotion.base),
                curve: Curves.easeOutBack,
                transform: Matrix4.translationValues(0, _dragY.clamp(0.0, 600.0), 0),
                child: GsSurface(
                  color: widget.title == null
                      ? Gs.of(context).surface
                      : Gs.obsidian,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(topRadius)),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(Gs.l),
                      child: SizedBox(
                        width: double.infinity,
                        child: widget.title == null
                            ? widget.child
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Center(
                                    child: Container(
                                      width: 48,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF777777),
                                        borderRadius:
                                            BorderRadius.circular(Gs.pill),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: Gs.m),
                                  Text(widget.title!,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: Gs.fsLarge,
                                          fontWeight: FontWeight.w800)),
                                  const SizedBox(height: Gs.m),
                                  widget.child,
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Commit-line loader: commits light up one by one along a branch.
/// Three commits when small; four and a side branch from size 28 up.
/// All lit and still when animations are turned off.
class GsSpinner extends StatefulWidget {
  final double size;
  final Color? color;
  const GsSpinner({super.key, this.size = 20, this.color});

  @override
  State<GsSpinner> createState() => _GsSpinnerState();
}

class _GsSpinnerState extends State<GsSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _CommitLinePainter(_c, widget.color ?? Gs.accent),
        ),
      );
}

class _CommitLinePainter extends CustomPainter {
  final Animation<double> t;
  final Color color;
  _CommitLinePainter(this.t, this.color) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final large = w >= 28;
    final count = large ? 4 : 3;
    final r = w * (large ? 0.09 : 0.13);
    final dim = color.withValues(alpha: 0.28);
    final y = size.height * (large ? 0.62 : 0.5);
    double x(int i) => r + i * (w - 2 * r) / (count - 1);
    // One extra beat so the full line is seen before it restarts.
    final lit = t.value >= 1 ? count : (t.value * (count + 1)).floor();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, w * 0.07);
    for (var i = 1; i < count; i++) {
      canvas.drawLine(Offset(x(i - 1), y), Offset(x(i), y),
          line..color = i < lit ? color : dim);
    }
    if (large) {
      final top = Offset(x(2), size.height * 0.24);
      canvas.drawPath(
          Path()
            ..moveTo(x(1), y)
            ..quadraticBezierTo(x(1), top.dy, top.dx, top.dy),
          line..color = lit > 2 ? color : dim);
      canvas.drawCircle(top, r, Paint()..color = lit > 2 ? color : dim);
    }
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(
          Offset(x(i), y), r, Paint()..color = i < lit ? color : dim);
    }
  }

  @override
  bool shouldRepaint(_CommitLinePainter old) => old.color != color;
}

/// Rounded search box: magnifier, text field and submit/change callbacks.
class GsSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  const GsSearchField({
    super.key,
    this.controller,
    required this.hint,
    this.onSubmitted,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: g.sunken,
        borderRadius: BorderRadius.circular(Gs.radius),
      ),
      child: Row(
        children: [
          GsIcon(GsGlyph.search, color: g.muted),
          const SizedBox(width: Gs.s),
          Expanded(
            child: GsTextInput(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: onSubmitted,
              onChanged: onChanged,
              style: g.body,
              cursorColor: Gs.accent,
              hint: hint,
              hintStyle: g.caption,
            ),
          ),
        ],
      ),
    );
  }
}

/// Card with a tappable heading that shows or hides [children].
class GsExpandable extends StatefulWidget {
  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;
  const GsExpandable({
    super.key,
    required this.title,
    required this.children,
    this.initiallyExpanded = true,
  });

  @override
  State<GsExpandable> createState() => _GsExpandableState();
}

class _GsExpandableState extends State<GsExpandable> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Container(
      decoration: BoxDecoration(
        color: g.surface,
        borderRadius: BorderRadius.circular(Gs.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            label: widget.title,
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(Gs.m + 2),
              child: Row(
                children: [
                  Expanded(child: Text(widget.title, style: g.heading)),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: GsIcon(GsGlyph.chevronDown, color: g.muted),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.only(bottom: Gs.s),
                    child: Column(children: widget.children),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Floating navigation with a centre action.
class GsDock extends StatefulWidget {
  final int selected;
  final ValueChanged<int> onChanged;
  final VoidCallback onAdd;

  /// How far a back gesture has got towards Home; the pill follows it.
  final ValueListenable<double>? backProgress;

  /// Shows a dot on Inbox.
  final bool unread;
  const GsDock({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.onAdd,
    this.unread = false,
    this.backProgress,
  });

  @override
  State<GsDock> createState() => _GsDockState();
}

class _GsDockState extends State<GsDock> {
  final _keys = List.generate(4, (i) => GlobalKey());
  static const _still = AlwaysStoppedAnimation<double>(0);
  bool _wasFollowing = false;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
        valueListenable: widget.backProgress ?? _still,
        builder: (context, back, _) => _dock(context, back),
      );

  Widget _dock(BuildContext context, double back) {
    final selected = widget.selected;
    final onChanged = widget.onChanged;
    final onAdd = widget.onAdd;
    final unread = widget.unread;
    final following = back > 0 && selected != 0;
    // No colour fade while the pill moves, or on the frame where it lands.
    final instant = following || _wasFollowing;
    _wasFollowing = following;
    const items = [
      (GsGlyph.home, 'Home'),
      (GsGlyph.explore, 'Explore'),
      (GsGlyph.inbox, 'Inbox'),
      (GsGlyph.person, 'Profile'),
    ];
    // The active tab stretches into an orange pill with its label.
    Widget item(int i) {
      final on = i == selected;
      // How orange this item's content is: handed to Home as the pill moves.
      final lit = !following
          ? (on ? 1.0 : 0.0)
          : on
              ? 1 - back
              : (i == 0 ? back : 0.0);
      final tint = Color.lerp(Colors.white70, Gs.onAccent, lit)!;
      return Pressable(
        key: _keys[i],
        label: items[i].$2,
        onTap: () => onChanged(i),
        child: AnimatedContainer(
          duration: instant ? Duration.zero : const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          height: 48,
          padding: EdgeInsets.symmetric(horizontal: on ? 14 : 11),
          decoration: BoxDecoration(
            color: on && !following ? Gs.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(Gs.pill),
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GsIcon(items[i].$1,
                        size: 24, color: tint),
                    if (unread && i == 2 && !on)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.4, end: 1.0),
                          duration: GsMotion.of(context, GsMotion.fast),
                          curve: Curves.easeOutBack,
                          builder: (_, s, child) =>
                              Transform.scale(scale: s, child: child),
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                                color: Gs.accent, shape: BoxShape.circle),
                          ),
                        ),
                      ),
                  ],
                ),
                if (on) ...[
                  const SizedBox(width: 6),
                  Text(items[i].$2,
                      style: TextStyle(
                          color: tint,
                          fontSize: Gs.fsSub,
                          fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final r = BorderRadius.circular(Gs.pill);
    // Soft ambient shadow sits outside the clip so the glass edge stays crisp.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: const [
          BoxShadow(
              color: Color(0x59000000), blurRadius: 32, offset: Offset(0, 12)),
          BoxShadow(
              color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: GsMotion.reduced(context)
            ? Container(
                padding: const EdgeInsets.all(Gs.s),
                decoration: BoxDecoration(
                  borderRadius: r,
                  color: Gs.obsidian,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      item(0),
                      const SizedBox(width: 4),
                      item(1),
                      const SizedBox(width: 4),
                      Pressable(
                        label: 'Create',
                        onTap: onAdd,
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16)),
                          child: const GsIcon(GsGlyph.add,
                              size: 26, color: Gs.obsidian),
                        ),
                      ),
                      const SizedBox(width: 4),
                      item(2),
                      const SizedBox(width: 4),
                      item(3),
                    ],
                  ),
                ),
              )
            : BackdropFilter(
          // Blur, then lift saturation so colours behind the glass stay rich
          // instead of turning grey, like iOS-style vibrancy.
          filter: ImageFilter.compose(
            outer: ColorFilter.matrix(_glassSaturation(1.6)),
            inner: ImageFilter.blur(
                sigmaX: 30, sigmaY: 30, tileMode: TileMode.mirror),
          ),
          child: CustomPaint(
            foregroundPainter: _GlassEdgePainter(r),
            child: Container(
              padding: const EdgeInsets.all(Gs.s),
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x3DFFFFFF), // lit top edge
                    Color(0x8C1A1A1F),
                    Color(0xA60E0E12),
                  ],
                  stops: [0.0, 0.38, 1.0],
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: CustomPaint(
                  painter: following
                      ? _DockFollowPainter(_keys[selected], _keys[0], back)
                      : null,
                  child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    item(0),
                    const SizedBox(width: 4),
                    item(1),
                    const SizedBox(width: 4),
                    Pressable(
                      label: 'Create',
                      onTap: onAdd,
                      child: Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: const [
                              BoxShadow(
                                  color: Color(0x40000000),
                                  blurRadius: 10,
                                  offset: Offset(0, 3)),
                            ]),
                        child: const GsIcon(GsGlyph.add,
                            size: 26, color: Gs.obsidian),
                      ),
                    ),
                    const SizedBox(width: 4),
                    item(2),
                    const SizedBox(width: 4),
                    item(3),
                  ],
                ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The orange pill while it travels from the current tab to Home. Drawn at
/// paint time, when both items have been laid out.
class _DockFollowPainter extends CustomPainter {
  final GlobalKey from, to;
  final double progress;
  const _DockFollowPainter(this.from, this.to, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    Rect? rectOf(GlobalKey key) {
      final box = key.currentContext?.findRenderObject();
      final row = key.currentContext
          ?.findAncestorRenderObjectOfType<RenderCustomPaint>();
      if (box is! RenderBox || row == null) return null;
      return MatrixUtils.transformRect(
          box.getTransformTo(row), Offset.zero & box.size);
    }

    final a = rectOf(from), b = rectOf(to);
    if (a == null || b == null) return;
    final rect = Rect.lerp(a, b, progress)!;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      Paint()..color = Gs.accent,
    );
  }

  @override
  bool shouldRepaint(_DockFollowPainter old) => true;
}

List<double> _glassSaturation(double s) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;
  return [
    sr + s, sg, sb, 0, 0, //
    sr, sg + s, sb, 0, 0,
    sr, sg, sb + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

/// 1px rim light: bright at the top, fading to a faint edge at the bottom,
/// plus a thin inner highlight just under the top edge.
class _GlassEdgePainter extends CustomPainter {
  final BorderRadius radius;
  const _GlassEdgePainter(this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = radius.toRRect(rect).deflate(0.5);
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x80FFFFFF), Color(0x14FFFFFF), Color(0x29FFFFFF)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(rect),
    );
    final inner = radius.toRRect(rect).deflate(1.5);
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.center,
          colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassEdgePainter old) => old.radius != radius;
}

/// Grouped slabs: rows sit 3px apart, with large corners on the outside of the
/// group and small ones between rows.
class GsGroup extends StatelessWidget {
  final String? label;
  final Widget? action;
  final Color? labelColor;
  final List<Widget> children;
  const GsGroup(
      {super.key,
      this.label,
      this.action,
      this.labelColor,
      required this.children});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    const outer = Radius.circular(Gs.radius), inner = Radius.circular(6);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: g.heading.copyWith(color: labelColor)),
                ),
                if (action != null) action!,
              ],
            ),
          ),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 3),
          GsSurface(
            color: g.surface,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.vertical(
              top: i == 0 ? outer : inner,
              bottom: i == children.length - 1 ? outer : inner,
            ),
            child: children[i],
          ),
        ],
      ],
    );
  }
}

/// Capsule progress bar in the accent colour. A null [value] shows a bar
/// that slides back and forth while the size is unknown.
class GsProgress extends StatefulWidget {
  final double? value;
  const GsProgress({super.key, this.value});

  @override
  State<GsProgress> createState() => _GsProgressState();
}

class _GsProgressState extends State<GsProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    if (widget.value == null) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(GsProgress old) {
    super.didUpdateWidget(old);
    if (widget.value == null && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (widget.value != null && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return SizedBox(
      height: 8,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          return ClipRRect(
            borderRadius: BorderRadius.circular(Gs.pill),
            child: Stack(
              children: [
                Container(color: g.sunken),
                if (widget.value != null)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: w * widget.value!.clamp(0.0, 1.0),
                    color: Gs.accent,
                  )
                else
                  AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) => Positioned(
                      left: (w * 0.65) * Curves.easeInOut.transform(_c.value),
                      width: w * 0.35,
                      top: 0,
                      bottom: 0,
                      child: Container(color: Gs.accent),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
