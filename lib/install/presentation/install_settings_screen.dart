import 'package:flutter/material.dart';
import '../../ui/components.dart';
import '../../ui/controls.dart';
import '../../ui/shell.dart';
import '../../ui/tokens.dart';
import '../data/install_settings.dart';
import '../platform/installer_channel.dart';

/// Settings: how APKs are installed, and who Android records as installer.
class InstallSettingsScreen extends StatefulWidget {
  const InstallSettingsScreen({super.key});

  @override
  State<InstallSettingsScreen> createState() => _InstallSettingsScreenState();
}

class _InstallSettingsScreenState extends State<InstallSettingsScreen> {
  final _store = InstallSettingsStore();
  final _channel = InstallerChannel();
  final _custom = TextEditingController();
  InstallSettings? _settings;
  ShizukuStatus? _status;
  bool _asking = false;

  static const _labels = {
    InstalledBy.system: 'System default',
    InstalledBy.playStore: 'Play Store',
    InstalledBy.fdroid: 'F-Droid',
    InstalledBy.obtainium: 'Obtainium',
    InstalledBy.custom: 'Custom',
  };

  @override
  void initState() {
    super.initState();
    _store.load().then((s) {
      if (!mounted) return;
      _custom.text = s.customPackage;
      setState(() => _settings = s);
      if (s.mode == InstallMode.shizuku) _refreshStatus();
    });
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    final status = await _channel.shizukuStatus();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _update(InstallSettings next) async {
    setState(() => _settings = next);
    try {
      await _store.save(next);
    } catch (_) {
      if (mounted) showGsToast(context, 'Could not save the setting', error: true);
    }
  }

  Future<void> _allow() async {
    setState(() => _asking = true);
    final granted = await _channel.requestShizukuPermission();
    await _refreshStatus();
    if (!mounted) return;
    setState(() => _asking = false);
    if (!granted) {
      showGsToast(context, 'Shizuku did not give permission', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final s = _settings;
    if (s == null) {
      return const GsScaffold(
          title: 'Installer', body: Center(child: GsSpinner()));
    }
    final shizuku = s.mode == InstallMode.shizuku;
    final customInvalid = s.installedBy == InstalledBy.custom &&
        _custom.text.isNotEmpty &&
        !InstallSettings.isValidPackage(_custom.text);

    return GsScaffold(
      title: 'Installer',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
        children: [
          Text('Install method', style: g.heading),
          const SizedBox(height: Gs.s),
          GsSegmented(
            options: const ['Normal', 'Shizuku'],
            selectedIndex: shizuku ? 1 : 0,
            onChanged: (i) {
              final mode = i == 1 ? InstallMode.shizuku : InstallMode.normal;
              _update(s.copyWith(mode: mode));
              if (mode == InstallMode.shizuku) _refreshStatus();
            },
          ),
          const SizedBox(height: Gs.s),
          Text(
              shizuku
                  ? 'Installs without asking each time. If it fails, GitSwift '
                      'uses the normal installer instead.'
                  : 'Android asks you to confirm each install.',
              style: g.caption),
          if (shizuku) ...[
            const SizedBox(height: Gs.m),
            GsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      switch (_status) {
                        null => 'Checking Shizuku…',
                        ShizukuStatus.ready => 'Shizuku is ready',
                        ShizukuStatus.needsPermission =>
                          'Shizuku is running. GitSwift needs your permission.',
                        ShizukuStatus.unavailable =>
                          'Shizuku is not running. Install it, start it, then '
                              'check again.',
                      },
                      style: g.body.copyWith(
                          color: _status == ShizukuStatus.ready
                              ? Gs.success
                              : g.text)),
                  const SizedBox(height: Gs.m),
                  if (_status == ShizukuStatus.needsPermission)
                    GsButton('Allow Shizuku', onTap: _allow, loading: _asking)
                  else
                    GsButton('Check again',
                        primary: false, onTap: _refreshStatus),
                ],
              ),
            ),
          ],
          const SizedBox(height: Gs.l),
          Text('Installed by', style: g.heading),
          const SizedBox(height: 4),
          Text(
              shizuku
                  ? 'The app Android shows as the installer of what you install.'
                  : 'Only works with Shizuku. Turn it on above to choose.',
              style: g.caption),
          const SizedBox(height: Gs.s),
          Opacity(
            opacity: shizuku ? 1 : 0.45,
            child: Column(
              children: [
                for (final entry in _labels.entries)
                  _Choice(
                    label: entry.value,
                    selected: s.installedBy == entry.key,
                    onTap: shizuku
                        ? () => _update(s.copyWith(installedBy: entry.key))
                        : null,
                  ),
                if (s.installedBy == InstalledBy.custom) ...[
                  const SizedBox(height: Gs.s),
                  GsInput(
                    controller: _custom,
                    hint: 'Package name, e.g. com.example.store',
                    onChanged: (v) {
                      final text = v.trim();
                      _update(s.copyWith(customPackage: text));
                    },
                  ),
                  if (customInvalid)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('That is not a valid package name.',
                          style: g.caption.copyWith(color: Gs.danger)),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Radio-style row drawn with the app's own tokens.
class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  const _Choice({required this.label, required this.selected, this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Pressable(
      onTap: onTap,
      label: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: Gs.m, vertical: 10),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: g.surface,
          borderRadius: BorderRadius.circular(Gs.radius),
        ),
        child: Row(
          children: [
            Expanded(
                child: Text(label,
                    style: g.body.copyWith(fontWeight: FontWeight.w600))),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: selected ? Gs.accent : g.muted, width: 2),
              ),
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: selected ? 12 : 0,
                  height: selected ? 12 : 0,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: Gs.accent),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
