import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _storage = FlutterSecureStorage();
const _motionKey = 'gitswift_reduce_motion';

final reduceMotion = ValueNotifier<bool>(false);

/// Pull-to-refresh style: false is Octo Pull, true is Commit Line.
final commitLinePull = ValueNotifier<bool>(false);
const _pullKey = 'gitswift_commit_line_pull';

Future<void> setCommitLinePull(bool on) async {
  commitLinePull.value = on;
  await _storage.write(key: _pullKey, value: '$on');
}

/// Buzz after a successful star, merge or commit. On unless turned off.
final haptics = ValueNotifier<bool>(true);
const _hapticsKey = 'gitswift_haptics';

Future<void> setHaptics(bool on) async {
  haptics.value = on;
  await _storage.write(key: _hapticsKey, value: '$on');
}

/// Code viewer font size in logical pixels (10..22).
final codeFontSize = ValueNotifier<double>(13.0);
const _codeFontKey = 'gitswift_code_font_size';

Future<void> setCodeFontSize(double size) async {
  final v = size.clamp(10.0, 22.0).toDouble();
  codeFontSize.value = v;
  await _storage.write(key: _codeFontKey, value: '$v');
}

/// Background notification sync interval in minutes (5..60).
final syncIntervalMinutes = ValueNotifier<double>(15.0);
const _syncIntervalKey = 'gitswift_sync_interval_min';

Future<void> setSyncIntervalMinutes(double mins) async {
  final v = mins.clamp(5.0, 60.0).toDouble();
  syncIntervalMinutes.value = v;
  await _storage.write(key: _syncIntervalKey, value: '$v');
}

/// App lock auto-lock timeout in minutes (0..15, 0 = immediate).
final lockTimeoutMinutes = ValueNotifier<double>(0.0);
const _lockTimeoutKey = 'gitswift_lock_timeout_min';

Future<void> setLockTimeoutMinutes(double mins) async {
  final v = mins.clamp(0.0, 15.0).toDouble();
  lockTimeoutMinutes.value = v;
  await _storage.write(key: _lockTimeoutKey, value: '$v');
}

/// Disk cache limit in MB (25..250).
final diskCacheLimitMb = ValueNotifier<double>(100.0);
const _cacheLimitKey = 'gitswift_disk_cache_mb';

Future<void> setDiskCacheLimitMb(double mb) async {
  final v = mb.clamp(25.0, 250.0).toDouble();
  diskCacheLimitMb.value = v;
  await _storage.write(key: _cacheLimitKey, value: '$v');
}

/// Runs [feedback] unless Haptics is off.
void buzz(Future<void> Function() feedback) {
  if (haptics.value) feedback();
}

/// Call only once the server has accepted the write.
void successBuzz() {
  if (haptics.value) HapticFeedback.mediumImpact();
}

/// Semantic haptic helpers that respect [haptics.value].
class GsHaptics {
  static void tap() => buzz(HapticFeedback.lightImpact);
  static void select() => buzz(HapticFeedback.selectionClick);
  static void confirm() => buzz(HapticFeedback.mediumImpact);
  static void heavy() => buzz(HapticFeedback.heavyImpact);
  static void error() => buzz(HapticFeedback.vibrate);
}

Future<void> loadReduceMotion() async {
  try {
    reduceMotion.value = await _storage.read(key: _motionKey) == 'true';
    commitLinePull.value = await _storage.read(key: _pullKey) == 'true';
    haptics.value = await _storage.read(key: _hapticsKey) != 'false';
  } catch (_) {}
}

Future<void> setReduceMotion(bool on) async {
  reduceMotion.value = on;
  await _storage.write(key: _motionKey, value: '$on');
}

/// Blocks screenshots and the recent apps preview (FLAG_SECURE).
Future<void> setScreenSecure(bool on) async {
  try {
    await const MethodChannel('dev.gitswift.app/incoming')
        .invokeMethod<void>('secure', on);
  } catch (_) {
    // Not on Android, or running in a test.
  }
}
