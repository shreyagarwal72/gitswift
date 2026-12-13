import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'components.dart';
import 'header.dart';
import 'tokens.dart';
import 'icons.dart';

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
  Widget build(BuildContext context) => Scaffold(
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

/// Pull-to-refresh with the accent colour.
class GsRefresh extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  const GsRefresh({super.key, required this.onRefresh, required this.child});

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        color: Gs.accent,
        backgroundColor: Gs.of(context).surface,
        onRefresh: onRefresh,
        child: child,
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
              child: Material(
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

OverlayEntry? _toast;
Timer? _toastTimer;

/// Floating toast that replaces SnackBars.
void showGsToast(BuildContext context, String message, {bool error = false}) {
  var overlay = Overlay.maybeOf(context, rootOverlay: true);
  // The navigator's own context (shortcuts, shares) has no Overlay above it.
  if (overlay == null && context is StatefulElement) {
    final state = context.state;
    if (state is NavigatorState) overlay = state.overlay;
  }
  if (overlay == null) return;
  HapticFeedback.lightImpact();
  _toastTimer?.cancel();
  _toast?.remove();
  final entry = OverlayEntry(
    builder: (ctx) {
      final g = Gs.of(ctx);
      return Positioned(
        left: Gs.l,
        right: Gs.l,
        bottom: MediaQuery.of(ctx).padding.bottom + 96,
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: Gs.l, vertical: Gs.m),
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
              child: Text(message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: Gs.fsBody,
                      fontWeight: FontWeight.w600,
                      color: error ? Colors.white : g.bg)),
            ),
          ),
        ),
      );
    },
  );
  _toast = entry;
  overlay.insert(entry);
  _toastTimer = Timer(const Duration(seconds: 3), () {
    entry.remove();
    if (_toast == entry) _toast = null;
  });
}

/// Fade + slight slide page route used for all navigation.
Route<T> gsRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.06, 0), end: Offset.zero)
                .animate(curved),
            child: child,
          ),
        );
      },
    );
