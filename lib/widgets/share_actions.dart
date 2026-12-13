import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../screens/detail_screen.dart' show openUrl;
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';

/// Share, Copy link and Open in browser rows for [url].
/// [context] must outlive the sheet the rows sit in.
List<Widget> shareRows(
        BuildContext context, BuildContext sheet, String url) =>
    [
      GsRow(
        glyph: GsGlyph.northEast,
        title: 'Share',
        onTap: () {
          Navigator.pop(sheet);
          runShare(url);
        },
      ),
      GsRow(
        glyph: GsGlyph.copy,
        title: 'Copy link',
        onTap: () {
          Navigator.pop(sheet);
          Clipboard.setData(ClipboardData(text: url));
          showGsToast(context, 'Link copied');
        },
      ),
      GsRow(
        glyph: GsGlyph.external,
        title: 'Open in browser',
        onTap: () {
          Navigator.pop(sheet);
          openUrl(url);
        },
      ),
    ];

Future<void> runShare(String url) =>
    SharePlus.instance.share(ShareParams(uri: Uri.parse(url)));

Future<void> showShareSheet(BuildContext context, String url,
        {String title = 'Share'}) =>
    showGsSheet<void>(
      context,
      Builder(
        builder: (sheet) =>
            GsGroup(children: shareRows(context, sheet, url)),
      ),
      title: title,
    );

/// Top bar button that opens the share sheet.
class ShareButton extends StatelessWidget {
  final String url;
  final Color? color;
  const ShareButton(this.url, {super.key, this.color});

  @override
  Widget build(BuildContext context) => GsIconButton(
        GsGlyph.northEast,
        label: 'Share',
        color: color,
        onTap: () => showShareSheet(context, url),
      );
}
