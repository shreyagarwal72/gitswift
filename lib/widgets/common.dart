import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'skeleton_card.dart';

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
    return 'GitHub error $code. $detail';
  }
  return 'Something went wrong: $error';
}

/// Runs a write action and reports the result. Returns true on success.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    if (success != null) {
      messenger.showSnackBar(SnackBar(content: Text(success)));
    }
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    return false;
  }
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
        icon: Icons.error_outline_rounded,
        message: friendlyError(error),
        onRetry: onRetry,
      ),
    );
  }
}
