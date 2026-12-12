import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../tokens.dart';
import 'splash_painter.dart';

/// Plays the splash over [child] on cold start. It leaves once the animation
/// has finished and [ready] is true. Tapping skips the animation.
class SplashGate extends StatefulWidget {
  final bool ready;
  final VoidCallback? onDone;
  final Widget child;

  const SplashGate({
    super.key,
    required this.ready,
    required this.child,
    this.onDone,
  });

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (SplashPainter.length * 1000).round()),
  );
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  bool _started = false;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((_) => _leaveIfReady());
    _exit.addStatusListener((status) {
      if (status != AnimationStatus.completed || !mounted) return;
      setState(() => _gone = true);
      widget.onDone?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // With animations turned off, show the finished picture straight away.
    if (MediaQuery.of(context).disableAnimations) {
      _intro.value = 1;
    } else {
      _intro.forward();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _leaveIfReady();
    });
  }

  @override
  void didUpdateWidget(SplashGate old) {
    super.didUpdateWidget(old);
    if (widget.ready && !old.ready) _leaveIfReady();
  }

  void _leaveIfReady() {
    if (widget.ready && _intro.isCompleted && _exit.isDismissed) {
      _exit.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The child stays first in the Stack so it is never rebuilt from scratch.
    return Stack(
      children: [
        widget.child,
        if (!_gone)
          Positioned.fill(
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _intro.value = 1,
                child: Semantics(
                  label: 'GitSwift is starting',
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_intro, _exit]),
                    builder: (_, __) {
                      final out = Curves.easeInCubic.transform(_exit.value);
                      return Opacity(
                        opacity: 1 - out,
                        child: ColoredBox(
                          color: Gs.obsidian,
                          child: Transform.scale(
                            scale: 1 + 0.18 * out,
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: SplashPainter(
                                  _intro.value * SplashPainter.length),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
