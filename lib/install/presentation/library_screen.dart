import 'package:flutter/material.dart';
import '../../services/github_service.dart';
import '../../ui/components.dart';
import '../../ui/icons.dart';
import '../../ui/shell.dart';
import '../../ui/tokens.dart';
import '../data/tracked_apps.dart';
import '../domain/asset_selector.dart';
import '../domain/release_apk.dart';
import '../platform/apk_tools.dart';
import '../platform/installer_channel.dart';
import 'install_sheet.dart';
import 'installer_settings_screen.dart';

typedef _Row = ({
  TrackedApp app,
  ApkInfo? installed,
  String? latest,
  ReleaseAsset? update,
});

/// Apps installed through GitSwift, with their updates.
class LibraryScreen extends StatefulWidget {
  final GitHubService github;
  const LibraryScreen({super.key, required this.github});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _tools = ApkTools();
  late Future<List<_Row>> _rows = _load();
  String _query = '';

  Future<List<_Row>> _load() async {
    final apps = await TrackedApps.load();
    if (apps.isEmpty) return [];
    final abis = await InstallerChannel().getSupportedAbis();
    return Future.wait(apps.map((app) async {
      ApkInfo? installed;
      String? latest;
      ReleaseAsset? update;
      try {
        installed = await _tools.installedInfo(app.package);
        final release =
            await widget.github.getRelease(app.owner, app.repo, 'latest');
        latest = (release['tag_name'] ?? '').toString();
        if (latest != app.tag) {
          update = AssetSelector.selectBest(releaseAssets(release), abis);
        }
      } catch (_) {
        // Show what is known; the update check can be retried.
      }
      return (app: app, installed: installed, latest: latest, update: update);
    }));
  }

  void _reload() => setState(() => _rows = _load());

  Future<void> _actions(_Row row) async {
    final app = row.app;
    final choice = await showGsSheet<String>(
      context,
      Builder(
        builder: (sheet) => GsGroup(children: [
          if (row.update != null)
            GsRow(
                glyph: GsGlyph.refresh,
                title: 'Update to ${row.latest}',
                onTap: () => Navigator.pop(sheet, 'update')),
          if (row.installed != null)
            GsRow(
                glyph: GsGlyph.external,
                title: 'Open',
                onTap: () => Navigator.pop(sheet, 'open')),
          GsRow(
              glyph: GsGlyph.close,
              title: 'Stop tracking',
              subtitle: 'The app stays installed',
              onTap: () => Navigator.pop(sheet, 'remove')),
        ]),
      ),
      title: app.label,
    );
    if (!mounted) return;
    if (choice == 'open') await _tools.openApp(app.package);
    if (choice == 'remove') await TrackedApps.remove(app.package);
    if (choice == 'update' && mounted) {
      await showInstallSheet(context,
          owner: app.owner,
          repo: app.repo,
          tag: row.latest!,
          asset: row.update!);
    }
    if (mounted && choice != null) _reload();
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'Apps Library',
        actions: [
          GsIconButton(GsGlyph.more,
              label: 'Installer settings',
              onTap: () => Navigator.push(
                  context, gsRoute(const InstallerSettingsScreen()))),
        ],
        body: GsRefresh(
          onRefresh: () async => _reload(),
          child: FutureBuilder<List<_Row>>(
            future: _rows,
            builder: (context, snapshot) {
              final rows = (snapshot.data ?? const <_Row>[])
                  .where((r) => r.app.label.toLowerCase().contains(_query));
              return ListView(
                padding: const EdgeInsets.all(Gs.l),
                children: [
                  GsSearchField(
                    hint: 'Search tracked apps...',
                    onChanged: (v) => setState(() => _query = v.toLowerCase()),
                  ),
                  const SizedBox(height: Gs.m),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const GsSkeleton(height: 72)
                  else if (rows.isEmpty)
                    const GsState(
                        'No apps here yet. Install an APK from a release or from Explore.')
                  else
                    for (final row in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Gs.s),
                        child: GsRow(
                          card: true,
                          glyph: GsGlyph.apps,
                          iconColor: row.update != null ? Gs.accent : null,
                          title: row.app.label,
                          subtitle: [
                            '${row.app.owner}/${row.app.repo}',
                            row.installed == null
                                ? 'Not installed'
                                : row.installed!.versionName,
                            if (row.update != null)
                              'Update: ${row.latest}',
                          ].join(' · '),
                          onTap: () => _actions(row),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      );
}
