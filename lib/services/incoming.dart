import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/github_link.dart';
import '../widgets/common.dart';
import 'github_service.dart';

/// Shortcuts and shared text delivered by the Android side.
class Incoming {
  static const _channel = MethodChannel('dev.gitswift.app/incoming');

  static Future<void> listen(void Function(String) onValue) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'incoming') onValue(call.arguments as String);
    });
    try {
      final first = await _channel.invokeMethod<String>('take');
      if (first != null) onValue(first);
    } on MissingPluginException {
      // Not on Android, or the engine is not ready.
    }
  }
}

void shareSheet(BuildContext context, GitHubService github, String text,
    void Function(Uri) open) {
  final link = githubLink(text);
  showGsSheet<void>(
    context,
    Builder(
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Gs.of(sheet).caption),
          const SizedBox(height: Gs.m),
          if (link != null) ...[
            GsButton('Open link', onTap: () {
              Navigator.pop(sheet);
              open(link);
            }),
            const SizedBox(height: Gs.s),
          ],
          GsButton('Create issue', primary: false, onTap: () {
            Navigator.pop(sheet);
            newIssueDialog(context, github, body: text);
          }),
          const SizedBox(height: Gs.s),
          GsButton('Save as secret gist', primary: false, onTap: () {
            Navigator.pop(sheet);
            runAction(context,
                () => github.createGist('shared.txt', text, 'Shared to GitSwift'),
                success: 'Gist created');
          }),
        ],
      ),
    ),
  );
}

void newIssueDialog(BuildContext context, GitHubService github,
    {String body = ''}) {
  var repo = '', title = '', text = body;
  final bodyController = TextEditingController(text: body);
  showGsDialog<void>(
    context,
    title: 'New issue',
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GsInput(hint: 'owner/repository', onChanged: (v) => repo = v),
        const SizedBox(height: Gs.s),
        GsInput(hint: 'Title', onChanged: (v) => title = v),
        const SizedBox(height: Gs.s),
        GsInput(
            controller: bodyController,
            hint: 'Description',
            maxLines: 4,
            onChanged: (v) => text = v),
      ],
    ),
    actions: (ctx) => [
      GsButton('Create', onTap: () async {
        final parts = repo.trim().split('/');
        if (parts.length != 2 || title.trim().isEmpty) {
          showGsToast(context, 'Enter owner/repository and a title.',
              error: true);
          return;
        }
        final ok = await runQueued(
            context,
            'issue',
            {
              'owner': parts[0],
              'repo': parts[1],
              'title': title.trim(),
              'body': text,
            },
            () => github.createIssue(parts[0], parts[1], title.trim(), text),
            success: 'Issue created');
        if (ok && ctx.mounted) Navigator.pop(ctx);
      }),
      GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
    ],
  );
}
