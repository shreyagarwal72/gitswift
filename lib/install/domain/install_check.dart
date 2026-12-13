import 'version_math.dart';

/// What Android reports about a downloaded APK file.
class ApkInfo {
  final String packageName;
  final String versionName;
  final int versionCode;
  final String label;

  /// SHA-256 of the first signing certificate, lower-case hex. Null when the
  /// file carries no readable signature.
  final String? fingerprint;

  const ApkInfo({
    required this.packageName,
    required this.versionName,
    required this.versionCode,
    this.label = '',
    this.fingerprint,
  });

  factory ApkInfo.fromMap(Map<dynamic, dynamic> m) => ApkInfo(
        packageName: (m['packageName'] ?? '').toString(),
        versionName: (m['versionName'] ?? '').toString(),
        versionCode: (m['versionCode'] as num? ?? 0).toInt(),
        label: (m['label'] ?? '').toString(),
        fingerprint: m['fingerprint']?.toString(),
      );
}

/// An app that is already on this phone.
class InstalledApp {
  final String packageName;
  final String label;
  final String versionName;
  final int versionCode;
  final String? fingerprint;

  const InstalledApp({
    required this.packageName,
    required this.label,
    required this.versionName,
    required this.versionCode,
    this.fingerprint,
  });

  factory InstalledApp.fromMap(Map<dynamic, dynamic> m) => InstalledApp(
        packageName: (m['packageName'] ?? '').toString(),
        label: (m['label'] ?? '').toString(),
        versionName: (m['versionName'] ?? '').toString(),
        versionCode: (m['versionCode'] as num? ?? 0).toInt(),
        fingerprint: m['fingerprint']?.toString(),
      );
}

enum InstallKind { fresh, update, reinstall, downgrade }

/// The result of the check that runs before an APK is handed to Android.
class InstallVerdict {
  final InstallKind kind;

  /// The installed app was signed with another key than this APK. Android
  /// refuses such an update, and it can mean the file is not from the
  /// original author.
  final bool signatureMismatch;

  /// The APK has a package name other than the one the user expected, for
  /// example a tracked app whose release now ships a different app.
  final bool packageMismatch;

  /// The APK carries no signature at all.
  final bool unsigned;

  const InstallVerdict({
    required this.kind,
    this.signatureMismatch = false,
    this.packageMismatch = false,
    this.unsigned = false,
  });

  bool get hasWarning =>
      signatureMismatch ||
      packageMismatch ||
      unsigned ||
      kind == InstallKind.downgrade;

  /// Human-readable warnings, most serious first.
  List<String> get warnings => [
        if (signatureMismatch)
          'Signed with a different key than the installed app. Android will '
              'refuse this update. Only continue if you trust the source; '
              'you would have to uninstall the current app first, which '
              'deletes its data.',
        if (packageMismatch)
          'This APK is a different app than the one you were updating.',
        if (unsigned) 'This APK has no readable signature.',
        if (kind == InstallKind.downgrade)
          'This is an older version than the one installed. Android blocks '
              'downgrades unless the app is uninstalled first.',
      ];
}

class InstallCheck {
  /// Compares a downloaded [apk] with what is installed ([installed], null
  /// when the app is not on the phone). [expectedPackage] is the package a
  /// tracked app is known by, if any.
  static InstallVerdict evaluate(
    ApkInfo apk,
    InstalledApp? installed, {
    String? expectedPackage,
  }) {
    final packageMismatch =
        expectedPackage != null && expectedPackage != apk.packageName;
    final unsigned = apk.fingerprint == null || apk.fingerprint!.isEmpty;

    if (installed == null) {
      return InstallVerdict(
        kind: InstallKind.fresh,
        packageMismatch: packageMismatch,
        unsigned: unsigned,
      );
    }

    final mismatch = installed.fingerprint != null &&
        apk.fingerprint != null &&
        installed.fingerprint != apk.fingerprint;

    final InstallKind kind;
    if (apk.versionCode > installed.versionCode) {
      kind = InstallKind.update;
    } else if (apk.versionCode < installed.versionCode) {
      kind = InstallKind.downgrade;
    } else if (apk.versionName.isNotEmpty &&
        installed.versionName.isNotEmpty &&
        VersionMath.compare(apk.versionName, installed.versionName) != 0) {
      // Same code, other name: trust the name for the label only.
      kind = VersionMath.isUpdate(installed.versionName, apk.versionName)
          ? InstallKind.update
          : InstallKind.downgrade;
    } else {
      kind = InstallKind.reinstall;
    }

    return InstallVerdict(
      kind: kind,
      signatureMismatch: mismatch,
      packageMismatch: packageMismatch,
      unsigned: unsigned,
    );
  }
}
