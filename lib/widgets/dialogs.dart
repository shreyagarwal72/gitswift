import 'package:flutter/material.dart';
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
