import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../../ui/components.dart';
import '../../ui/shell.dart';
import '../../ui/tokens.dart';
import '../../widgets/common.dart';
import '../data/download_manager.dart';
import '../data/install_settings.dart';
import '../data/tracked_apps.dart';
import '../domain/asset_selector.dart';
import '../platform/apk_tools.dart';
import '../platform/installer_channel.dart';

/// Downloads an APK, shows what is inside, then installs it.
Future<void> showInstallSheet(
  BuildContext context, {
  required String owner,
  required String repo,
  required String tag,
  required ReleaseAsset asset,
}) =>
    showGsSheet<void>(
      context,
      _InstallSheet(owner: owner, repo: repo, tag: tag, asset: asset),
      title: 'Install app',
    );

class _InstallSheet extends StatefulWidget {
  final String owner, repo, tag;
  final ReleaseAsset asset;
  const _InstallSheet({
    required this.owner,
    required this.repo,
    required this.tag,
    required this.asset,
  });

  @override
  State<_InstallSheet> createState() => _InstallSheetState();
}

class _InstallSheetState extends State<_InstallSheet> {
  final _downloads = DownloadManager();
  final _tools = ApkTools();
  DownloadTask? _task;
  ApkInfo? _apk, _installed;
  bool _installing = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _download();
  }

  @override
  void dispose() {
    _downloads.cancel(widget.asset.name);
    super.dispose();
  }

  void _show(void Function() change) {
    if (mounted) setState(change);
  }

  Future<void> _download() async {
    _show(() => _message = null);
    try {
      final dir = Directory('${(await getTemporaryDirectory()).path}/apk');
      await dir.create(recursive: true);
      // The file name comes from the release, so keep only safe characters.
      final safe =
          widget.asset.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final task = DownloadTask(
        id: widget.asset.name,
        url: widget.asset.downloadUrl,
        savePath: '${dir.path}/$safe',
        expectedDigest: widget.asset.digest,
      );
      _show(() => _task = task);
      await _downloads.start(task, onUpdate: (_) => _show(() {}));
      if (task.stage != DownloadStage.ready) {
        _show(() => _message = task.error ?? 'Download stopped.');
        return;
      }
      final apk = await _tools.apkInfo(task.savePath);
      if (apk == null) {
        _show(() => _message = 'This file is not a valid APK.');
        return;
      }
      final installed = await _tools.installedInfo(apk.package);
      _show(() {
        _apk = apk;
        _installed = installed;
      });
    } catch (e) {
      _show(() => _message = friendlyError(e));
    }
  }

  Future<void> _install() async {
    final apk = _apk!;
    final path = _task!.savePath;
    _show(() {
      _installing = true;
      _message = null;
    });
    try {
      final settings = await InstallSettings.load();
      var done = false;
      if (settings.useShizuku) {
        var state = await _tools.shizukuStatus();
        if (state == ShizukuState.denied) state = await _tools.shizukuRequest();
        final result = state == ShizukuState.ready
            ? await _tools.shizukuInstall(path, settings.installer)
            : 'Shizuku is not ready.';
        done = result == 'Success';
        if (!done && mounted) {
          showGsToast(context, '$result Using the normal installer.',
              error: true);
        }
      }
      if (!done) {
        final channel = InstallerChannel();
        final outcome = await channel.installApk(path);
        done = outcome == InstallOutcome.success;
        if (outcome == InstallOutcome.blocked) {
          await channel.openUnknownSourcesSettings();
          _show(() => _message =
              'Allow GitSwift to install apps, then tap Install again.');
        } else if (!done && outcome != InstallOutcome.cancelled) {
          _show(() => _message = 'Android refused it: ${outcome.name}.');
        }
      }
      if (done) {
        await TrackedApps.add(TrackedApp(
          package: apk.package,
          label: apk.label,
          owner: widget.owner,
          repo: widget.repo,
          tag: widget.tag,
        ));
        if (!mounted) return;
        showGsToast(context, 'Installed ${apk.label}');
        Navigator.pop(context);
      }
    } catch (e) {
      _show(() => _message = friendlyError(e));
    } finally {
      _show(() => _installing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: Colors.white, fontSize: Gs.fsBody);
    final apk = _apk;
    final installed = _installed;
    final task = _task;
    final signerChanged = apk?.signer != null &&
        installed?.signer != null &&
        apk!.signer != installed!.signer;
    final older = apk != null &&
        installed != null &&
        apk.versionCode < installed.versionCode;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${widget.owner}/${widget.repo} · ${widget.asset.name}',
            style: style),
        const SizedBox(height: Gs.m),
        if (apk == null && _message == null) ...[
          LinearProgressIndicator(
              value: task == null || task.progress <= 0 ? null : task.progress,
              color: Gs.accent),
          const SizedBox(height: Gs.s),
          Text('Downloading ${((task?.progress ?? 0) * 100).round()}%',
              style: style),
        ],
        if (apk != null) ...[
          Text(apk.label,
              style: style.copyWith(
                  fontSize: Gs.fsHeading, fontWeight: FontWeight.w700)),
          Text(apk.package, style: style),
          Text(
              installed == null
                  ? 'Version ${apk.versionName} (new install)'
                  : 'Version ${installed.versionName} → ${apk.versionName}',
              style: style),
          const SizedBox(height: Gs.s),
          if (signerChanged)
            Text(
                'Warning: signed by a different key than the installed app. '
                'It may not be from the same developer, and Android will '
                'refuse to update it.',
                style: style.copyWith(color: const Color(0xFFFF8A80))),
          if (older)
            Text('This is older than the installed version.', style: style),
          Text('Only install apps from developers you trust.',
              style: style.copyWith(fontSize: Gs.fsSmall)),
        ],
        if (_message != null) ...[
          const SizedBox(height: Gs.s),
          Text(_message!, style: style),
        ],
        const SizedBox(height: Gs.m),
        if (apk != null)
          GsButton(installed == null ? 'Install' : 'Update',
              loading: _installing, onTap: _installing ? null : _install)
        else if (_message != null)
          GsButton('Retry', onTap: _download),
        const SizedBox(height: Gs.s),
        GsButton('Close', primary: false, onTap: () => Navigator.pop(context)),
      ],
    );
  }
}
