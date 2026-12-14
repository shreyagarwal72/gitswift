import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import '../../screens/release_screen.dart';
import '../../services/error_log.dart';
import '../../services/github_service.dart';
import '../../ui/components.dart';
import '../../ui/icons.dart';
import '../../ui/shell.dart';
import '../../ui/tokens.dart';
import '../../widgets/skeleton_card.dart';
import '../data/tracked_apps.dart';
import '../domain/install_check.dart';
import '../domain/version_math.dart';
import '../platform/installer_channel.dart';
import 'install_sheet.dart';

/// One row of the library: a tracked app, what is installed and whether its
/// repository has a newer release.
class LibraryEntry {
  final TrackedApp tracked;
  final InstalledApp? installed;
  final Uint8List? icon;

  /// Tag of the newest release. Null until checked, or when the check failed.
  final String? latestTag;
  final Map<String, dynamic>? latestRelease;
  final bool checking;

  const LibraryEntry({
    required this.tracked,
    this.installed,
    this.icon,
    this.latestTag,
    this.latestRelease,
    this.checking = false,
  });

  LibraryEntry withLatest(Map<String, dynamic>? release) => LibraryEntry(
        tracked: tracked,
        installed: installed,
        icon: icon,
        latestTag: release?['tag_name']?.toString(),
        latestRelease: release,
      );

  LibraryEntry get done => LibraryEntry(
        tracked: tracked,
        installed: installed,
        icon: icon,
        latestTag: latestTag,
        latestRelease: latestRelease,
      );

  String get title => installed?.label.isNotEmpty == true
      ? installed!.label
      : (tracked.label.isNotEmpty ? tracked.label : tracked.repo);

  bool get isInstalled => installed != null;

  bool get hasUpdate {
    final tag = latestTag;
    final app = installed;
    if (tag == null || tag.isEmpty || app == null) return false;
    if (tag == tracked.tag) return false;
    return VersionMath.isUpdate(app.versionName, tag);
  }
}

class LibraryScreen extends StatefulWidget {
  final GitHubService github;
  const LibraryScreen({super.key, required this.github});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _searchCtrl = TextEditingController();
  final _store = TrackedApps();
  final _channel = InstallerChannel();
  List<LibraryEntry>? _entries;
  Object? _error;

