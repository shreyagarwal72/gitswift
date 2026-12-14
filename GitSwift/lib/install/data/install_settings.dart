import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// How APKs are handed to Android.
enum InstallMode { normal, shizuku }

/// Which app Android records as the installer. Only Shizuku can set it.
enum InstalledBy { system, playStore, fdroid, obtainium, custom }

class InstallSettings {
  final InstallMode mode;
  final InstalledBy installedBy;

  /// Package name used when [installedBy] is [InstalledBy.custom].
  final String customPackage;

  const InstallSettings({
    this.mode = InstallMode.normal,
    this.installedBy = InstalledBy.system,
    this.customPackage = '',
  });

  static final _packagePattern =
      RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$');

  /// The value goes into a shell command, so only a real package name passes.
  static bool isValidPackage(String s) =>
      s.length <= 255 && _packagePattern.hasMatch(s);

  static const _packages = {
    InstalledBy.playStore: 'com.android.vending',
    InstalledBy.fdroid: 'org.fdroid.fdroid',
    InstalledBy.obtainium: 'dev.imranr.obtainium',
  };

  /// Package to pass as the installer, or null for "System default".
  String? get installerPackage {
    if (installedBy == InstalledBy.custom) {
      return isValidPackage(customPackage) ? customPackage : null;
    }
    return _packages[installedBy];
  }

  InstallSettings copyWith({
    InstallMode? mode,
    InstalledBy? installedBy,
    String? customPackage,
  }) =>
      InstallSettings(
        mode: mode ?? this.mode,
        installedBy: installedBy ?? this.installedBy,
        customPackage: customPackage ?? this.customPackage,
      );

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'installedBy': installedBy.name,
        'customPackage': customPackage,
      };

  factory InstallSettings.fromJson(Object? j) {
    if (j is! Map) return const InstallSettings();
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return fallback;
    }

    return InstallSettings(
      mode: pick(InstallMode.values, j['mode'], InstallMode.normal),
      installedBy:
          pick(InstalledBy.values, j['installedBy'], InstalledBy.system),
      customPackage: (j['customPackage'] ?? '').toString(),
    );
  }

  static InstallSettings decode(String source) {
    try {
      return InstallSettings.fromJson(jsonDecode(source));
    } catch (_) {
      return const InstallSettings();
    }
  }

  String encode() => jsonEncode(toJson());
}

/// Settings file on the phone. Normal install is the default.
class InstallSettingsStore {
  final Future<File> Function() _locate;

  InstallSettingsStore({Future<File> Function()? locate})
      : _locate = locate ?? _defaultFile;

  static Future<File> _defaultFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/install_settings.json');
  }

  Future<InstallSettings> load() async {
    try {
      final file = await _locate();
      if (!await file.exists()) return const InstallSettings();
      return InstallSettings.decode(await file.readAsString());
    } catch (_) {
      return const InstallSettings();
    }
  }

  Future<void> save(InstallSettings settings) async {
    final file = await _locate();
    await file.parent.create(recursive: true);
    await file.writeAsString(settings.encode());
  }
}
