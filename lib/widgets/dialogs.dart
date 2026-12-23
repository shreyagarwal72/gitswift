import 'package:flutter/widgets.dart';
import '../ui/components.dart';
import '../ui/shell.dart';

/// Asks for a title and an optional body. Returns null if cancelled.
Future<({String title, String body})?> askTitleBody(
  BuildContext context,
  String heading, {
  String titleHint = 'Title',
}) async {
  var title = '';
  var body = '';
  return showGsDialog<({String title, String body})>(
    context,
    title: heading,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GsInput(hint: titleHint, onChanged: (v) => title = v),
        const SizedBox(height: 10),
        GsInput(hint: 'Description', maxLines: 4, onChanged: (v) => body = v),
      ],
    ),
    actions: (ctx) => [
      GsButton('Submit', onTap: () {
        if (title.trim().isEmpty) return;
        Navigator.pop(ctx, (title: title.trim(), body: body.trim()));
      }),
      GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
    ],
  );
}

/// Standardized confirmation dialog for destructive or important actions.
Future<bool> confirmGsAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
}) async {
  final result = await showGsDialog<bool>(
    context,
    title: title,
    content: Text(message),
    actions: (ctx) => [
      GsButton(confirmLabel, onTap: () => Navigator.pop(ctx, true)),
      GsButton(cancelLabel, primary: false, onTap: () => Navigator.pop(ctx, false)),
    ],
  );
  return result == true;
}

/// Dialog shown when a GitHub API request fails because the token lacks a scope.
Future<void> showScopeWarningDialog(
  BuildContext context, {
  required String scope,
  required String actionDescription,
  VoidCallback? onReauth,
}) {
  return showGsDialog<void>(
    context,
    title: 'Permission required',
    content: Text(
      'Your current GitHub token does not have the "$scope" permission needed to $actionDescription.\n\n'
      'Re-authenticate with an updated token or grant "$scope" in GitHub settings.',
    ),
    actions: (ctx) => [
      if (onReauth != null)
        GsButton('Update token', onTap: () {
          Navigator.pop(ctx);
          onReauth();
        }),
      GsButton('Close', primary: false, onTap: () => Navigator.pop(ctx)),
    ],
  );
}

/// Prompt shown before leaving an editor with unsaved changes.
Future<bool> confirmDiscardChanges(BuildContext context) {
  return confirmGsAction(
    context,
    title: 'Discard unsaved changes?',
    message: 'You have unsaved edits. If you go back now, your changes will be lost.',
    confirmLabel: 'Discard',
    cancelLabel: 'Keep editing',
  );
}
