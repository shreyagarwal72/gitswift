import 'package:flutter/widgets.dart';

import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Asks for one file and saves it as a secret gist. True if one was created.
Future<bool> showCreateGistDialog(
    BuildContext context, GitHubService github) async {
  final fileCtrl = TextEditingController(text: 'snippet.txt');
  final codeCtrl = TextEditingController();
  var busy = false;
  final created = await showGsDialog<bool>(
    context,
    title: 'New secret gist',
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GsInput(controller: fileCtrl, hint: 'Filename'),
        const SizedBox(height: Gs.s),
        GsInput(controller: codeCtrl, hint: 'Code snippet...', maxLines: 4),
      ],
    ),
    actions: (ctx) => [
      GsButton('Create', onTap: () async {
        // A second tap while saving would create a second gist.
        if (busy) return;
        if (codeCtrl.text.trim().isEmpty) {
          showGsToast(context, 'Write something first.', error: true);
          return;
        }
        busy = true;
        final name = fileCtrl.text.trim();
        final ok = await runAction(
          context,
          () => github.createGist(name.isEmpty ? 'snippet.txt' : name,
              codeCtrl.text, 'Created with GitSwift'),
          success: 'Gist created',
        );
        busy = false;
        if (ok && ctx.mounted) Navigator.pop(ctx, true);
      }),
      GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
    ],
  );
  return created ?? false;
}
