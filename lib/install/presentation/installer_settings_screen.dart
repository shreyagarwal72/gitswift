import 'package:flutter/material.dart';
import '../../ui/components.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/shell.dart';
import '../../ui/tokens.dart';
import '../data/install_settings.dart';
import '../platform/apk_tools.dart';

class InstallerSettingsScreen extends StatefulWidget {
  const InstallerSettingsScreen({super.key});

  @override
  State<InstallerSettingsScreen> createState() =>
      _InstallerSettingsScreenState();
}

class _InstallerSettingsScreenState extends State<InstallerSettingsScreen> {
  final _tools = ApkTools();
  InstallSettings _settings = const InstallSettings();
  ShizukuState _state = ShizukuState.unavailable;

  @override
  void initState() {
    super.initState();
    InstallSettings.load().then((s) {
      if (mounted) setState(() => _settings = s);
    });
    _check();
  }

  Future<void> _check({bool ask = false}) async {
    try {
      final state =
          await (ask ? _tools.shizukuRequest() : _tools.shizukuStatus());
      if (mounted) setState(() => _state = state);
    } catch (_) {
      // Not running on Android.
    }
  }

  Future<void> _save(bool shizuku, String? installer) async {
    final next = InstallSettings(useShizuku: shizuku, installer: installer);
    setState(() => _settings = next);
    await next.save();
    if (shizuku) await _check(ask: true);
  }

  Future<void> _custom() async {
    var typed = _settings.installer ?? '';
    final ok = await showGsDialog<bool>(
      context,
      title: 'Custom installer',
      content: GsInput(hint: 'com.example.store', onChanged: (v) => typed = v),
      actions: (ctx) => [
        GsButton('Save', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    if (ok != true || !mounted) return;
    if (!isValidPackageName(typed.trim())) {
      showGsToast(context, 'That is not a package name.', error: true);
      return;
    }
    await _save(_settings.useShizuku, typed.trim());
  }

  Widget _option(String title, String? subtitle, bool on, VoidCallback onTap) =>
      GsRow(
        glyph: on ? GsGlyph.checkCircle : null,
        iconColor: Gs.accent,
        title: title,
        subtitle: subtitle,
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final installer = _settings.installer;
    final custom =
        installer != null && !installerPresets.containsValue(installer);
    return GsScaffold(
      title: 'App installer',
      body: ListView(
        padding: const EdgeInsets.all(Gs.l),
        children: [
          GsSegmented(
            options: const ['Normal', 'Shizuku'],
            selectedIndex: _settings.useShizuku ? 1 : 0,
            onChanged: (i) => _save(i == 1, installer),
          ),
          const SizedBox(height: Gs.s),
          Text(
              !_settings.useShizuku
                  ? 'Android asks you to confirm each install.'
                  : switch (_state) {
                      ShizukuState.ready => 'Shizuku is ready.',
                      ShizukuState.denied =>
                        'Shizuku is running but GitSwift is not allowed. Tap Shizuku to ask again.',
                      ShizukuState.unavailable =>
                        'Shizuku is not running. Installs use the normal way until it is.',
                    },
              style: g.caption),
          if (_settings.useShizuku) ...[
            const SizedBox(height: Gs.l),
            GsGroup(label: 'Recorded as installed by', children: [
              _option('System default', null, installer == null,
                  () => _save(true, null)),
              for (final e in installerPresets.entries)
                _option(e.key, e.value, installer == e.value,
                    () => _save(true, e.value)),
              _option('Custom…', custom ? installer : null, custom, _custom),
            ]),
            const SizedBox(height: Gs.s),
            Text(
                'This is only a label. It does not give updates or safety '
                'checks from that store.',
                style: g.caption),
          ],
        ],
      ),
    );
  }
}
