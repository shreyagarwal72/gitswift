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

/// Code viewer font size in logical pixels.
final codeFontSize = ValueNotifier<double>(13.0);
const _codeFontKey = 'gitswift_code_font_size';

Future<void> setCodeFontSize(double size) async {
  final clamped = size.clamp(10.0, 22.0).toDouble();
  codeFontSize.value = clamped;
  await _storage.write(key: _codeFontKey, value: '$clamped');
}

/// Runs [feedback] unless Haptics is off.
void buzz(Future<void> Function() feedback) {
  if (haptics.value) feedback();
}

/// Call only once the server has accepted the write.
void successBuzz() {
  if (haptics.value) HapticFeedback.mediumImpact();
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
