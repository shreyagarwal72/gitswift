import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import '../services/device_prefs.dart';
import '../theme/app_theme.dart';

/// Smooth theme switching. Just before the theme (light/dark, AMOLED or
/// accent) changes, the current frame is captured. The new theme paints
/// underneath while that snapshot fades away on top, so the whole app eases
/// from one look to the other in one motion instead of snapping.
class GsThemeTransition extends StatefulWidget {
  final Widget child;
  const GsThemeTransition({super.key, required this.child});

  @override
  State<GsThemeTransition> createState() => _GsThemeTransitionState();
}

class _GsThemeTransitionState extends State<GsThemeTransition>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _boundary = GlobalKey();
  ui.Image? _snapshot;
  double _ratio = 1;

  late final AnimationController _fade = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _clear();
    });
  late final Animation<double> _opacity =
      ReverseAnimation(CurvedAnimation(parent: _fade, curve: Curves.easeInOutCubic));

  @override
  void initState() {
    super.initState();
    AppTheme.onBeforeChange = _capture;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (AppTheme.onBeforeChange == _capture) AppTheme.onBeforeChange = null;
    _fade.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  /// The phone switched between light and dark while the app follows it.
  /// The old frame is still on screen at this point, so it can be captured.
  @override
  void didChangePlatformBrightness() {
    if (AppTheme.themeMode.value == GsThemeMode.system) _capture();
  }

  void _clear() {
    if (!mounted) return;
    setState(() {
      _snapshot?.dispose();
      _snapshot = null;
    });
  }

  void _capture() {
    if (!mounted ||
        reduceMotion.value ||
        MediaQuery.of(context).disableAnimations) {
      return;
    }
    final box = _boundary.currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary || !box.hasSize) return;
    try {
      final ratio = View.of(context).devicePixelRatio;
      final image = box.toImageSync(pixelRatio: ratio);
      setState(() {
        _snapshot?.dispose();
        _snapshot = image;
        _ratio = ratio;
      });
      _fade.forward(from: 0);
    } catch (_) {
      // No snapshot, so the theme simply switches without the fade.
    }
  }

  @override
  Widget build(BuildContext context) {
    final snap = _snapshot;
    return Stack(
      alignment: Alignment.topLeft,
      children: [
        Positioned.fill(
          child: RepaintBoundary(key: _boundary, child: widget.child),
        ),
        if (snap != null)
          Positioned.fill(
            child: IgnorePointer(
              child: RawImage(
                image: snap,
                scale: _ratio,
                fit: BoxFit.fill,
                opacity: _opacity,
                filterQuality: FilterQuality.low,
              ),
            ),
          ),
      ],
    );
  }
}
