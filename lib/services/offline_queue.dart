import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'github_service.dart';
import 'net_util.dart';

/// A write that could not be sent yet (star, comment).
class QueuedAction {
  final String id;
  final String type; // 'star', 'comment', 'state', 'labels'
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  /// Login of the account that made it. Never replayed under another one.
  final String? account;

  QueuedAction({
    required this.id,
    required this.type,
    required this.payload,
    this.account,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'payload': payload,
        'account': account,
        'at': createdAt.toIso8601String(),
      };

  factory QueuedAction.fromJson(Map<String, dynamic> j) => QueuedAction(
        id: j['id'].toString(),
        type: j['type'].toString(),
        payload: Map<String, dynamic>.from(j['payload'] as Map),
        account: j['account'] as String?,
        createdAt: DateTime.tryParse('${j['at']}'),
      );
}

/// Ordered list of pending writes, kept on the device so they survive a
/// restart while offline.
class OfflineQueue {
  static const _key = 'gitswift_offline_queue';
  static const _storage = FlutterSecureStorage();

  final List<QueuedAction> _pending = [];

  List<QueuedAction> get pending => List.unmodifiable(_pending);
  int get count => _pending.length;

  int countFor(String? account) =>
      _pending.where((a) => a.account == account).length;

  Future<void> load() async {
    try {
      final raw = await _storage.read(key: _key);
      _pending.clear();
      if (raw == null || raw.isEmpty) return;
      for (final e in jsonDecode(raw) as List) {
        _pending.add(QueuedAction.fromJson(Map<String, dynamic>.from(e)));
      }
    } catch (_) {
      _pending.clear();
    }
  }

  Future<void> _save() async {
    try {
      await _storage.write(
          key: _key, value: jsonEncode(_pending.map((a) => a.toJson()).toList()));
    } catch (_) {}
  }

  Future<void> enqueue(String type, Map<String, dynamic> payload,
      {String? account}) async {
    // A later star, state or label change replaces the earlier one for the
    // same target. Comments are all kept.
    if (type != 'comment' && type != 'issue') {
      _pending.removeWhere((a) =>
          a.type == type &&
          a.account == account &&
          a.payload['owner'] == payload['owner'] &&
          a.payload['repo'] == payload['repo'] &&
          a.payload['number'] == payload['number']);
    }
    _pending.add(QueuedAction(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: type,
      payload: payload,
      account: account,
    ));
    await _save();
  }

  /// Sends queued actions of [account] in order.
  /// Stops at the first offline error (the rest stays queued), drops an
  /// action GitHub permanently rejects, and returns how many were sent.
  Future<int> flush(
    Future<void> Function(QueuedAction action) executor, {
    String? account,
  }) async {
    var synced = 0;
    for (final action in List.of(_pending)) {
      if (action.account != account) continue;
      try {
        await executor(action);
        synced++;
        _pending.remove(action);
      } catch (e) {
        if (isOfflineError(e)) break;
        final code = e is DioException ? e.response?.statusCode : null;
        final retryable = code == 408 || code == 429 || (code ?? 0) >= 500;
        if (!retryable) _pending.remove(action);
      }
    }
    await _save();
    return synced;
  }

  Future<void> clear() async {
    _pending.clear();
    await _save();
  }

  Future<void> clearFor(String? account) async {
    _pending.removeWhere((a) => a.account == account);
    await _save();
  }
}

/// Runs writes now when online, queues them when offline, and replays the
/// queue when the app resumes or on a timer while anything is pending.
class OfflineSync extends ChangeNotifier with WidgetsBindingObserver {
  OfflineSync._();
  static final OfflineSync instance = OfflineSync._();

  final OfflineQueue queue = OfflineQueue();
  GitHubService? _github;
  String? _account;
  Timer? _timer;
  bool _flushing = false;
  bool _observing = false;

  /// Bumped after a replay sent something, so screens can refresh.
  int syncedTotal = 0;

  int get pendingCount => queue.countFor(_account);

  Future<void> attach(GitHubService github, String? account) async {
    _github = github;
    _account = account;
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    await queue.load();
    notifyListeners();
    _arm();
    unawaited(flush());
  }

  /// Signed out: stop replaying and forget that account's pending writes.
  Future<void> detach({bool forgetPending = false}) async {
    final account = _account;
    _github = null;
    _account = null;
    _timer?.cancel();
    _timer = null;
    if (forgetPending) await queue.clearFor(account);
    notifyListeners();
  }

  /// Returns true when [online] ran, false when the write was queued.
  /// Any error that is not "offline" is rethrown for the caller to show.
  Future<bool> perform(String type, Map<String, dynamic> payload,
      Future<void> Function() online) async {
    try {
      await online();
      return true;
    } catch (e) {
      if (!isOfflineError(e) || _github == null) rethrow;
      await queue.enqueue(type, payload, account: _account);
      notifyListeners();
      _arm();
      return false;
    }
  }

  Future<void> _execute(QueuedAction a) async {
    final gh = _github!;
    final p = a.payload;
    switch (a.type) {
      case 'star':
        final owner = p['owner'] as String, repo = p['repo'] as String;
        if (p['star'] == true) {
          await gh.starRepo(owner, repo);
        } else {
          await gh.unstarRepo(owner, repo);
        }
        break;
      case 'issue':
        await gh.createIssue(p['owner'] as String, p['repo'] as String,
            p['title'] as String, p['body'] as String);
        break;
      case 'comment':
        await gh.addIssueComment(p['owner'] as String, p['repo'] as String,
            p['number'] as int, p['body'] as String);
        break;
      case 'state':
        await gh.updateIssue(
            p['owner'] as String, p['repo'] as String, p['number'] as int,
            state: p['state'] as String);
        break;
      case 'labels':
        await gh.updateIssue(
            p['owner'] as String, p['repo'] as String, p['number'] as int,
            labels: List<String>.from(p['labels'] as List));
        break;
    }
  }

  Future<int> flush() async {
    if (_flushing || _github == null) return 0;
    _flushing = true;
    try {
      final sent = await queue.flush(_execute, account: _account);
      if (sent > 0) syncedTotal += sent;
      if (sent > 0 || pendingCount == 0) notifyListeners();
      if (pendingCount == 0) {
        _timer?.cancel();
        _timer = null;
      }
      return sent;
    } finally {
      _flushing = false;
    }
  }

  void _arm() {
    if (_timer != null || pendingCount == 0) return;
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => flush());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && pendingCount > 0) {
      unawaited(flush());
    }
  }
}
