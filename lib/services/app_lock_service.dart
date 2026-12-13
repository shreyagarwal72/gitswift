import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'device_prefs.dart';

/// Optional fingerprint / face / device PIN lock for the whole app.
class AppLockService {
  static const _key = 'gitswift_app_lock';
  static const _storage = FlutterSecureStorage();
  static final LocalAuthentication _auth = LocalAuthentication();

  /// How long the app may stay in the background before it locks again.
  static const relockAfter = Duration(seconds: 30);

  static Future<bool> isEnabled() async {
    try {
      return await _storage.read(key: _key) == 'true';
    } catch (_) {
      return false;
    }
  }

  /// False on devices with no biometrics and no screen lock set up.
  static Future<bool> isSupported() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate(
      {String reason = 'Unlock GitSwift'}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }

  /// Turning it on needs one successful unlock first, so a person can never
  /// lock themselves out with a method that does not work. Returns the
  /// resulting state.
  static Future<bool> setEnabled(bool on) async {
    if (on) {
      if (!await isSupported()) return false;
      if (!await authenticate(reason: 'Confirm to turn on app lock')) {
        return false;
      }
    } else if (await isEnabled()) {
      if (!await authenticate(reason: 'Confirm to turn off app lock')) {
        return true;
      }
    }
    await _storage.write(key: _key, value: '$on');
    await setScreenSecure(on);
    return on;
  }
}
