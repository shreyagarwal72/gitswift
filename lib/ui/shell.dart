import 'octo_state.dart';
import 'dart:async';
import 'package:flutter/widgets.dart';
import 'colors.dart';
import 'components.dart';
import 'header.dart';
import 'surface.dart';
import 'motion.dart';
import 'tokens.dart';
import 'icons.dart';

export 'motion.dart' show GsRefresh;

/// Screen frame: background, safe area, top bar, body.
class GsScaffold extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  final Widget body;
  final Widget? bottom;
  const GsScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.bottom,
  });

  @override
  Widget build(BuildContext context) => GsPage(
        backgroundColor: Gs.of(context).bg,
        body: Column(
          children: [
            GsHeader(
              title: title,
              leading: Navigator.of(context).canPop()
                  ? GsIconButton(GsGlyph.back,
                      label: 'Back',
                      color: Colors.white,
                      onTap: () => Navigator.maybePop(context))
                  : null,
              trailing: actions.isEmpty
                  ? null
                  : Builder(
                      builder: (_) => Row(
                          mainAxisSize: MainAxisSize.min, children: actions)),
            ),
            const SizedBox(height: Gs.m),
            Expanded(
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Expanded(child: body),
                    if (bottom != null) bottom!,
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

/// Dialog with a title, content and up to two buttons.
/// Returns the value passed by the buttons' pop.
Future<T?> showGsDialog<T>(
  BuildContext context, {
  required String title,
  Widget? content,
  String? message,
  required List<Widget> Function(BuildContext) actions,
}) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (_, a, __, c) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(
            scale: Tween(begin: 0.94, end: 1.0)
                .animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
            child: c),
      ),
      pageBuilder: (ctx, _, __) {
        final g = Gs.of(ctx);
        return SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gs.l),
              child: GsSurface(
                color: g.surface,
                borderRadius: BorderRadius.circular(Gs.radius),
                child: Padding(
                  padding: const EdgeInsets.all(Gs.l),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: g.title),
                        if (message != null) ...[
                          const SizedBox(height: Gs.s),
                          Text(message, style: g.body.copyWith(color: g.muted)),
                        ],
                        if (content != null) ...[
                          const SizedBox(height: Gs.m),
                          content,
                        ],
                        const SizedBox(height: Gs.l),
                        for (final a in actions(ctx)) ...[
                          SizedBox(width: double.infinity, child: a),
                          const SizedBox(height: Gs.s),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

/// Yes/no question. Returns true when confirmed.
Future<bool> gsConfirm(
  BuildContext context,
  String title, {
  String? message,
  String confirm = 'Confirm',
  String cancel = 'Cancel',
}) async =>
    await showGsDialog<bool>(
      context,
      title: title,
      message: message,
      actions: (ctx) => [
        GsButton(confirm, onTap: () => Navigator.pop(ctx, true)),
        GsButton(cancel, primary: false, onTap: () => Navigator.pop(ctx, false)),
      ],
    ) ??
    false;

/// Cheers only when something was done; other notices get a calm octopus.
OctoMood _toastMood(String message) {
  final m = message.toLowerCase();
  if (m.startsWith('offline')) return OctoMood.calm;
  return RegExp(r'starred|committed|saved|merged|copied|enabled|deleted|'
              r'restored|cleared|removed|up to date|hidden')
          .hasMatch(m)
      ? OctoMood.cheering
      : OctoMood.calm;
}

OverlayEntry? _toast;
Timer? _toastTimer;
VoidCallback? _toastExpire;

/// Snackbar pill under the header. With [onUndo] it shows a countdown, and
/// [onExpire] runs once the chance to undo has passed.
void showGsToast(BuildContext context, String message,
    {bool error = false, VoidCallback? onUndo, VoidCallback? onExpire}) {
  var overlay = Overlay.maybeOf(context, rootOverlay: true);
  // The navigator's own context (shortcuts, shares) has no Overlay above it.
  if (overlay == null && context is StatefulElement) {
    final state = context.state;
    if (state is NavigatorState) overlay = state.overlay;
  }
  if (overlay == null) {
    onExpire?.call();
    return;
  }
  _toastTimer?.cancel();
  _toast?.remove();
  _toast = null;
  // A replaced toast can no longer be undone.
  final previous = _toastExpire;
  _toastExpire = onExpire;
  previous?.call();

  final life = Duration(seconds: onUndo == null ? 3 : 4);
  late final OverlayEntry entry;
  void close() {
    _toastTimer?.cancel();
    entry.remove();
    if (_toast == entry) _toast = null;
  }

  entry = OverlayEntry(
    builder: (ctx) {
      final g = Gs.of(ctx);
      final fg = error ? Colors.white : g.bg;
      return Positioned(
        left: Gs.l,
        right: Gs.l,
        top: MediaQuery.of(ctx).padding.top + 72,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.of(ctx).disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 280),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Transform.translate(
              offset: Offset(0, -24 * (1 - v)), child: child),
          child: Semantics(
            liveRegion: true,
            child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: Gs.l, vertical: Gs.s),
                constraints: const BoxConstraints(minHeight: 52),
                decoration: BoxDecoration(
                  color: error ? Gs.danger : g.text,
                  borderRadius: BorderRadius.circular(Gs.pill),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 20,
                        offset: Offset(0, 6)),
                  ],
                ),
                child: Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    padding: const EdgeInsets.all(3),
                    decoration:
                        BoxDecoration(color: g.surface, shape: BoxShape.circle),
                    child: GsOctoState(
                        error ? OctoMood.broken : _toastMood(message),
                        key: ValueKey('$error $message'),
                        size: 34),
                  ),
                  const SizedBox(width: Gs.s),
                  Expanded(
                    child: Text(message,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: Gs.fsBody,
                            fontWeight: FontWeight.w600,
                            color: fg)),
                  ),
                  if (onUndo != null)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        _toastExpire = null;
                        close();
                        onUndo();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(Gs.s),
                        child: Row(children: [
                          SizedBox.square(
                            dimension: 20,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 1, end: 0),
                              duration: life,
                              builder: (_, v, __) => CustomPaint(
                                  painter: _CountdownPainter(v, fg)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('Undo',
                              style: TextStyle(
                                  color: fg, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                ]),
              ),
          ),
        ),
      );
    },
  );
  _toast = entry;
  overlay.insert(entry);
  _toastTimer = Timer(life, () {
    close();
    final expire = _toastExpire;
    _toastExpire = null;
    expire?.call();
  });
}

class _CountdownPainter extends CustomPainter {
  final double left;
  final Color color;
  _CountdownPainter(this.left, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawArc(
      (Offset.zero & size).deflate(2),
      -1.5708,
      6.2832 * left,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_CountdownPainter old) => old.left != left;
}

/// Fade + slight slide page route used for all navigation.
Route<T> gsRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: GsMotion.base,
      reverseTransitionDuration: GsMotion.fast,
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (ctx, a, secondary, child) {
        if (GsMotion.reduced(ctx)) return child;
        final curved = CurvedAnimation(parent: a, curve: GsMotion.standard);
        final outCurved =
            CurvedAnimation(parent: secondary, curve: GsMotion.standard);
        return SlideTransition(
          position: Tween(begin: Offset.zero, end: const Offset(-0.04, 0))
              .animate(outCurved),
          child: FadeTransition(
            opacity: Tween(begin: 1.0, end: 0.72).animate(outCurved),
            child: FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween(begin: const Offset(0.06, 0), end: Offset.zero)
                    .animate(curved),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragEnd: (d) {
                    if ((d.primaryVelocity ?? 0) > 420 &&
                        Navigator.of(ctx).canPop()) {
                      Navigator.of(ctx).pop();
                    }
                  },
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
