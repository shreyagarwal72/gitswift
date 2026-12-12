import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/markdown_helper.dart';

Future<void> openUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null && uri.scheme == 'https') {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// Read-only view for commits, releases and gists.
class DetailScreen extends StatelessWidget {
  final String title;
  final String body;
  final String url;

  const DetailScreen({
    super.key,
    required this.title,
    required this.body,
    required this.url,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontSize: 16)),
        actions: [
          if (url.isNotEmpty)
            IconButton(
              tooltip: 'Open on GitHub',
              onPressed: () => openUrl(url),
              icon: const Icon(Icons.open_in_browser_rounded),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: MarkdownBody(
          data: cleanGitHubMarkdown(body),
          selectable: true,
          onTapLink: (_, href, __) => openUrl(href ?? ''),
        ),
      ),
    );
  }
}
