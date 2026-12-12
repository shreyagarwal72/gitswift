import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../install/data/download_manager.dart';
import '../install/platform/installer_channel.dart';
import '../services/github_service.dart';
import '../services/update_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import 'common.dart';

/// Settings row: checks GitHub Releases and installs a newer GitSwift.
class UpdateRow extends StatefulWidget {
  final GitHubService github;
  const UpdateRow({super.key, required this.github});

  @override
  State<UpdateRow> createState() => _UpdateRowState();
}

class _UpdateRowState extends State<UpdateRow> {
  final _service = UpdateService();
  String _version = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    UpdateService.installedVersion().then((v) {
      if (mounted) setState(() => _version = v);
    });
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    UpdateInfo? info;
    final ok = await runAction(context, () async {
      info = await _service.check(widget.github);
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (info == null) {
      showGsToast(context, 'GitSwift $_version is up to date');
      return;
    }
    await showUpdateSheet(context, _service, info!);
  }

  @override
  Widget build(BuildContext context) => GsRow(
        glyph: GsGlyph.release,
        title: 'Check for updates',
        subtitle: _busy ? 'Checking…' : 'Installed: $_version',
        onTap: _busy ? null : _check,
      );
}

Future<void> showUpdateSheet(
    BuildContext context, UpdateService service, UpdateInfo info) {
  return showGsSheet<void>(context, _UpdateSheet(service: service, info: info));
}

class _UpdateSheet extends StatefulWidget {
  final UpdateService service;
  final UpdateInfo info;
  const _UpdateSheet({required this.service, required this.info});

  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet> {
  DownloadTask? _task;
  String? _message;
  bool _working = false;

  Future<void> _go() async {
    setState(() {
      _working = true;
      _message = null;
    });
    final task = await widget.service.download(widget.info, onUpdate: (t) {
      if (mounted) setState(() => _task = t);
    });
    if (!mounted) return;
    if (task.stage != DownloadStage.ready) {
      setState(() {
        _working = false;
        _message = task.error ?? 'Download did not finish.';
      });
      return;
    }
    setState(() => task.stage = DownloadStage.installing);
    final outcome = await widget.service.install(task);
    if (!mounted) return;
    switch (outcome) {
      case InstallOutcome.success:
        Navigator.pop(context);
        return;
      case InstallOutcome.blocked:
        setState(() {
          _working = false;
          _message = 'Allow GitSwift to install apps, then tap Update again.';
        });
        await widget.service.openUnknownSourcesSettings();
        return;
      case InstallOutcome.conflict:
        _fail('This build is signed with a different key than the installed '
            'app, so Android refuses the update. Uninstall GitSwift and '
            'install the new APK from the release page.');
        return;
      case InstallOutcome.storage:
        _fail('Not enough free storage to install the update.');
        return;
      case InstallOutcome.incompatible:
        _fail('This update is not compatible with this phone.');
        return;
      case InstallOutcome.cancelled:
        _fail('Install cancelled.');
        return;
    }
  }

  void _fail(String message) => setState(() {
        _working = false;
        _message = message;
      });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final task = _task;
    final stage = task?.stage;
    final status = switch (stage) {
      DownloadStage.downloading =>
        'Downloading ${((task?.progress ?? 0) * 100).round()}%',
      DownloadStage.verifying => 'Verifying…',
      DownloadStage.installing => 'Waiting for Android to install…',
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.all(Gs.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('GitSwift ${widget.info.tag} is available', style: g.heading),
          const SizedBox(height: Gs.s),
          Text(widget.info.asset.name, style: g.caption),
          if (widget.info.notes.trim().isNotEmpty) ...[
            const SizedBox(height: Gs.m),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: SingleChildScrollView(
                  child: Text(widget.info.notes.trim(), style: g.body)),
            ),
          ],
          if (status != null) ...[
            const SizedBox(height: Gs.m),
            LinearProgressIndicator(
              value: stage == DownloadStage.downloading ? task?.progress : null,
              color: Gs.accent,
            ),
            const SizedBox(height: Gs.s),
            Text(status, style: g.caption),
          ],
          if (_message != null) ...[
            const SizedBox(height: Gs.m),
            Text(_message!, style: g.body.copyWith(color: Gs.danger)),
          ],
          const SizedBox(height: Gs.l),
          Row(
            children: [
              Expanded(
                  child: GsButton('Update',
                      onTap: _working ? null : _go, loading: _working)),
              const SizedBox(width: Gs.s),
              GsButton('Release page',
                  primary: false,
                  onTap: () => launchUrl(Uri.parse(widget.info.pageUrl),
                      mode: LaunchMode.externalApplication)),
            ],
          ),
        ],
      ),
    );
  }
}
