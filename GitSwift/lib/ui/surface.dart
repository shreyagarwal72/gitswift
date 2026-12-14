import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// A filled, optionally rounded block that clips its child. The plain
/// replacement for a Material sheet of paper.
class GsSurface extends StatelessWidget {
  final Color color;
  final BorderRadius? borderRadius;
  final Clip clipBehavior;
  final Widget child;
  const GsSurface({
    super.key,
    required this.color,
    this.borderRadius,
    this.clipBehavior = Clip.none,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final inner = clipBehavior == Clip.none
        ? child
        : ClipRRect(
            borderRadius: borderRadius ?? BorderRadius.zero,
            clipBehavior: clipBehavior,
            child: child,
          );
    return DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: borderRadius),
      child: inner,
    );
  }
}

/// Screen background that makes room for the keyboard.
class GsPage extends StatelessWidget {
  final Color? backgroundColor;
  final Widget body;
  final bool resizeToAvoidBottomInset;
  const GsPage({
    super.key,
    this.backgroundColor,
    required this.body,
    this.resizeToAvoidBottomInset = true,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = body;
    if (resizeToAvoidBottomInset) {
      content = Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: body,
        ),
      );
    }
    return ColoredBox(
      color: backgroundColor ?? Gs.of(context).bg,
      child: content,
    );
  }
}
