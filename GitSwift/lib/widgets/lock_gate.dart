import 'package:flutter/widgets.dart';
import '../ui/surface.dart';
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
  bool _hasPin = false;
  bool _pinPad = false;
  String _pin = '';
  int _wrong = 0;
  DateTime? _blockedUntil;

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
    final hasPin = await AppLockService.hasPin();
    if (!mounted) return;
    setState(() {
      _hasPin = hasPin;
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

  Future<void> _digit(String d) async {
    final until = _blockedUntil;
    if (until != null && DateTime.now().isBefore(until)) return;
    if (d == '<') {
      if (_pin.isNotEmpty) {
        setState(() => _pin = _pin.substring(0, _pin.length - 1));
      }
      return;
    }
    if (d != 'OK') {
      if (_pin.length < 12) setState(() => _pin += d);
      return;
    }
    final ok = await AppLockService.checkPin(_pin);
    if (!mounted) return;
    setState(() {
      _pin = '';
      if (ok) {
        _locked = false;
        _pinPad = false;
        _wrong = 0;
      } else if (++_wrong >= 5) {
        _wrong = 0;
        _blockedUntil = DateTime.now().add(const Duration(seconds: 30));
      }
    });
  }

  Widget _pad(Gs g) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
            _blockedUntil != null && DateTime.now().isBefore(_blockedUntil!)
                ? 'Too many tries. Wait 30 seconds.'
                : _pin.isEmpty
                    ? 'Enter PIN'
                    : '•' * _pin.length,
            style: g.heading.copyWith(decoration: TextDecoration.none)),
        const SizedBox(height: Gs.m),
        SizedBox(
          width: 240,
          child: Wrap(spacing: Gs.s, runSpacing: Gs.s, children: [
            for (final d in const [
              '1', '2', '3', '4', '5', '6', '7', '8', '9', '<', '0', 'OK'
            ])
              SizedBox(
                  width: 74,
                  child: GsButton(d, primary: false, onTap: () => _digit(d))),
          ]),
        ),
      ]);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (!_authing) _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final since = _pausedAt;
      _pausedAt = null;
      if (since == null || _locked || _authing) return;
      if (DateTime.now().difference(since) < AppLockService.relockAfter) return;
      AppLockService.isEnabled().then((on) async {
        final hasPin = await AppLockService.hasPin();
        if (!on || !mounted) return;
        setState(() {
          _locked = true;
          _hasPin = hasPin;
          _pinPad = false;
          _pin = '';
        });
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
            child: GsSurface(
              color: g.bg,
              child: Center(
                child: !_checked
                  ? const SizedBox.shrink()
                  : SingleChildScrollView(
                      child: Column(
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
                        if (_hasPin) ...[
                          const SizedBox(height: Gs.s),
                          if (_pinPad)
                            _pad(g)
                          else
                            GsButton('Use PIN',
                                primary: false,
                                onTap: () => setState(() => _pinPad = true)),
                        ],
                      ],
                    )),
              ),
            ),
          ),
      ],
    );
  }
}
