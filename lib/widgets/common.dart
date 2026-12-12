import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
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
  try {
    await action();
    if (success != null) {
      showGsToast(context, success);
    }
    return true;
  } catch (e) {
    if (context.mounted) showGsToast(context, friendlyError(e), error: true);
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
        glyph: GsGlyph.error,
        message: friendlyError(error),
        onRetry: onRetry,
      ),
    );
  }
}

import 'package:url_launcher/url_launcher.dart';

Future<void> openUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
