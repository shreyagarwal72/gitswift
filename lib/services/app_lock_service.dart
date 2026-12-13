import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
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

  static const _pinKey = 'gitswift_app_pin';

  static String _hash(String salt, String pin) {
    List<int> digest = utf8.encode('$salt:$pin');
    for (var i = 0; i < 10000; i++) {
      digest = sha256.convert(digest).bytes;
    }
    return base64.encode(digest);
  }

  static Future<bool> hasPin() async {
    try {
      return await _storage.read(key: _pinKey) != null;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setPin(String pin) {
    final random = Random.secure();
    final salt = base64.encode(List.generate(16, (_) => random.nextInt(256)));
    return _storage.write(key: _pinKey, value: '$salt.${_hash(salt, pin)}');
  }

  static Future<bool> checkPin(String pin) async {
    final stored = (await _storage.read(key: _pinKey))?.split('.');
    if (stored == null || stored.length != 2) return false;
    return _hash(stored[0], pin) == stored[1];
  }

  static Future<void> removePin() => _storage.delete(key: _pinKey);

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
