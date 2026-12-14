import 'package:flutter/widgets.dart';
import '../services/alerts_service.dart';
import '../services/app_lock_service.dart';
import '../services/device_prefs.dart';
import '../screens/api_list_screen.dart' show askFields;
import '../services/disk_cache.dart';
import '../services/offline_queue.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../theme/app_theme.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';
import 'common.dart';

class AlertsToggle extends StatefulWidget {
  const AlertsToggle({super.key});

  @override
  State<AlertsToggle> createState() => _AlertsToggleState();
}

class _AlertsToggleState extends State<AlertsToggle> {
  bool _on = false;

  @override
  void initState() {
    super.initState();
    AlertsService.isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  @override
  Widget build(BuildContext context) => GsToggleRow(
        glyph: GsGlyph.bell,
        title: 'Background alerts',
        value: _on,
        onChanged: (v) => runAction(context, () async {
          final state = await AlertsService.setEnabled(v);
          if (mounted) setState(() => _on = state);
        }),
      );
}

class AccentPicker extends StatelessWidget {
  const AccentPicker({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Gs.m),
        child: GsSegmented(
          options: const ['Orange', 'Blue', 'Green', 'Purple'],
          selectedIndex: AppTheme.accent.value,
          onChanged: AppTheme.setAccent,
        ),
      );
}

class AppLockToggle extends StatefulWidget {
  const AppLockToggle({super.key});

  @override
  State<AppLockToggle> createState() => _AppLockToggleState();
}

class _AppLockToggleState extends State<AppLockToggle> {
  bool _on = false;

  @override
  void initState() {
    super.initState();
    AppLockService.isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  Future<void> _change(bool v) async {
    final state = await AppLockService.setEnabled(v);
    if (!mounted) return;
    setState(() => _on = state);
    if (v && !state) {
      showGsToast(
          context,
          'Could not turn on app lock. Set up a fingerprint or screen lock '
          'in your phone settings first.',
          error: true);
    }
  }

  @override
  Widget build(BuildContext context) => GsToggleRow(
        glyph: GsGlyph.key,
        title: 'App lock (fingerprint / face)',
        value: _on,
        onChanged: _change,
      );
}

/// Pending offline writes, with a manual "sync now".
class SyncStatusRow extends StatefulWidget {
  const SyncStatusRow({super.key});

  @override
  State<SyncStatusRow> createState() => _SyncStatusRowState();
}

class _SyncStatusRowState extends State<SyncStatusRow> {
  final _sync = OfflineSync.instance;

  @override
  void initState() {
    super.initState();
    _sync.addListener(_changed);
  }

  @override
  void dispose() {
    _sync.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final n = _sync.pendingCount;
    return GsRow(
      glyph: GsGlyph.refresh,
      title: n == 0 ? 'Offline changes: all synced' : 'Waiting to sync: $n',
      subtitle: n == 0 ? null : 'Tap to sync now',
      onTap: n == 0
          ? null
          : () async {
              final sent = await _sync.flush();
              if (!context.mounted) return;
              showGsToast(
                  context,
                  sent > 0
                      ? 'Synced $sent change${sent == 1 ? '' : 's'}'
                      : 'Still offline, will retry automatically');
            },
    );
  }
}

class OfflineCacheRow extends StatefulWidget {
  const OfflineCacheRow({super.key});

  @override
  State<OfflineCacheRow> createState() => _OfflineCacheRowState();
}

class _OfflineCacheRowState extends State<OfflineCacheRow> {
  int? _bytes;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final b = await DiskCache.instance.sizeBytes();
    if (mounted) setState(() => _bytes = b);
  }

  static String _fmt(int b) => b < 1024 * 1024
      ? '${(b / 1024).toStringAsFixed(0)} KB'
      : '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) => GsRow(
        glyph: GsGlyph.trash,
        title: 'Clear offline cache',
        subtitle: _bytes == null ? null : 'Saved for airplane mode: ${_fmt(_bytes!)}',
        onTap: () async {
          await DiskCache.instance.clear();
          await _refresh();
          if (context.mounted) showGsToast(context, 'Offline cache cleared');
        },
      );
}

class BuildAlertsToggle extends StatefulWidget {
  const BuildAlertsToggle({super.key});

  @override
  State<BuildAlertsToggle> createState() => _BuildAlertsToggleState();
}

class _BuildAlertsToggleState extends State<BuildAlertsToggle> {
  bool _on = false;

  @override
  void initState() {
    super.initState();
    AlertsService.buildAlerts().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  @override
  Widget build(BuildContext context) => GsToggleRow(
        glyph: GsGlyph.error,
        title: 'Build failure alerts (needs background alerts)',
        value: _on,
        onChanged: (v) => runAction(context, () async {
          await AlertsService.setBuildAlerts(v);
          if (mounted) setState(() => _on = v);
        }),
      );
}

class ReduceMotionToggle extends StatelessWidget {
  const ReduceMotionToggle({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: reduceMotion,
        builder: (_, on, __) => GsToggleRow(
          glyph: GsGlyph.timer,
          title: 'Reduce motion',
          value: on,
          onChanged: setReduceMotion,
        ),
      );
}

class HapticsToggle extends StatelessWidget {
  const HapticsToggle({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: haptics,
        builder: (_, on, __) => GsToggleRow(
          glyph: GsGlyph.checkCircle,
          title: 'Haptics',
          value: on,
          onChanged: setHaptics,
        ),
      );
}

class PullStyleToggle extends StatelessWidget {
  const PullStyleToggle({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: commitLinePull,
        builder: (_, on, __) => GsToggleRow(
          glyph: GsGlyph.merge,
          title: 'Commit Line pull to refresh',
          value: on,
          onChanged: setCommitLinePull,
        ),
      );
}

/// Backup PIN for the app lock.
class AppPinRow extends StatelessWidget {
  const AppPinRow({super.key});

  Future<void> _change(BuildContext context) async {
    final has = await AppLockService.hasPin();
    if (!context.mounted) return;
    final v = await askFields(context, has ? 'Change PIN' : 'Set PIN', [
      if (has) 'Current PIN',
      'New PIN, 4 to 12 digits (empty removes)'
    ]);
    if (v == null || !context.mounted) return;
    if (has && !await AppLockService.checkPin(v.first)) {
      if (context.mounted) {
        showGsToast(context, 'Wrong PIN.', error: true);
      }
      return;
    }
    final next = v.last;
    if (next.isNotEmpty && !RegExp(r'^\d{4,12}$').hasMatch(next)) {
      if (context.mounted) {
        showGsToast(context, 'Use 4 to 12 digits.', error: true);
      }
      return;
    }
    if (next.isEmpty) {
      await AppLockService.removePin();
    } else {
      await AppLockService.setPin(next);
    }
    if (context.mounted) showGsToast(context, 'Saved');
  }

  @override
  Widget build(BuildContext context) => GsRow(
        glyph: GsGlyph.key,
        title: 'App lock PIN',
        onTap: () => _change(context),
      );
}
