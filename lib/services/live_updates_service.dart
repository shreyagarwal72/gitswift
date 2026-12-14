import 'dart:io';
import 'package:flutter/services.dart';

/// Bridges to Android 16+ Live Updates (`POST_PROMOTED_NOTIFICATIONS`).
/// Safe no-op on non-Android platforms or Android < 16.
class LiveUpdatesService {
  LiveUpdatesService._();
  static final instance = LiveUpdatesService._();

  static const _channel = MethodChannel('gitswift/live_updates');

  Future<bool> canPostPromoted() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('canPostPromoted') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> showLiveAction({
    required int id,
    required String title,
    required String body,
    String? shortCriticalText,
    int? progress,
    int? max,
    bool ongoing = true,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('showLiveAction', {
        'id': id,
        'title': title,
        'body': body,
        if (shortCriticalText != null) 'shortCriticalText': shortCriticalText,
        if (progress != null) 'progress': progress,
        if (max != null) 'max': max,
        'ongoing': ongoing,
      });
    } catch (_) {}
  }

  Future<void> cancelLiveAction(int id) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('cancelLiveAction', {'id': id});
    } catch (_) {}
  }
}
