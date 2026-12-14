import 'package:flutter/widgets.dart';
import '../theme/app_theme.dart';
import 'brightness.dart';
import 'theme_transition.dart';
import 'tokens.dart';

/// The app root. It replaces MaterialApp: a [WidgetsApp] plus the app's own
/// light or dark setting and default text style.
class GsApp extends StatelessWidget {
  final GlobalKey<NavigatorState>? navigatorKey;
  final String title;
  final GsThemeMode themeMode;
  final Widget? home;
  final TransitionBuilder? builder;

  const GsApp({
    super.key,
    this.navigatorKey,
    required this.title,
    required this.themeMode,
    this.home,
    this.builder,
  });

  static Brightness _resolve(GsThemeMode mode, Brightness platform) =>
      switch (mode) {
        GsThemeMode.light => Brightness.light,
        GsThemeMode.dark => Brightness.dark,
        GsThemeMode.system => platform,
      };

  @override
  Widget build(BuildContext context) => WidgetsApp(
        navigatorKey: navigatorKey,
        title: title,
        color: Gs.accent,
        debugShowCheckedModeBanner: false,
        home: home,
        // Required by WidgetsApp whenever [home] is set; MaterialApp used to
        // supply it.
        pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder page) =>
            PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, __) => page(context),
        ),
        builder: (context, child) {
          final brightness =
              _resolve(themeMode, MediaQuery.platformBrightnessOf(context));
          final g = Gs.forBrightness(brightness);
          Widget content = child ?? const SizedBox.shrink();
          if (builder != null) content = builder!(context, child);
          return GsBrightness(
            brightness: brightness,
            child: GsThemeTransition(
              child: DefaultTextStyle(
                style: TextStyle(
                  fontFamily: AppTheme.uiFont,
                  fontFamilyFallback: const ['Roboto'],
                  fontSize: Gs.fsBody,
                  color: g.text,
                  decoration: TextDecoration.none,
                ),
                child: content,
              ),
            ),
          );
        },
      );
}

/// Forces a subtree light or dark, including the default text colour, so
/// plain Text widgets stay readable. Used by the sign-in screen and headers.
class GsBrightnessScope extends StatelessWidget {
  final Brightness brightness;
  final Widget child;
  const GsBrightnessScope({
    super.key,
    required this.brightness,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => GsBrightness(
        brightness: brightness,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: Gs.forBrightness(brightness).text),
          child: child,
        ),
      );
}
