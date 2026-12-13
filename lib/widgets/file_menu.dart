import 'package:flutter/material.dart';
import '../screens/file_tools_screen.dart';
import '../services/downloads.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../utils/share_urls.dart';
import 'download_sheet.dart';
import 'share_actions.dart';

/// Actions for one file. [tools] adds find, blame and history; it is null for
/// files with no text to show, such as images.
Future<void> showFileMenu(
  BuildContext context, {
  required GitHubService github,
  required String owner,
  required String repo,
  required String path,
  String? ref,
  int? line,
  int? endLine,
  FileToolsScreen? tools,
}) {
  final url = GitHubUrls(github.apiBase)
      .file(owner, repo, path, ref: ref, line: line, endLine: endLine);
  void open(Widget screen) => Navigator.push(context, gsRoute(screen));
  return showGsSheet<void>(
    context,
    Builder(
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheet).size.height * 0.6),
        child: SingleChildScrollView(
          child: GsGroup(children: [
          if (tools != null) ...[
            GsRow(
              glyph: GsGlyph.search,
              title: 'Find and blame',
              onTap: () {
                Navigator.pop(sheet);
                open(tools);
              },
            ),
            GsRow(
              glyph: GsGlyph.commit,
              title: 'History',
              onTap: () {
                Navigator.pop(sheet);
                open(FileHistoryScreen(file: tools));
              },
            ),
          ],
          GsRow(
            glyph: GsGlyph.file,
            title: 'Download raw',
            onTap: () {
              Navigator.pop(sheet);
              startDownload(context, github,
                  DownloadRequest.raw(github.apiBase, owner, repo, path, ref));
            },
          ),
          ...shareRows(context, sheet, url),
        ]),
        ),
      ),
    ),
    title: path.split('/').last,
  );
}
