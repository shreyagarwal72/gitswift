import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import '../ui/motion.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import '../install/data/download_manager.dart';
import '../services/downloads.dart';
import '../services/error_log.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/tokens.dart';

/// Downloads [request] with progress in a sheet and a notification, then asks
/// where to save it. Closing the sheet leaves the download running.
Future<void> startDownload(
    BuildContext context, GitHubService github, DownloadRequest request) {
  final job = _Job(github, request)..run();
  return showGsSheet<void>(context, _DownloadSheet(job),
      title: request.fileName);
}

class _State {
  final String text;

  /// Null while the total size is unknown.
  final double? progress;
  final bool running;
  const _State(this.text, {this.progress, this.running = true});
}

class _Job {
  static int _next = 100;

  final GitHubService github;
  final DownloadRequest request;
  final state = ValueNotifier(const _State('Starting…'));
  final int _id = _next++;
  late final DownloadManager _manager =
      DownloadManager(apiHost: Uri.parse(github.apiBase).host);
  final _clock = Stopwatch()..start();
  int _notifiedAt = -1000;

  _Job(this.github, this.request);

  void cancel() => _manager.cancel('$_id');

  Future<void> run() async {
    Directory? folder;
    try {
      await _askPermission();
      final temp = await getTemporaryDirectory();
      folder = await temp.createTemp('download');
      final task =
          request.task('$_id', '${folder.path}/${request.fileName}');
      await _manager.start(task,
          token: tokenOf(github), onUpdate: _onUpdate);
      if (task.stage != DownloadStage.ready) {
        final failed = task.stage == DownloadStage.failed;
        await _finish(failed ? task.error! : 'Download cancelled',
            notify: failed);
        return;
      }
      final saved = await FilePicker.saveFile(
        fileName: request.fileName,
        bytes: await File(task.savePath).readAsBytes(),
      );
      await _finish(saved == null ? 'Not saved' : 'Download saved',
          notify: saved != null);
    } catch (e, stack) {
      ErrorLog.add(e, stack);
      await _finish('Download failed. Please retry.', notify: true);
    } finally {
      try {
        await folder?.delete(recursive: true);
      } catch (_) {}
    }
  }

  void _onUpdate(DownloadTask task) {
    if (task.stage != DownloadStage.downloading) return;
    final known = task.progress > 0;
    final text = known
        ? 'Downloading ${(task.progress * 100).round()}%'
        : 'Downloading ${(task.received / 1048576).toStringAsFixed(1)} MB';
    state.value = _State(text, progress: known ? task.progress : null);
    // Android drops notifications that are updated too often.
    if (_clock.elapsedMilliseconds - _notifiedAt < 700) return;
    _notifiedAt = _clock.elapsedMilliseconds;
    _notify(text, progress: known ? (task.progress * 100).round() : null,
        ongoing: true);
  }

  Future<void> _finish(String text, {required bool notify}) async {
    state.value = _State(text, progress: 1, running: false);
    try {
      await FlutterLocalNotificationsPlugin().cancel(id: _id);
    } catch (_) {}
    if (notify) await _notify(text);
  }

  /// Notifications are a nicety: a refusal must not stop the download.
  Future<void> _askPermission() async {
    try {
      await FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  Future<void> _notify(String text,
      {int? progress, bool ongoing = false}) async {
    try {
      // The plugin is a singleton, initialised at start-up by AlertsService.
      await FlutterLocalNotificationsPlugin().show(
        id: _id,
        title: request.fileName,
        body: text,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'downloads',
            'Downloads',
            importance: Importance.low,
            priority: Priority.low,
            onlyAlertOnce: true,
            ongoing: ongoing,
            showProgress: ongoing,
            indeterminate: ongoing && progress == null,
            maxProgress: 100,
            progress: progress ?? 0,
          ),
        ),
      );
    } catch (_) {}
  }
}

class _DownloadSheet extends StatelessWidget {
  final _Job job;
  const _DownloadSheet(this.job);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<_State>(
        valueListenable: job.state,
        builder: (context, s, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GsGridProgress(value: s.progress),
            const SizedBox(height: Gs.s),
            Text(s.text, style: Gs.of(context).caption),
            const SizedBox(height: Gs.m),
            GsButton(s.running ? 'Cancel download' : 'Close',
                primary: false,
                onTap: () {
                  if (s.running) job.cancel();
                  Navigator.pop(context);
                }),
          ],
        ),
      );
}
