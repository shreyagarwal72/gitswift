import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../services/link_router.dart';
import '../utils/github_link.dart';

/// Opens the page behind a notification, through the link router.
Future<void> openNotification(
  BuildContext context,
  GitHubService github,
  Map<String, dynamic> item,
) async {
  openLink(notificationWebUrl(item));
}
