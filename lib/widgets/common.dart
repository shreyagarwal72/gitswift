import '../services/device_prefs.dart';
import 'package:dio/dio.dart';
import '../services/offline_queue.dart';
import '../services/error_log.dart';
import 'package:flutter/widgets.dart';
import '../ui/shell.dart';
import 'skeleton_card.dart';
import '../ui/icons.dart';

/// Turns API exceptions into messages a person can act on.
String friendlyError(Object? error) {
  if (error is DioException) {
    final code = error.response?.statusCode;
    final data = error.response?.data;
    final detail = data is Map ? (data['message'] ?? '').toString() : '';
    if (code == null) return 'Network error. Check your connection.';
    if (code == 401) return 'Token is invalid or expired. Sign out and sign in again.';
    if (code == 403 || code == 429) {
      return 'GitHub refused the request (missing permission or rate limit). $detail';
    }
    if (code == 404) {
      return 'Not found (may be private, expired, or missing token scope). $detail';
    }
    if (code == 422) {
      return 'Validation failed. $detail';
    }
    return 'GitHub error $code. $detail';
  }
  return 'Something went wrong: $error';
}

/// Runs a write action and reports the result. Returns true on success.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
  bool buzz = false,
}) async {
  try {
    await action();
    if (buzz) successBuzz();
    if (success != null) {
      showGsToast(context, success);
    }
    return true;
  } catch (e, stack) {
    ErrorLog.add(e, stack);
    if (context.mounted) showGsToast(context, friendlyError(e), error: true);
    return false;
  }
}

/// Like [runAction], but a network failure saves the write on the device and
/// sends it when the connection is back. Returns true when done or queued.
Future<bool> runQueued(
  BuildContext context,
  String type,
  Map<String, dynamic> payload,
  Future<void> Function() online, {
  String? success,
}) async {
  var queued = false;
  final ok = await runAction(context, () async {
    queued = !await OfflineSync.instance.perform(type, payload, online);
  });
  if (ok && context.mounted) {
    if (queued) {
      showGsToast(context, 'Offline: saved, will sync when you are back online');
    } else {
      if (type == 'star' && payload['star'] == true) successBuzz();
    }
    if (!queued && success != null) {
      showGsToast(context, success);
    }
  }
  return ok;
}

/// Scrollable, so pull-to-refresh keeps working on error states.
class ErrorView extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const ErrorView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: EmptyStateCard(
        glyph: GsGlyph.error,
        message: friendlyError(error),
        onRetry: onRetry,
      ),
    );
  }
}
