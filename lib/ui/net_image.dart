import 'package:flutter/widgets.dart';
import 'motion.dart';

/// Network image with smooth fade-in and optional fallback widget.
class GsNetImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? fallback;

  const GsNetImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) {
      return fallback ?? SizedBox(width: width, height: height);
    }
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      frameBuilder: (ctx, child, frame, wasSync) {
        if (wasSync || GsMotion.reduced(ctx)) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: GsMotion.fast,
          curve: GsMotion.standard,
          child: child,
        );
      },
      errorBuilder: (_, __, ___) =>
          fallback ?? SizedBox(width: width, height: height),
    );
  }
}
