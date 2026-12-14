import 'package:flutter/widgets.dart';
import 'package:gitswift/theme/app_theme.dart';
import 'package:gitswift/ui/gs_app.dart';

/// The app root for widget tests: light, with the app's own text style.
Widget gsTestApp({required Widget home, TransitionBuilder? builder}) => GsApp(
      title: 'test',
      themeMode: GsThemeMode.light,
      home: home,
      builder: builder,
    );
