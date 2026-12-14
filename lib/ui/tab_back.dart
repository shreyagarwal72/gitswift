// The four main tabs, and the back gesture that returns to Home from the
// other three. Tabs are side by side, so this does not use the page scale.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../services/device_prefs.dart';
import 'motion.dart';

class GsTabStack extends StatefulWidget {
  final int index;
  final List<Widget> children;

  /// 0 at rest, 1 when the gesture has fully arrived at Home. The dock
  /// follows this.
  final ValueNotifier<double> progress;

  /// A back gesture has started on a tab other than Home.
  final VoidCallback onStart;

  /// The gesture was committed; the owner should select Home.
  final VoidCallback onHome;

  const GsTabStack({
    super.key,
    required this.index,
    required this.children,
    required this.progress,
    required this.onStart,
    required this.onHome,
  });

  @override
  State<GsTabStack> createState() => _GsTabStackState();
}

class _GsTabStackState extends State<GsTabStack>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _back = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 200))
    ..addListener(() => widget.progress.value = _back.value);
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: GsMotion.base, value: 1);
  bool _fromRight = false;
  // Set while Home is being selected by a gesture, which already animated it.
  bool _arriving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(GsTabStack old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    final arriving = _arriving;
    _arriving = false;
    _back.stop();
    // The dock listens to this, so it cannot change during a build.
    if (_back.value != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _back.value = 0;
      });
    }
    if (!arriving && !GsMotion.reduced(context)) _enter.forward(from: 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _back.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (!mounted ||
        widget.index == 0 ||
        backEvent.isButtonEvent ||
        GsMotion.reduced(context) ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return false;
    }
    _fromRight = backEvent.swipeEdge == SwipeEdge.right;
    widget.onStart();
    _back.value = backEvent.progress;
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    _back.value = backEvent.progress;
  }

  @override
  void handleCommitBackGesture() {
    GsHaptics.select();
    // A tap on the dock cancels this future, so it cannot override the tap.
    _back.animateTo(1, curve: Curves.fastOutSlowIn).then((_) {
      if (!mounted) return;
      _arriving = true;
      widget.onHome();
      _back.value = 0;
    });
  }

  @override
  void handleCancelBackGesture() {
    _back.animateBack(0, curve: Curves.fastOutSlowIn);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_back, _enter]),
        builder: (context, _) {
          final p = _back.value;
          final entering = GsMotion.standard.transform(_enter.value);
          // Fade through: the old tab is gone before Home gets strong, so the
          // two sets of text do not sit on top of each other.
          final leaving = (1 - p / 0.5).clamp(0.0, 1.0);
          final arriving = ((p - 0.35) / 0.65).clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              for (var i = 0; i < widget.children.length; i++)
                _tab(
                  i,
                  visible: i == widget.index || (i == 0 && p > 0),
                  opacity: i != widget.index
                      ? arriving
                      : p > 0
                          ? leaving
                          : 0.35 + 0.65 * entering,
                  scale: i != widget.index
                      ? 0.96 + 0.04 * p
                      : p > 0
                          ? 1 - 0.08 * p
                          : 0.985 + 0.015 * entering,
                  shift: i == widget.index ? (_fromRight ? -24 : 24) * p : 0,
                ),
            ],
          );
        },
      );

  // The same widgets in every state, so no tab is ever rebuilt from scratch.
  Widget _tab(
    int i, {
    required bool visible,
    required double opacity,
    required double scale,
    required double shift,
  }) =>
      Offstage(
        key: ValueKey(i),
        offstage: !visible,
        child: TickerMode(
          enabled: visible,
          child: IgnorePointer(
            ignoring: i != widget.index,
            child: ExcludeFocus(
              excluding: i != widget.index,
              child: Opacity(
                opacity: opacity,
                child: Transform.translate(
                  offset: Offset(shift, 0),
                  child: Transform.scale(
                    scale: scale,
                    child: widget.children[i],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
