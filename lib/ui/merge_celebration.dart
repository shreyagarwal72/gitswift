import '../services/device_prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'octo_state.dart';
import 'tokens.dart';

/// A short lightning strike and cheering octopus after a merge. It sits in the
/// root overlay, so it stays up while the pull request page closes.
void showMergeCelebration(BuildContext context, {String title = 'Merged!'}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Celebration(title: title, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
  if (haptics.value) HapticFeedback.heavyImpact();
}

class _Celebration extends StatefulWidget {
  final String title;
  final VoidCallback onDone;
  const _Celebration({required this.title, required this.onDone});

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
    // The timing must hold even when animations are off.
    animationBehavior: AnimationBehavior.preserve,
  );
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_finish);
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    final g = Gs.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = _c.value;
          final opacity =
              still ? 1.0 : (t < 0.1 ? t * 10 : (t > 0.8 ? (1 - t) * 5 : 1.0));
          return Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: ColoredBox(
              color: const Color(0xD9000000),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!still) CustomPaint(painter: _Strike(t, Gs.accent)),
                  child!,
                ],
              ),
            ),
          );
        },
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GsOctoState(OctoMood.cheering, size: 190),
              const SizedBox(height: Gs.l),
              Semantics(
                liveRegion: true,
                child: Text(
                  widget.title,
                  style: g.title.copyWith(
                    fontSize: Gs.fsDisplay,
                    color: const Color(0xFFFFFFFF),
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A bolt that drops from the top during the first part of the celebration.
class _Strike extends CustomPainter {
  final double t;
  final Color color;
  _Strike(this.t, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (t > 0.45) return;
    final grow = (t / 0.18).clamp(0.0, 1.0);
    final fade = 1 - ((t - 0.25) / 0.2).clamp(0.0, 1.0);
    final w = size.width, h = size.height * 0.36;
    final bolt = Path()
      ..moveTo(w * 0.62, 0)
      ..lineTo(w * 0.38, h * 0.55)
      ..lineTo(w * 0.52, h * 0.55)
      ..lineTo(w * 0.42, h)
      ..lineTo(w * 0.68, h * 0.4)
      ..lineTo(w * 0.53, h * 0.4)
      ..lineTo(w * 0.74, 0)
      ..close();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h * grow));
    canvas.drawPath(bolt, Paint()..color = color.withAlpha((255 * fade).round()));
  }

  @override
  bool shouldRepaint(_Strike old) => old.t != t || old.color != color;
}
