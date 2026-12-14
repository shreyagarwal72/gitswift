import 'dart:io';
import 'package:flutter/widgets.dart';
import '../../ui/motion.dart';
import 'package:path_provider/path_provider.dart';
import '../../services/downloads.dart';
import '../../services/error_log.dart';
import '../../services/github_service.dart';
import '../../services/live_updates_service.dart';
import '../../ui/components.dart';
import '../../ui/shell.dart';
import '../../ui/tokens.dart';
import '../data/download_manager.dart';
import '../data/install_settings.dart';
import '../data/tracked_apps.dart';
import '../domain/asset_selector.dart';
import '../domain/install_check.dart';
import '../platform/installer_channel.dart';

/// Picks the APK of [release] that fits this phone (or uses [asset] when the
/// caller already chose one) and opens the install sheet for it.
Future<void> installFromRelease(
  BuildContext context, {
  required GitHubService github,
  required String owner,
  required String repo,
  required Map<String, dynamic> release,
  ReleaseAsset? asset,
  String? expectedPackage,
}) async {
  var pick = asset;
  if (pick == null) {
    List<String> abis;
    try {
      abis = await InstallerChannel().getSupportedAbis();
    } catch (_) {
      abis = const ['arm64-v8a'];
    }
    pick = AssetSelector.selectBest(
        ReleaseAsset.listFrom(release['assets']), abis);
  }
  if (!context.mounted) return;
  if (pick == null) {
    showGsToast(context, 'This release has no APK that fits your phone',
        error: true);
    return;
  }
  final job = InstallJob(
    github: github,
    owner: owner,
    repo: repo,
    tag: (release['tag_name'] ?? '').toString(),
    asset: pick,
    expectedPackage: expectedPackage,
  )..start();
  await showGsSheet<void>(context, _InstallSheet(job));
  await job.close();
}

enum InstallPhase { downloading, review, installing, done, failed }

class InstallState {
  final InstallPhase phase;

  /// Null while the total size is unknown.
  final double? progress;
  final String text;
  final ApkInfo? apk;
  final InstalledApp? installed;
  final InstallVerdict? verdict;

  /// A problem to show next to the buttons.
  final String? error;

  const InstallState(
    this.phase, {
    this.progress,
    this.text = '',
    this.apk,
    this.installed,
    this.verdict,
    this.error,
  });
}

/// Download, check and install of one APK. The sheet only shows its state.
class InstallJob {
  final GitHubService github;
  final String owner;
  final String repo;
  final String tag;
  final ReleaseAsset asset;

  /// The package a tracked app is known by; null for a first install.
  final String? expectedPackage;

  final InstallerChannel _channel;
  final TrackedApps _tracked;
  final InstallSettingsStore _settings;
  late final DownloadManager _manager =
      DownloadManager(apiHost: Uri.parse(github.apiBase).host);

  final state = ValueNotifier<InstallState>(
      const InstallState(InstallPhase.downloading, text: 'Starting…'));

  Directory? _folder;
  String? _path;
  bool _cancelled = false;
  bool _closed = false;

  InstallJob({
    required this.github,
    required this.owner,
    required this.repo,
    required this.tag,
    required this.asset,
    this.expectedPackage,
    InstallerChannel? channel,
    TrackedApps? tracked,
    InstallSettingsStore? settings,
  })  : _channel = channel ?? InstallerChannel(),
        _tracked = tracked ?? TrackedApps(),
        _settings = settings ?? InstallSettingsStore();

  String get _taskId => 'install-${asset.id}';

