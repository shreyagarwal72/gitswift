import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../ui/components.dart';
import '../ui/composer_screen.dart';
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
  openComposer(
    context,
    heading: 'New issue',
    github: github,
    // Shared text must not be replaced by an older draft, or leave one.
    draftKey: body.isEmpty ? 'issue:new' : null,
    withTitle: true,
    initialBody: body,
    hint: 'Description',
    actions: const [(label: 'Create issue', value: 'create', needsBody: false)],
    onSubmit: (ctx, r) {
      final parts = r.repo.split('/');
      return runQueued(
        ctx,
        'issue',
        {'owner': parts[0], 'repo': parts[1], 'title': r.title, 'body': r.body},
        () => github.createIssue(parts[0], parts[1], r.title, r.body),
        success: 'Issue created',
      );
    },
  );
}
