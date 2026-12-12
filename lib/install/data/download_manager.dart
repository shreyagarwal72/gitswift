import 'package:dio/dio.dart';

enum DownloadStage {
  queued,
  downloading,
  verifying,
  ready,
  installing,
  done,
  failed,
}

class DownloadTask {
  final String id;
  final String url;
  final String savePath;
  final String? expectedDigest;
  DownloadStage stage;
  double progress;
  String? error;
  CancelToken? cancelToken;

  DownloadTask({
    required this.id,
    required this.url,
    required this.savePath,
    this.expectedDigest,
    this.stage = DownloadStage.queued,
    this.progress = 0,
    this.error,
  });
}

class DownloadManager {
  static const allowedHosts = {
    'github.com',
    'objects.githubusercontent.com',
    'api.github.com',
  };

  final Dio _dio = Dio(BaseOptions(followRedirects: false));
  final Map<String, DownloadTask> tasks = {};

  bool isAllowedHost(Uri uri) => allowedHosts.contains(uri.host);

  Future<void> start(
    DownloadTask task, {
    String? token,
    void Function(DownloadTask)? onUpdate,
  }) async {
    final uri = Uri.tryParse(task.url);
    if (uri == null || !isAllowedHost(uri)) {
      task.stage = DownloadStage.failed;
      task.error = 'Blocked untrusted download host.';
      onUpdate?.call(task);
      return;
    }

    tasks[task.id] = task;
    task.stage = DownloadStage.downloading;
    task.cancelToken = CancelToken();
    onUpdate?.call(task);

    try {
      await _dio.download(
        task.url,
        task.savePath,
        cancelToken: task.cancelToken,
        options: Options(
          headers: {
            if (token != null && token.isNotEmpty && uri.host == 'api.github.com')
              'Authorization': 'Bearer $token',
          },
        ),
        onReceiveProgress: (received, total) {
          if (total > 0) {
            task.progress = received / total;
            onUpdate?.call(task);
          }
        },
      );
      task.stage = DownloadStage.ready;
      onUpdate?.call(task);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        task.stage = DownloadStage.queued;
      } else {
        task.stage = DownloadStage.failed;
        task.error = 'Download failed. Please retry.';
      }
      onUpdate?.call(task);
    }
  }

  void cancel(String id) {
    tasks[id]?.cancelToken?.cancel();
  }
}
