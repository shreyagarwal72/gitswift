import 'package:flutter/widgets.dart';
import '../theme/app_theme.dart';
import 'brightness.dart';

/// Soft and rounded design tokens.
class Gs {
  final bool dark;
  const Gs._(this.dark);
  static Gs of(BuildContext c) =>
      Gs._(GsBrightness.of(c) == Brightness.dark);

  /// The tokens for a given brightness, for code that has no context yet.
  static Gs forBrightness(Brightness b) => Gs._(b == Brightness.dark);

  Color get bg => dark
      ? (AppTheme.amoled.value ? const Color(0xFF000000) : const Color(0xFF121212))
      : const Color(0xFFFAF8F6);
  Color get surface => dark ? const Color(0xFF1E1E1E) : const Color(0xFFFFFFFF);
  Color get sunken => dark ? const Color(0xFF2A2A2A) : const Color(0xFFF1EEEB);
  Color get text => dark ? const Color(0xFFF7F5F3) : const Color(0xFF151413);
  /// Hairline borders and dividers.
  Color get line => dark ? const Color(0xFF2D2D2D) : const Color(0xFFE8EAED);
  Color get muted => dark ? const Color(0xFFA8A29E) : const Color(0xFF6B6661);
  /// Orange for small text: darker in light mode to reach 4.5:1 contrast.
  Color get accentText => dark ? accent : _accentTexts[AppTheme.accent.value];
  static const accents = [
    Color(0xFFFF6B00),
    Color(0xFF58A6FF),
    Color(0xFF3FB950),
    Color(0xFFBC8CFF),
  ];
  static const _accentTexts = [
    Color(0xFFC2410C),
    Color(0xFF0969DA),
    Color(0xFF1A7F37),
    Color(0xFF8250DF),
  ];
  static Color get accent => accents[AppTheme.accent.value];
  static const obsidian = Color(0xFF121212);
  static const obsidianSurface = Color(0xFF1E1E1E);
  static const onAccent = Color(0xFF1A0B00);
  static const danger = Color(0xFFD92D20);

  static const success = Color(0xFF22C55E);
  static const purple = Color(0xFF8B5CF6);

  /// Text sizes. Android's text size setting scales all of them.
  static const fsTiny = 11.0,
      fsCode = 11.5,
      fsSmall = 12.0,
      fsMono = 12.5,
      fsSub = 13.0,
      fsBody = 14.0,
      fsLead = 15.0,
      fsHeading = 16.0,
      fsStat = 18.0,
      fsLarge = 20.0,
      fsTitle = 22.0,
      fsHero = 24.0,
      fsBrand = 30.0,
      fsDisplay = 34.0;

  static const s = 8.0, m = 14.0, l = 20.0;
  static const radius = 24.0, pill = 100.0;

  TextStyle get title =>
      TextStyle(fontSize: fsTitle, fontWeight: FontWeight.w800, color: text);
  TextStyle get heading =>
      TextStyle(fontSize: fsHeading, fontWeight: FontWeight.w700, color: text);
  TextStyle get body => TextStyle(fontSize: fsBody, color: text);
  TextStyle get caption => TextStyle(fontSize: fsSmall, color: muted);
  TextStyle get code =>
      TextStyle(fontSize: fsMono, fontFamily: AppTheme.monoFont, color: text);
}
