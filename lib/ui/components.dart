import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'icons.dart';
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
                  HapticFeedback.selectionClick();
                  widget.onTap!();
                },
          child: AnimatedScale(
            scale: _down ? 0.96 : 1,
            duration: const Duration(milliseconds: 100),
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
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: primary ? Gs.onAccent : g.text))
              : Text(text,
                  textAlign: TextAlign.center,
                  style: g.heading
                      .copyWith(color: primary ? Gs.onAccent : g.text)),
        ),
      ),
    );
  }
}

/// Needs a Material ancestor (any Scaffold provides one).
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
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        obscureText: obscure,
        onChanged: onChanged,
        style: g.body,
        cursorColor: Gs.accent,
        decoration:
            InputDecoration.collapsed(hintText: hint, hintStyle: g.caption),
      ),
    );
  }
}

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
    return Wrap(
      spacing: Gs.s,
      children: [
        for (var i = 0; i < labels.length; i++)
          Pressable(
            onTap: () => onChanged(i),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: i == selected ? g.text : g.sunken,
                borderRadius: BorderRadius.circular(Gs.pill),
              ),
              child: Text(labels[i],
                  style: g.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: i == selected ? g.bg : g.muted)),
            ),
          ),
      ],
    );
  }
}

class GsIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  const GsIconButton(this.icon,
      {super.key, required this.label, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) => Pressable(
        label: label,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: color ?? Gs.of(context).text, size: 24),
        ),
      );
}

/// Tappable list row: leading icon, title, optional subtitle.
class GsRow extends StatelessWidget {
  final IconData? icon;
  final GsGlyph? glyph;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final bool mono;
  final bool card;
  final VoidCallback? onTap;
  const GsRow({
    super.key,
    this.icon,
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
            if (glyph != null)
              GsIcon(glyph!, color: iconColor ?? g.muted)
            else
              Icon(icon, color: iconColor ?? g.muted, size: 22),
            const SizedBox(width: Gs.m),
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
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.3, end: 1),
        duration: const Duration(milliseconds: 700),
        builder: (context, v, _) => Opacity(
          opacity: v,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: Gs.of(context).sunken,
              borderRadius: BorderRadius.circular(Gs.radius),
            ),
          ),
        ),
      );
}

class GsState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const GsState(this.message, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) => GsCard(
        child: Column(
          children: [
            Text(message,
                textAlign: TextAlign.center, style: Gs.of(context).caption),
            if (onRetry != null) ...[
              const SizedBox(height: Gs.m),
              GsButton('Retry', onTap: onRetry, primary: false),
            ],
          ],
        ),
      );
}

Future<T?> showGsSheet<T>(BuildContext context, Widget child) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, a, __, c) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero)
            .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: c,
      ),
      pageBuilder: (context, _, __) => Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          color: Gs.of(context).surface,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(Gs.radius)),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Gs.l),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        ),
      ),
    );

/// Floating navigation with a centre action.
class GsDock extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onChanged;
  final VoidCallback onAdd;
  const GsDock({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    const items = [
      (Icons.home_rounded, 'Home'),
      (Icons.explore_rounded, 'Explore'),
      (Icons.notifications_rounded, 'Inbox'),
      (Icons.person_rounded, 'Profile'),
    ];
    Widget item(int i) => Pressable(
          label: items[i].$2,
          onTap: () => onChanged(i),
          child: Container(
            width: 52,
            height: 48,
            decoration: BoxDecoration(
              color: i == selected ? g.sunken : null,
              borderRadius: BorderRadius.circular(Gs.pill),
            ),
            child: Icon(items[i].$1,
                color: i == selected ? Gs.accent : g.muted),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(Gs.s),
      decoration: BoxDecoration(
        color: g.surface,
        borderRadius: BorderRadius.circular(Gs.pill),
        boxShadow: const [
          BoxShadow(
              color: Color(0x26000000), blurRadius: 24, offset: Offset(0, 8)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          item(0),
          item(1),
          Pressable(
            label: 'Create',
            onTap: onAdd,
            child: const CircleAvatar(
              radius: 25,
              backgroundColor: Gs.accent,
              child: Icon(Icons.add_rounded, color: Gs.onAccent),
            ),
          ),
          item(2),
          item(3),
        ],
      ),
    );
  }
}