  void _set(InstallState s) {
    if (!_closed) state.value = s;
    if (s.phase == InstallPhase.downloading ||
        s.phase == InstallPhase.installing) {
      final pct = s.fraction == null ? null : (s.fraction! * 100).round();
      LiveUpdatesService.instance.showLiveAction(
        id: 9001,
        title: '$owner/$repo $tag',
        body: s.text,
        shortCriticalText:
            s.phase == InstallPhase.installing ? 'Installing' : '${pct ?? 0}%',
        progress: pct,
        max: pct == null ? null : 100,
      );
    } else if (s.phase == InstallPhase.done || s.phase == InstallPhase.failed) {
      LiveUpdatesService.instance.cancelLiveAction(9001);
    }
  }

  Future<void> start() async {
    try {
      final temp = await getTemporaryDirectory();
      final parent = Directory('${temp.path}/installs');
      await parent.create(recursive: true);
      _folder = await parent.createTemp('apk');
      if (_closed) {
        await _removeFile();
        return;
      }
      final name = asset.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
      final task = DownloadTask(
        id: _taskId,
        url: asset.downloadUrl,
        savePath: '${_folder!.path}/$name',
        expectedDigest: asset.digest,
      );
      await _manager.start(task, token: tokenOf(github), onUpdate: _onProgress);
      if (_cancelled || _closed) return;
      if (task.stage != DownloadStage.ready) {
        _fail(task.error ?? 'The download did not finish.');
        return;
      }
      _path = task.savePath;
      await _inspect();
    } catch (e, stack) {
      ErrorLog.add(e, stack);
      _fail('Something went wrong while downloading. Please retry.');
    }
  }

  void _onProgress(DownloadTask task) {
    if (task.stage == DownloadStage.verifying) {
      _set(const InstallState(InstallPhase.downloading,
          text: 'Verifying the download…'));
      return;
    }
    if (task.stage != DownloadStage.downloading) return;
    final known = task.progress > 0;
    final text = known
        ? 'Downloading ${(task.progress * 100).round()}%'
        : 'Downloading ${(task.received / 1048576).toStringAsFixed(1)} MB';
    _set(InstallState(InstallPhase.downloading,
        progress: known ? task.progress : null, text: text));
  }

  /// The safety check: what is this file, and how does it relate to what is
  /// already installed?
  Future<void> _inspect() async {
    _set(const InstallState(InstallPhase.downloading,
        text: 'Checking the app…'));
    final apk = await _channel.getApkInfo(_path!);
    if (apk == null || apk.packageName.isEmpty) {
      _fail('Android could not read this file. It may be damaged or not an '
          'app.');
      return;
    }
    final installed = await _channel.getInstalledApp(apk.packageName);
    _set(InstallState(
      InstallPhase.review,
      apk: apk,
      installed: installed,
      verdict: InstallCheck.evaluate(apk, installed,
          expectedPackage: expectedPackage),
    ));
  }

  void cancel() {
    _cancelled = true;
    _manager.cancel(_taskId);
  }

