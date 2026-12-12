import 'dart:io';
import 'package:crypto/crypto.dart';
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

  /// "sha256:<hex>" as GitHub reports it for a release asset, if known.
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
  /// Hosts a GitHub release download may legitimately pass through.
  static const allowedHosts = {
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
    'api.github.com',
  };

  /// Hosts that serve the file itself (no further redirect expected).
  static const _storageHosts = {
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  static const _maxHops = 5;

  final Dio _dio = Dio(BaseOptions(
    followRedirects: false,
    connectTimeout: const Duration(seconds: 15),
  ));
  final Map<String, DownloadTask> tasks = {};

  bool isAllowedHost(Uri uri) =>
      uri.scheme == 'https' && allowedHosts.contains(uri.host);

  /// Follows redirects by hand so every hop is checked against the allow
  /// list and the token is only ever sent to api.github.com.
  Future<String?> _resolve(String url, String? token, CancelToken cancel) async {
    var current = url;
    for (var hop = 0; hop < _maxHops; hop++) {
      final uri = Uri.tryParse(current);
      if (uri == null || !isAllowedHost(uri)) return null;
      if (_storageHosts.contains(uri.host)) return current;
      final res = await _dio.head(
        current,
        cancelToken: cancel,
        options: Options(
          validateStatus: (c) => c != null && c < 400,
          headers: {
            if (token != null && token.isNotEmpty && uri.host == 'api.github.com')
              'Authorization': 'Bearer $token',
          },
        ),
      );
      final code = res.statusCode ?? 0;
      final location = res.headers.value('location');
      if (code >= 300 && code < 400 && location != null) {
        current = uri.resolve(location).toString();
        continue;
      }
      return current;
    }
    return null;
  }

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
    task.progress = 0;
    task.error = null;
    final cancel = task.cancelToken = CancelToken();
    onUpdate?.call(task);

    try {
      final finalUrl = await _resolve(task.url, token, cancel);
      if (finalUrl == null) {
        task.stage = DownloadStage.failed;
        task.error = 'Blocked untrusted download host.';
        onUpdate?.call(task);
        return;
      }
      await _dio.download(
        finalUrl,
        task.savePath,
        cancelToken: cancel,
        options: Options(
          headers: {
            if (token != null &&
                token.isNotEmpty &&
                Uri.parse(finalUrl).host == 'api.github.com')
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

      final expected = task.expectedDigest;
      if (expected != null && expected.startsWith('sha256:')) {
        task.stage = DownloadStage.verifying;
        onUpdate?.call(task);
        final actual = await sha256OfFile(task.savePath);
        if (actual != expected.substring(7).toLowerCase()) {
          try {
            await File(task.savePath).delete();
          } catch (_) {}
          task.stage = DownloadStage.failed;
          task.error = 'The download is corrupted (checksum mismatch).';
          onUpdate?.call(task);
          return;
        }
      }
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

  static Future<String> sha256OfFile(String path) async =>
      (await sha256.bind(File(path).openRead()).first).toString();

  void cancel(String id) {
    tasks[id]?.cancelToken?.cancel();
  }
}
