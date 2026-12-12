import 'package:flutter/material.dart';

/// Asks for a title and an optional body. Returns null if cancelled.
Future<({String title, String body})?> askTitleBody(
  BuildContext context,
  String heading, {
  String titleHint = 'Title',
}) async {
  var title = '';
  var body = '';
  return showDialog<({String title, String body})>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(heading),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: InputDecoration(hintText: titleHint),
              onChanged: (v) => title = v,
            ),
            TextField(
              decoration: const InputDecoration(hintText: 'Description'),
              maxLines: 4,
              onChanged: (v) => body = v,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (title.trim().isEmpty) return;
            Navigator.pop(ctx, (title: title.trim(), body: body.trim()));
          },
          child: const Text('Submit'),
        ),
      ],
    ),
  );
}
