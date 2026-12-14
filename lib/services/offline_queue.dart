import 'device_prefs.dart';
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

  /// Changes GitHub refused for good since the person last looked.
  int rejected = 0;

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

  /// Older versions recorded only the login; give those the full account id.
  Future<void> adopt(String login, String account) async {
    var changed = false;
    for (var i = 0; i < _pending.length; i++) {
      final a = _pending[i];
      if (a.account?.toLowerCase() != login.toLowerCase()) continue;
      _pending[i] = QueuedAction(
        id: a.id,
        type: a.type,
        payload: a.payload,
        account: account,
        createdAt: a.createdAt,
      );
      changed = true;
    }
    if (changed) await _save();
  }

  /// Sends queued actions of [account] in order.
  /// Stops at the first offline error (the rest stays queued), drops an
  /// action GitHub permanently rejects, and returns how many were sent.
  Future<int> flush(
    Future<void> Function(QueuedAction action) executor, {
    String? account,
    bool Function()? stop,
  }) async {
    var synced = 0;
    for (final action in List.of(_pending)) {
      if (stop?.call() ?? false) break;
      if (action.account != account) continue;
      try {
        await executor(action);
        synced++;
        _pending.remove(action);
      } catch (e) {
        if (isOfflineError(e)) break;
        final response = e is DioException ? e.response : null;
        final code = response?.statusCode;
        // Rate limits and an expired login pass; keep everything for later.
        if (code == 401 || code == 429 || _isRateLimit(response)) break;
        final retryable = code == 408 || (code ?? 0) >= 500;
        if (!retryable) {
          _pending.remove(action);
          rejected++;
        }
      }
    }
    await _save();
    return synced;
  }

  static bool _isRateLimit(Response? r) =>
      r != null &&
      r.statusCode == 403 &&
      (r.headers.value('x-ratelimit-remaining') == '0' ||
          r.headers.value('retry-after') != null ||
          '${r.data}'.toLowerCase().contains('rate limit'));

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

  int get rejectedCount => queue.rejected;

  void dismissRejected() {
    queue.rejected = 0;
    notifyListeners();
  }

  Future<void>? _loading;

  /// Read once: reloading during a replay could send an action twice.
  Future<void> _load() => _loading ??= queue.load();

  Future<void> attach(GitHubService github, String? account,
      {String? login}) async {
    _github = github;
    _account = account;
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    await _load();
    if (account != null && login != null) await queue.adopt(login, account);
    notifyListeners();
    _arm();
    unawaited(flush());
  }

  /// Drops the pending writes of a removed account.
  Future<void> forget(String account) async {
    await _load();
    await queue.clearFor(account);
    await _loadDrafts();
    _drafts.removeWhere((k, _) => k.startsWith('$account:'));
    await _saveDrafts();
    notifyListeners();
  }

  /// Signed out or switching: stop replaying.
  Future<void> detach() async {
    _github = null;
    _account = null;
    _timer?.cancel();
    _timer = null;
    notifyListeners();
  }

  /// Returns true when [online] ran, false when the write was queued.
  /// Any error that is not "offline" is rethrown for the caller to show.
  Future<bool> perform(String type, Map<String, dynamic> payload,
      Future<void> Function() online) async {
    // Taken before the request: the account may change while it runs.
    final account = _account;
    try {
      await online();
      return true;
    } catch (e) {
      if (!isOfflineError(e) || _github == null) rethrow;
      await queue.enqueue(type, payload, account: account);
      notifyListeners();
      _arm();
      return false;
    }
  }

  Future<void> _execute(GitHubService gh, QueuedAction a) async {
    final p = a.payload;
    switch (a.type) {
      case 'star':
        final owner = p['owner'] as String, repo = p['repo'] as String;
        if (p['star'] == true) {
          await gh.starRepo(owner, repo);
          successBuzz();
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
            (p['number'] as num).toInt(), p['body'] as String);
        break;
      case 'state':
        await gh.updateIssue(
            p['owner'] as String, p['repo'] as String, (p['number'] as num).toInt(),
            state: p['state'] as String);
        break;
      case 'labels':
        await gh.updateIssue(
            p['owner'] as String, p['repo'] as String, (p['number'] as num).toInt(),
            labels: List<String>.from(p['labels'] as List));
        break;
    }
  }

  Future<int> flush() async {
    final gh = _github;
    if (_flushing || gh == null) return 0;
    _flushing = true;
    try {
      // Bound to one client, so a switch cannot send this with another token.
      final sent = await queue.flush((a) => _execute(gh, a),
          account: _account, stop: () => !identical(_github, gh));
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

  static const _draftsKey = 'gitswift_drafts';
  static const _draftStorage = FlutterSecureStorage();
  final Map<String, String> _drafts = {};
  Future<void>? _draftsLoading;

  Future<void> _loadDrafts() => _draftsLoading ??= () async {
        try {
          final raw = await _draftStorage.read(key: _draftsKey);
          if (raw == null || raw.isEmpty) return;
          for (final e in (jsonDecode(raw) as Map).entries) {
            _drafts.putIfAbsent('${e.key}', () => '${e.value}');
          }
        } catch (_) {
          // Drafts are a convenience; never block the editor.
        }
      }();

  Future<void> _saveDrafts() async {
    try {
      await _draftStorage.write(key: _draftsKey, value: jsonEncode(_drafts));
    } catch (_) {}
  }

  Future<String?> readDraft(String key) async {
    final k = '$_account:$key';
    await _loadDrafts();
    return _drafts[k];
  }

  Future<void> writeDraft(String key, String text) async {
    // Taken before waiting: the account may change meanwhile.
    final k = '$_account:$key';
    await _loadDrafts();
    if (text.isEmpty) {
      _drafts.remove(k);
    } else {
      _drafts[k] = text;
    }
    await _saveDrafts();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && pendingCount > 0) {
      unawaited(flush());
    }
  }
}