  Future<void> install() async {
    final path = _path;
    final review = state.value;
    final apk = review.apk;
    if (path == null || apk == null) return;
    _set(InstallState(InstallPhase.installing,
        text: 'Waiting for Android…',
        apk: apk,
        installed: review.installed,
        verdict: review.verdict));

    // Shizuku installs silently. Anything that goes wrong there falls back
    // to the normal Android installer, which always works.
    var viaShizuku = false;
    try {
      final settings = await _settings.load();
      if (settings.mode == InstallMode.shizuku &&
          await _channel.shizukuStatus() == ShizukuStatus.ready) {
        final res = await _channel.shizukuInstall(path,
            installer: settings.installerPackage);
        viaShizuku = res.success;
        if (!viaShizuku) {
          _set(InstallState(InstallPhase.installing,
              text: 'Shizuku did not work. Using the normal installer…',
              apk: apk,
              installed: review.installed,
              verdict: review.verdict));
        }
      }
    } catch (e, stack) {
      ErrorLog.add(e, stack);
    }

    InstallOutcome outcome;
    try {
      outcome = viaShizuku
          ? InstallOutcome.success
          : await _channel.installApk(path);
    } catch (e, stack) {
      ErrorLog.add(e, stack);
      _fail('Android could not start the install.');
      return;
    }

    String? retry;
    String? fatal;
    switch (outcome) {
      case InstallOutcome.success:
        try {
          await _tracked.track(TrackedApp(
            packageName: apk.packageName,
            owner: owner,
            repo: repo,
            tag: tag,
            label: apk.label,
          ));
        } catch (e, stack) {
          ErrorLog.add(e, stack);
        }
        _set(InstallState(InstallPhase.done,
            text: 'Installed', apk: apk, installed: review.installed));
        await _removeFile();
        return;
      case InstallOutcome.blocked:
        retry = 'Allow GitSwift to install apps, then tap Install again.';
        try {
          await _channel.openUnknownSourcesSettings();
        } catch (_) {}
      case InstallOutcome.cancelled:
        retry = 'Install cancelled.';
      case InstallOutcome.conflict:
        fatal = 'Android refused it: the app is signed with a different key '
            'than the installed one. Uninstall the current app first (this '
            'deletes its data), then install again.';
      case InstallOutcome.storage:
        fatal = 'Not enough free storage to install this app.';
      case InstallOutcome.incompatible:
        fatal = 'This app is not compatible with this phone.';
    }

    if (fatal != null) {
      _set(InstallState(InstallPhase.failed,
          error: fatal, apk: apk, installed: review.installed));
      return;
    }
    // Retryable: back to the review with the message.
    _set(InstallState(InstallPhase.review,
        apk: apk,
        installed: review.installed,
        verdict: review.verdict,
        error: retry));
  }

  void _fail(String message) =>
      _set(InstallState(InstallPhase.failed, error: message));

  Future<void> _removeFile() async {
    try {
      await _folder?.delete(recursive: true);
    } catch (_) {}
    _folder = null;
  }

  /// The sheet was closed. A download in progress stops; the file goes.
  Future<void> close() async {
    if (_closed) return;
    final phase = state.value.phase;
    if (phase == InstallPhase.downloading) cancel();
    // While Android is installing, it still reads the file.
    if (phase != InstallPhase.installing) {
      await _removeFile();
      LiveUpdatesService.instance.cancelLiveAction(9001);
    }
    _closed = true;
  }
}

class _InstallSheet extends StatelessWidget {
  final InstallJob job;
  const _InstallSheet(this.job);

  static String _size(int bytes) => bytes >= 1048576
      ? '${(bytes / 1048576).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).toStringAsFixed(0)} KB';