  /// Bumped on each load so a slow, older check cannot overwrite a newer one.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final gen = ++_generation;
    try {
      final tracked = await _store.load();
      final entries = await Future.wait(tracked.map(_read));
      if (!mounted || gen != _generation) return;
      setState(() {
        _entries = [for (final e in entries) e];
        _error = null;
      });
      await _checkUpdates(gen);
    } catch (e, stack) {
      ErrorLog.add(e, stack);
      if (mounted && gen == _generation) setState(() => _error = e);
    }
  }

  Future<LibraryEntry> _read(TrackedApp app) async {
    InstalledApp? installed;
    Uint8List? icon;
    try {
      installed = await _channel.getInstalledApp(app.packageName);
      if (installed != null) icon = await _channel.getAppIcon(app.packageName);
    } catch (e, stack) {
      ErrorLog.add(e, stack);
    }
    return LibraryEntry(tracked: app, installed: installed, icon: icon);
  }

  Future<void> _checkUpdates(int gen) async {
    final entries = _entries;
    if (entries == null) return;
    if (!mounted || gen != _generation) return;
    setState(() => _entries = [
          for (final e in entries)
            e.isInstalled
                ? LibraryEntry(
                    tracked: e.tracked,
                    installed: e.installed,
                    icon: e.icon,
                    checking: true)
                : e,
        ]);
    await Future.wait([
      for (final e in entries)
        if (e.isInstalled) _checkOne(e, gen),
    ]);
  }

  Future<void> _checkOne(LibraryEntry entry, int gen) async {
    LibraryEntry result;
    try {
      final release = await widget.github
          .fetchLatestRelease(entry.tracked.owner, entry.tracked.repo);
      result = entry.withLatest(release);
    } catch (_) {
      // Offline or rate limited: show the app without an update verdict.
      result = entry.done;
    }
    if (!mounted || gen != _generation) return;
    setState(() {
      _entries = [
        for (final e in _entries ?? const <LibraryEntry>[])
          e.tracked.packageName == entry.tracked.packageName ? result : e,
      ];
    });
  }

  Future<void> _update(LibraryEntry e) async {
    final release = e.latestRelease;
    if (release == null) return;
    await installFromRelease(
      context,
      github: widget.github,
      owner: e.tracked.owner,
      repo: e.tracked.repo,
      release: release,
      expectedPackage: e.tracked.packageName,
    );
    if (mounted) _load();
  }

  void _open(LibraryEntry e) => Navigator.push(
        context,
        gsRoute(ReleaseScreen(
          github: widget.github,
          owner: e.tracked.owner,
          repo: e.tracked.repo,
          tag: e.latestTag ?? 'latest',
        )),
      );

  Future<void> _remove(LibraryEntry e) async {
    await _store.untrack(e.tracked.packageName);
    if (mounted) _load();
  }

  List<LibraryEntry> get _visible {
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = [
      for (final e in _entries ?? const <LibraryEntry>[])
        if (q.isEmpty ||
            e.title.toLowerCase().contains(q) ||
            e.tracked.packageName.toLowerCase().contains(q) ||
            e.tracked.fullName.toLowerCase().contains(q))
          e,
    ];
    list.sort((a, b) {
      if (a.hasUpdate != b.hasUpdate) return a.hasUpdate ? -1 : 1;
      if (a.isInstalled != b.isInstalled) return a.isInstalled ? -1 : 1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final entries = _entries;
    final visible = _visible;
    final updates = visible.where((e) => e.hasUpdate).length;

    Widget body;
    if (_error != null && entries == null) {
      body = GsState('Could not read your apps.', onRetry: _load);
    } else if (entries == null) {
      body = const GsSkeleton(height: 72);
    } else if (entries.isEmpty) {
      body = const EmptyStateCard(
        glyph: GsGlyph.apps,
        message:
            'No apps yet. Install an APK from a GitHub release and it shows up here with its updates.',
      );
    } else if (visible.isEmpty) {
      body = const GsState('No app matches your search.');
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (updates > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: Gs.s),
              child: Text(
                  updates == 1 ? '1 update available' : '$updates updates available',
                  style: g.heading.copyWith(color: Gs.accent)),
            ),
          for (final e in visible) ...[
            _AppRow(
              entry: e,
              onOpen: () => _open(e),
              onUpdate: () => _update(e),
              onRemove: () => _remove(e),
            ),
            const SizedBox(height: Gs.s),
          ],
        ],
      );
    }

    return GsScaffold(
      title: 'Apps Library',
      body: GsRefresh(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(Gs.l),
          children: [
            GsSearchField(
              controller: _searchCtrl,
              hint: 'Search your apps...',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),
            body,
          ],
        ),
      ),
    );
  }
}

class _AppRow extends StatelessWidget {
  final LibraryEntry entry;
  final VoidCallback onOpen;
  final VoidCallback onUpdate;
  final VoidCallback onRemove;
  const _AppRow({
    required this.entry,
    required this.onOpen,
    required this.onUpdate,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final installed = entry.installed;
    final String status;
    if (installed == null) {
      status = 'No longer installed';
    } else if (entry.hasUpdate) {
      status = '${installed.versionName} → ${entry.latestTag}';
    } else if (entry.checking) {
      status = '${installed.versionName} · checking…';
    } else if (entry.latestTag != null) {
      status = '${installed.versionName} · up to date';
    } else {
      status = installed.versionName;
    }

    return Pressable(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.all(Gs.m),
        decoration: BoxDecoration(
          color: g.surface,
          borderRadius: BorderRadius.circular(Gs.radius),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 44,
                height: 44,
                child: entry.icon != null
                    ? Image.memory(entry.icon!, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            Center(child: GsIcon(GsGlyph.apps, color: g.muted)))
                    : Center(child: GsIcon(GsGlyph.apps, color: g.muted)),
              ),
            ),
            const SizedBox(width: Gs.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: g.body.copyWith(fontWeight: FontWeight.w600)),
                  Text(status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: g.caption),
                  Text(entry.tracked.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: g.caption),
                ],
              ),
            ),
            if (entry.hasUpdate)
              SizedBox(
                  width: 110,
                  child: GsButton('Update', onTap: onUpdate))
            else if (!entry.isInstalled)
              GsIconButton(GsGlyph.trash,
                  label: 'Remove from list', onTap: onRemove),
          ],
        ),
      ),
    );
  }
}
