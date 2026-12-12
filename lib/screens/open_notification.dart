import 'package:flutter/material.dart';
import '../services/github_service.dart';
import 'detail_screen.dart';
import 'issue_screen.dart';
import 'pr_detail_screen.dart';

/// Opens the pull request or issue behind a notification.
Future<void> openNotification(
  BuildContext context,
  GitHubService github,
  Map<String, dynamic> item,
) async {
  final full = (item['repository']?['full_name'] ?? '').toString().split('/');
  if (full.length != 2) return;
  final type = item['subject']?['type'];
  final url = (item['subject']?['url'] ?? '').toString();
  final number = int.tryParse(url.split('/').last);
  if (number != null && (type == 'PullRequest' || type == 'Issue')) {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => type == 'PullRequest'
            ? PrDetailScreen(
                github: github,
                owner: full[0],
                repo: full[1],
                number: number,
                title: (item['subject']?['title'] ?? '').toString(),
              )
            : IssueScreen(
                github: github,
                owner: full[0],
                repo: full[1],
                number: number,
              ),
      ),
    );
  } else {
    await openUrl('https://github.com/${full[0]}/${full[1]}');
  }
}
