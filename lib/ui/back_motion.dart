// Predictive back, "Scale" variant with depth blur. Same numbers as Petal's
// PetalBackStyle.Scale, which is ported from InstallerX Revived's
// predictiveback engine (GPL-3.0-only).
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../services/device_prefs.dart';
import 'motion.dart';

const _minScale = 0.85;
const _corner = 28.0;
// Flutter sigma matching Android's 24dp blur radius.
const _blurSigma = 14.0;
const _dim = 0.40;
const _gestureCurve = Cubic(0.1, 0.1, 0.0, 1.0);
const _commitCurve = Curves.fastOutSlowIn;

double _scaleFor(double progress) =>
    _minScale + (1 - _minScale) * (1 - _gestureCurve.transform(progress));

/// The page transition of every GitSwift route. Opening is a small fade and
/// slide; going back by gesture uses the scale animation.
class GsBackTransition extends StatefulWidget {
  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;
  const GsBackTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  @override
  State<GsBackTransition> createState() => _GsBackTransitionState();
}

class _GsBackTransitionState extends State<GsBackTransition>
    with WidgetsBindingObserver {
  // True from the first touch until the route is at rest again or gone.
  bool _gesture = false;
  // Finger progress at release, set once the back is committed.
  double? _released;
  bool _fromRight = false;
  double _touchY = 0;
  // In-app edge drag, for phones using button navigation.
  double? _dragX;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.animation.addStatusListener(_onStatus);
  }

  @override
  void didUpdateWidget(GsBackTransition old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      old.animation.removeStatusListener(_onStatus);
      widget.animation.addStatusListener(_onStatus);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    // A cancelled gesture has finished returning.
    if (status == AnimationStatus.completed && _gesture && mounted) {
      setState(() => _gesture = false);
    }
  }

  ModalRoute<dynamic>? get _route => ModalRoute.of(context);

  bool _start(double progress, bool fromRight, double touchY) {
    if (!mounted || GsMotion.reduced(context)) return false;
    final route = _route;
    if (route == null || !route.isCurrent || !route.popGestureEnabled) {
      return false;
    }
    setState(() {
      _gesture = true;
      _released = null;
      _fromRight = fromRight;
      _touchY = touchY;
    });
    route.handleStartBackGesture(progress: _routeValue(progress));
    return true;
  }

  // Never exactly 1: the route turns opaque there and hides the page below.
  double _routeValue(double progress) => 1 - progress.clamp(0.001, 1.0);

  void _update(double progress) =>
      _route?.handleUpdateBackGestureProgress(progress: _routeValue(progress));

  void _commit() {
    final route = _route;
    if (route == null) return;
    GsHaptics.select();
    setState(() => _released = 1 - widget.animation.value);
    route.handleCommitBackGesture();
  }

  void _cancel() => _route?.handleCancelBackGesture();

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    // Button presses also arrive here; they have no touch to follow.
    if (backEvent.isButtonEvent) return false;
    return _start(backEvent.progress, backEvent.swipeEdge == SwipeEdge.right,
        backEvent.touchOffset?.dy ?? 0);
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    _touchY = backEvent.touchOffset?.dy ?? _touchY;
    _update(backEvent.progress);
  }

  @override
  void handleCommitBackGesture() => _commit();

  @override
  void handleCancelBackGesture() => _cancel();

  void _dragStart(DragStartDetails d) {
    if (d.globalPosition.dx > 64) return;
    if (_start(0, false, d.globalPosition.dy)) _dragX = 0;
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (_dragX == null) return;
    final width = MediaQuery.sizeOf(context).width;
    _dragX = (_dragX! + d.delta.dx).clamp(0.0, width);
    _touchY = d.globalPosition.dy;
    _update(_dragX! / width);
  }

  void _dragEnd(double velocity) {
    final x = _dragX;
    if (x == null) return;
    _dragX = null;
    if (x > MediaQuery.sizeOf(context).width * 0.28 || velocity > 420) {
      _commit();
    } else {
      _cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (GsMotion.reduced(context)) return widget.child;
    final canPop = !(_route?.isFirst ?? true);
    final page = AnimatedBuilder(
      animation:
          Listenable.merge([widget.animation, widget.secondaryAnimation]),
      child: widget.child,
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        final value = widget.animation.value;
        final released = _released;

        var scale = 1.0;
        var shiftX = 0.0;
        var scrim = 0.0;
        if (released != null) {
          final t = 1 - value;
          final post = _commitCurve.transform(t);
          scale = lerpDouble(_scaleFor(released), _minScale, post)!;
          shiftX = post * size.width;
          scrim = 1 - t;
        } else if (_gesture) {
          final progress = 1 - value;
          scale = _scaleFor(progress);
          // Quick ramp so the blur does not snap on or off at the ends.
          scrim = (progress / 0.05).clamp(0.0, 1.0);
        }
        final shrink = ((1 - scale) / (1 - _minScale)).clamp(0.0, 1.0);
        final radius = BorderRadius.circular(_corner * shrink);
        final origin = Alignment(
          _fromRight ? -0.6 : 0.6,
          size.height > 0
              ? (_touchY / size.height).clamp(0.1, 0.9) * 2 - 1
              : 0,
        );

        // How far a newer page covers this one. Held at rest while that page
        // is being dragged away, so the revealed screen does not slide.
        final dragged = Navigator.of(context).userGestureInProgress;
        final covered = dragged
            ? 0.0
            : GsMotion.standard.transform(widget.secondaryAnimation.value);
        final shown =
            _gesture ? 1.0 : GsMotion.standard.transform(value.clamp(0.0, 1.0));

        return Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: BackdropFilter(
                enabled: scrim > 0,
                filter: ImageFilter.blur(
                  sigmaX: _blurSigma * scrim,
                  sigmaY: _blurSigma * scrim,
                  tileMode: TileMode.clamp,
                ),
                child: ColoredBox(
                  color: Color.fromRGBO(0, 0, 0, _dim * scrim),
                ),
              ),
            ),
            FractionalTranslation(
              translation: Offset(-0.04 * covered, 0),
              child: Opacity(
                opacity: (1 - 0.28 * covered) * shown,
                child: Transform.translate(
                  offset: Offset(
                      shiftX + (_gesture ? 0 : 0.06 * size.width * (1 - shown)),
                      0),
                  child: Transform.scale(
                    scale: scale,
                    alignment: origin,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        boxShadow: shrink > 0
                            ? [
                                BoxShadow(
                                  color:
                                      Color.fromRGBO(0, 0, 0, 0.35 * shrink),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: ClipRRect(borderRadius: radius, child: child),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: canPop ? _dragStart : null,
      onHorizontalDragUpdate: canPop ? _dragUpdate : null,
      onHorizontalDragEnd:
          canPop ? (d) => _dragEnd(d.primaryVelocity ?? 0) : null,
      onHorizontalDragCancel: canPop ? () => _dragEnd(0) : null,
      child: page,
    );
  }
}
