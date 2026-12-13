import 'package:flutter/material.dart';
import '../services/app_lock_service.dart';
import '../services/device_prefs.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';

/// Covers the app with an unlock screen on launch and after the app has been
/// in the background for a while. The app underneath stays mounted, so no
/// state is lost on unlock.
class LockGate extends StatefulWidget {
  final Widget child;

  /// The first unlock prompt waits for this, so it does not cover the splash.
  final Future<void>? ready;
  const LockGate({super.key, required this.child, this.ready});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool _locked = true;
  bool _checked = false;
  bool _authing = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startup();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _startup() async {
    final on = await AppLockService.isEnabled();
    if (!mounted) return;
    setState(() {
      _locked = on;
      _checked = true;
    });
    if (!on) return;
    await setScreenSecure(true);
    await widget.ready;
    if (mounted) _unlock();
  }

  Future<void> _unlock() async {
    if (_authing) return;
    _authing = true;
    final ok = await AppLockService.authenticate();
    _authing = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (!_authing) _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final since = _pausedAt;
      _pausedAt = null;
      if (since == null || _locked || _authing) return;
      if (DateTime.now().difference(since) < AppLockService.relockAfter) return;
      AppLockService.isEnabled().then((on) {
        if (!on || !mounted) return;
        setState(() => _locked = true);
        _unlock();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Stack(
      children: [
        widget.child,
        if (!_checked || _locked)
          Positioned.fill(
            child: Material(
              color: g.bg,
              child: Center(
                child: !_checked
                  ? const SizedBox.shrink()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GsIcon(GsGlyph.key, color: Gs.accent, size: 48),
                        const SizedBox(height: Gs.l),
                        Text('GitSwift is locked',
                            style: g.heading.copyWith(decoration: TextDecoration.none)),
                        const SizedBox(height: Gs.s),
                        Text('Use your fingerprint, face or screen lock.',
                            style: g.caption.copyWith(decoration: TextDecoration.none)),
                        const SizedBox(height: Gs.l),
                        GsButton('Unlock', onTap: _unlock),
                      ],
                    ),
              ),
            ),
          ),
      ],
    );
  }
}