  /// `ab:cd:ef:01:23:45:67:89` from the first eight bytes of the hash.
  static String _shortKey(String hex) {
    final head = hex.length > 16 ? hex.substring(0, 16) : hex;
    return [
      for (var i = 0; i + 1 < head.length; i += 2) head.substring(i, i + 2)
    ].join(':');
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return ValueListenableBuilder<InstallState>(
      valueListenable: job.state,
      builder: (context, s, _) {
        final apk = s.apk;
        final title = switch (s.phase) {
          InstallPhase.downloading => 'Downloading',
          InstallPhase.review => 'Ready to install',
          InstallPhase.installing => 'Installing',
          InstallPhase.done => 'Installed',
          InstallPhase.failed => 'Could not install',
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: g.heading),
            const SizedBox(height: 4),
            Text(
                '${job.owner}/${job.repo} · ${job.tag} · ${_size(job.asset.size)}',
                style: g.caption),
            const SizedBox(height: 2),
            Text(job.asset.name, style: g.caption),
            const SizedBox(height: Gs.m),
            if (s.phase == InstallPhase.downloading) ...[
              GsGridProgress(value: s.progress),
              const SizedBox(height: Gs.s),
              Text(s.text, style: g.caption),
              const SizedBox(height: Gs.l),
              GsButton('Cancel download', primary: false, onTap: () {
                job.cancel();
                Navigator.pop(context);
              }),
            ],
            if (apk != null &&
                (s.phase == InstallPhase.review ||
                    s.phase == InstallPhase.installing)) ...[
              _CheckCard(apk: apk, s: s, shortKey: _shortKey),
              if (s.verdict?.hasWarning ?? false) ...[
                const SizedBox(height: Gs.s),
                _Warnings(s.verdict!.warnings),
              ],
              if (s.error != null) ...[
                const SizedBox(height: Gs.s),
                Text(s.error!, style: g.body.copyWith(color: Gs.danger)),
              ],
              const SizedBox(height: Gs.l),
              if (s.phase == InstallPhase.installing)
                Row(children: [
                  const GsSpinner(),
                  const SizedBox(width: Gs.s),
                  Text(s.text, style: g.caption),
                ])
              else ...[
                GsButton(
                  s.verdict?.signatureMismatch ?? false
                      ? 'Try anyway'
                      : switch (s.verdict?.kind) {
                          InstallKind.update => 'Update',
                          InstallKind.reinstall => 'Reinstall',
                          _ => 'Install',
                        },
                  onTap: job.install,
                ),
                const SizedBox(height: Gs.s),
                GsButton('Cancel',
                    primary: false, onTap: () => Navigator.pop(context)),
              ],
            ],
            if (s.phase == InstallPhase.done) ...[
              Text('${apk?.label.isNotEmpty == true ? apk!.label : 'The app'} '
                  'is installed. GitSwift will look for updates in the Apps '
                  'screen.',
                  style: g.body),
              const SizedBox(height: Gs.l),
              GsButton('Done', onTap: () => Navigator.pop(context)),
            ],
            if (s.phase == InstallPhase.failed) ...[
              Text(s.error ?? 'Something went wrong.',
                  style: g.body.copyWith(color: Gs.danger)),
              const SizedBox(height: Gs.l),
              GsButton('Close', onTap: () => Navigator.pop(context)),
            ],
          ],
        );
      },
    );
  }
}

class _CheckCard extends StatelessWidget {
  final ApkInfo apk;
  final InstallState s;
  final String Function(String) shortKey;
  const _CheckCard({required this.apk, required this.s, required this.shortKey});

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final installed = s.installed;
    final v = s.verdict;

    final version = installed == null
        ? apk.versionName
        : '${installed.versionName} → ${apk.versionName}';
    final String key;
    final Color keyColor;
    if (apk.fingerprint == null || apk.fingerprint!.isEmpty) {
      key = 'None';
      keyColor = Gs.danger;
    } else if (installed == null || installed.fingerprint == null) {
      key = 'New app · ${shortKey(apk.fingerprint!)}';
      keyColor = g.text;
    } else if (v?.signatureMismatch ?? false) {
      key = 'Different from the installed app';
      keyColor = Gs.danger;
    } else {
      key = 'Same as the installed app';
      keyColor = Gs.success;
    }

    Widget line(String label, String value, {Color? color, bool mono = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 92, child: Text(label, style: g.caption)),
              Expanded(
                child: Text(value,
                    style: (mono ? g.code : g.body)
                        .copyWith(color: color ?? g.text)),
              ),
            ],
          ),
        );

    return GsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (apk.label.isNotEmpty) line('App', apk.label),
          line('Package', apk.packageName, mono: true),
          line('Version', version),
          line('Signing key', key, color: keyColor),
        ],
      ),
    );
  }
}

class _Warnings extends StatelessWidget {
  final List<String> warnings;
  const _Warnings(this.warnings);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Gs.m),
        decoration: BoxDecoration(
          color: Gs.danger.withOpacity(0.12),
          borderRadius: BorderRadius.circular(Gs.radius),
          border: Border.all(color: Gs.danger.withOpacity(0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final w in warnings)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(w,
                    style: Gs.of(context).body.copyWith(color: Gs.danger)),
              ),
          ],
        ),
      );
}
