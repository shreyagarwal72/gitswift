import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../ui/brightness.dart';

class AppColors {
  static const Color white = Color(0xFFFFFFFF);
  static const Color obsidian = Color(0xFF121212);
  static const Color obsidianSurface = Color(0xFF1E1E1E);
  static const Color orange = Color(0xFFFF6B00);
  static const Color orangeSoft = Color(0xFFFFF0E6);
  static const Color cardSurface = Color(0xFFF5F6F8);
  static const Color border = Color(0xFFE8EAED);
  static const Color textPrimary = Color(0xFF121212);
  static const Color textSecondary = Color(0xFF6B7280);

  // Git status colors
  static const Color mergedGreen = Color(0xFF16A34A);
  static const Color issuePurple = Color(0xFF7C3AED);
  static const Color dartBlue = Color(0xFF00B4AB);

  static bool isDark(BuildContext context) =>
      GsBrightness.of(context) == Brightness.dark;
  static Color bg(BuildContext context) =>
      isDark(context) ? obsidian : white;
  static Color surface(BuildContext context) =>
      isDark(context) ? obsidianSurface : cardSurface;
  static Color text(BuildContext context) =>
      isDark(context) ? white : textPrimary;
  static Color subtext(BuildContext context) =>
      isDark(context) ? const Color(0xFF9CA3AF) : textSecondary;
  static Color borderCol(BuildContext context) =>
      isDark(context) ? const Color(0xFF2D2D2D) : border;
}

/// Light, dark, or whatever the phone is set to.
enum GsThemeMode { system, light, dark }

class AppTheme {
  static final ValueNotifier<GsThemeMode> themeMode =
      ValueNotifier(GsThemeMode.system);

  static const _storage = FlutterSecureStorage();
  static const _key = 'gitswift_theme';
  static final ValueNotifier<bool> amoled = ValueNotifier(false);

  static final ValueNotifier<int> accent = ValueNotifier(0);

  /// True uses the device's fonts instead of Octobolt.
  static final ValueNotifier<bool> systemFont = ValueNotifier(false);

  static String? get uiFont => systemFont.value ? null : 'Octobolt';
  static String get monoFont =>
      systemFont.value ? 'monospace' : 'OctoboltMono';

  static Future<void> setSystemFont(bool on) async {
    systemFont.value = on;
    await _storage.write(key: 'gitswift_system_font', value: '$on');
  }

  /// Set by the app root: captures the current frame so the next theme change
  /// can fade from it.
  static VoidCallback? onBeforeChange;

  static Future<void> setAccent(int index) async {
    if (accent.value != index) onBeforeChange?.call();
    accent.value = index;
    await _storage.write(key: 'gitswift_accent', value: '$index');
  }

  static Future<void> setAmoled(bool on) async {
    if (amoled.value != on) onBeforeChange?.call();
    amoled.value = on;
    await _storage.write(key: 'gitswift_amoled', value: '$on');
  }

  static Future<void> load() async {
    try {
      final saved =
          int.tryParse(await _storage.read(key: 'gitswift_accent') ?? '') ?? 0;
      accent.value = saved.clamp(0, 3);
      amoled.value = await _storage.read(key: 'gitswift_amoled') == 'true';
      systemFont.value =
          await _storage.read(key: 'gitswift_system_font') == 'true';
      final mode = await _storage.read(key: _key);
      themeMode.value = GsThemeMode.values.firstWhere((m) => m.name == mode,
          orElse: () => GsThemeMode.system);
    } catch (_) {
      // Keep the default theme.
    }
  }

  static Future<void> setThemeMode(GsThemeMode mode) async {
    if (themeMode.value != mode) onBeforeChange?.call();
    themeMode.value = mode;
    await _storage.write(key: _key, value: mode.name);
  }

  static Future<void> setDark(bool dark) =>
      setThemeMode(dark ? GsThemeMode.dark : GsThemeMode.light);
}
