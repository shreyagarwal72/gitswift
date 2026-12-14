import 'package:flutter/widgets.dart';

/// Light or dark for the widgets below it. Put one above a subtree to force
/// that subtree dark or light, like the sign-in screen and the headers do.
class GsBrightness extends InheritedWidget {
  final Brightness brightness;
  const GsBrightness({
    super.key,
    required this.brightness,
    required super.child,
  });

  /// Without a [GsBrightness] above, the phone's own setting decides.
  static Brightness of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GsBrightness>()?.brightness ??
      MediaQuery.maybePlatformBrightnessOf(context) ??
      Brightness.light;

  @override
  bool updateShouldNotify(GsBrightness old) => old.brightness != brightness;
}
