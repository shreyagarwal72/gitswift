import 'dart:convert';
import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:path_provider/path_provider.dart';
import 'app_lock_service.dart';
import 'error_log.dart';
import 'github_more.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';
import 'auth_service.dart';
import 'github_service.dart';
import '../utils/github_link.dart';
import '../install/data/tracked_apps.dart';
import '../install/domain/version_math.dart';

const _enabledKey = 'gitswift_alerts';
const _seenKey = 'gitswift_alerts_seen';
const _runsKey = 'gitswift_alerts_runs';
const _runsSeenKey = 'gitswift_alerts_runs_seen';
const _task = 'gitswift_check_notifications';
const _storage = FlutterSecureStorage();

/// What a notification carries: its thread id and the page it opens.
String alertPayload(Map<String, dynamic> n, {String? account}) =>
    jsonEncode({
      'id': n['id'].toString(),
      'url': notificationWebUrl(n),
      if (account != null) 'account': account,
    });

/// The account a notification belongs to, if it says.
String? alertAccount(String? payload) {
  try {
    final data = jsonDecode(payload ?? '');
    return data is Map ? data['account']?.toString() : null;
  } catch (_) {
    return null;
  }
}

/// Reads [alertPayload]. A plain thread id, from older notifications, has no url.
({String? thread, String? url}) readAlertPayload(String? payload) {
  if (payload == null || payload.isEmpty) return (thread: null, url: null);
  try {
    final data = jsonDecode(payload);
    if (data is Map) {
      return (
        thread: data['id']?.toString(),
        url: data['url']?.toString(),
      );
    }
  } catch (_) {
    // Not JSON: an older payload holding only the thread id.
  }
  return (thread: payload, url: null);
}

/// "Mark as done" and "Mute" buttons; runs even when the app is closed.
@pragma('vm:entry-point')
void alertAction(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final data = readAlertPayload(response.payload);
  final thread = data.thread;
  try {
    final auth = AuthService();
    // A button on another account's notification acts as that account.
    final owner = alertAccount(response.payload);
    var account = await auth.activeAccount();
    if (owner != null) {
      final matches = (await auth.getAccounts()).where((a) => a.matches(owner));
      // Removed since: never act as somebody else.
      if (matches.isEmpty) return;
      account = matches.first;
    }
    if (account == null) return;
    final github =
        GitHubService(token: account.token, apiBase: account.apiBase);
    final action = response.actionId;
    if (action == 'done' && thread != null) {
      await github.markThreadDone(thread);
    }
    if (action == 'mute' && thread != null) await github.muteThread(thread);
    final url = Uri.tryParse(data.url ?? '');
    if (url == null) return;
    final target = parseGithubUrl(url, extraHosts: {url.host});
    if (target == null) return;
    final o = target.owner, r = target.repo, n = target.number;
    if (action == 'rerun' && target.kind == GhKind.run) {
      await github.rerunFailedJobs(o, r, int.parse(target.id!));
    }
    if (n == null) return;
    final reply = response.input?.trim() ?? '';
    if (action == 'reply' && reply.isNotEmpty) {
      await github.addIssueComment(o, r, n, reply);
    }
  } catch (e, stack) {
    ErrorLog.add(e, stack);
    try {
      await (await _plugin()).show(
      id: 2,
      title: 'GitSwift could not do that',
      body: 'Open the app and try again.',
      notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('failed', 'Failed actions'),
        ),
      );
    } catch (_) {}
  }
}

const _widgetNames = ['gs_widget', 'gs_widget_reviews', 'gs_widget_ci'];

Future<File> _widgetFile(String name) async =>
    File('${(await getApplicationSupportDirectory()).path}/$name.txt');

Future<void> _writeWidget(String name, List<String> lines,
    Future<bool> Function()? stillCurrent) async {
  // A slow answer must not land on another account's widget.
  if (stillCurrent != null && !await stillCurrent()) return;
  await (await _widgetFile(name)).writeAsString(lines.join('\n'));
}

/// Saves what the three home screen widgets show: unread notifications,
/// pull requests to review and CI of the first pinned repository.
Future<void> updateWidgetData(GitHubService github,
    {List<Map<String, dynamic>>? notifications,
    Future<bool> Function()? stillCurrent}) async {
  try {
    final items = notifications ?? await github.getNotifications(refresh: true);
    final unread = items.where((n) => n['unread'] != false).length;
    await _writeWidget('gs_widget',
        [items.length >= 30 ? '30+ unread' : '$unread unread'], stillCurrent);
  } catch (_) {
    // The widget keeps its last value.
  }
  try {
    final count = (await github.getReviewRequests()).length;
    await _writeWidget('gs_widget_reviews', ['$count to review'], stillCurrent);
  } catch (_) {}
  try {
    // Repo names stay off the home screen when the app is locked.
    if (await AppLockService.isEnabled()) {
      await _writeWidget('gs_widget_ci', ['CI hidden (app lock)'], stillCurrent);
      return;
    }
    final data = await github.getPinnedAndContributions();
    final pinned = data['pinnedItems']['nodes'] as List;
    if (pinned.isEmpty) {
      await _writeWidget('gs_widget_ci', ['Pin a repository'], stillCurrent);
      return;
    }
    final full = pinned.first['nameWithOwner'].toString();
    final parts = full.split('/');
    final runs = await github.getWorkflowRuns(parts[0], parts[1]);
    final state = runs.isEmpty
        ? 'no runs'
        : '${runs.first['conclusion'] ?? runs.first['status']}';
    await _writeWidget('gs_widget_ci', ['CI: $state', full], stillCurrent);
  } catch (_) {}
}

Future<void> clearWidgetData() async {
  try {
    for (final name in _widgetNames) {
      final file = await _widgetFile(name);
      if (await file.exists()) await file.delete();
    }
  } catch (_) {}
}

const _widgetTask = 'gitswift_update_widgets';

/// Refreshes the widgets every 30 minutes, with or without alerts.
Future<void> scheduleWidgetUpdates() async {
  try {
    await Workmanager().initialize(alertsDispatcher);
    await Workmanager().registerPeriodicTask(
      _widgetTask,
      _widgetTask,
      frequency: const Duration(minutes: 30),
      constraints: Constraints(networkType: NetworkType.connected),
    );
  } catch (e, stack) {
    ErrorLog.add(e, stack);
  }
}

/// Once a week: releases published in the last 7 days by starred repos.
Future<void> _weeklyDigest(GitHubService github, AuthAccount account,
    FlutterLocalNotificationsPlugin plugin) async {
  const shared = 'gitswift_digest_at';
  final key = '${shared}_${account.label}';
  final now = DateTime.now();
  final last = DateTime.tryParse(await _storage.read(key: key) ??
      await _storage.read(key: shared) ??
      '');
  if (last != null && now.difference(last).inDays < 7) return;
  // Recorded first, so a failing run cannot burn the rate limit every time.
  await _storage.write(key: key, value: now.toIso8601String());
  final lines = <String>[];
  for (final repo in await github.getStarred()) {
    final release = await github.getLatestRelease(
        repo['owner']['login'].toString(), repo['name'].toString());
    final at = DateTime.tryParse('${release?['published_at']}');
    if (at != null && now.difference(at).inDays < 7) {
      lines.add('${repo['full_name']} ${release!['tag_name']}');
    }
  }
  if (lines.isEmpty) return;
  await plugin.show(
      id: 1,
      title: 'This week in your starred repos',
      body: '${lines.length} new releases',
      notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails('digest', 'Weekly release digest',
          styleInformation: BigTextStyleInformation(lines.join('\n'))),
    ),
  );
}

/// Every six hours: newer releases of apps installed through GitSwift. Each
/// release is announced once.
Future<void> _appUpdates(GitHubService github, AuthAccount account,
    FlutterLocalNotificationsPlugin plugin) async {
  const checkedKey = 'gitswift_app_updates_at';
  final now = DateTime.now();
  final last = DateTime.tryParse(await _storage.read(key: checkedKey) ?? '');
  if (last != null && now.difference(last).inHours < 6) return;
  // Recorded first, so a failing run cannot burn the rate limit every time.
  await _storage.write(key: checkedKey, value: now.toIso8601String());
  for (final app in await TrackedApps().load()) {
    final release = await github.fetchLatestRelease(app.owner, app.repo);
    final tag = release?['tag_name']?.toString() ?? '';
    if (tag.isEmpty || !VersionMath.isUpdate(app.tag, tag)) continue;
    final toldKey = 'gitswift_app_update_${app.packageName}';
    if (await _storage.read(key: toldKey) == tag) continue;
    final name = app.label.isEmpty ? app.repo : app.label;
    await plugin.show(
      id: toldKey.hashCode & 0x7fffffff,
      title: 'Update available: $name',
      body: '${app.tag} → $tag',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('app_updates', 'App updates'),
      ),
      payload: jsonEncode({
        'url': 'https://github.com/${app.fullName}/releases/tag/'
            '${Uri.encodeComponent(tag)}',
        'account': account.id,
      }),
    );
    await _storage.write(key: toldKey, value: tag);
  }
}

/// Runs in a background isolate. Android decides the exact timing, never more
/// often than every 15 minutes.
@pragma('vm:entry-point')
void alertsDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      final auth = AuthService();
      final account = await auth.activeAccount();
      if (account == null) return true;
      final github =
          GitHubService(token: account.token, apiBase: account.apiBase);
      Future<bool> stillActive() async =>
          (await auth.activeAccount())?.id == account.id;
      if (task == _widgetTask) {
        await updateWidgetData(github, stillCurrent: stillActive);
        return true;
      }
      final plugin = await _plugin();
      // Every signed-in account is checked, each with its own token.
      for (final a in await auth.getAccounts()) {
        try {
          final gh = GitHubService(token: a.token, apiBase: a.apiBase);
          await _checkAccount(gh, a, plugin);
          await _failedRuns(gh, a, plugin);
        } catch (e, stack) {
          ErrorLog.add(e, stack);
        }
      }
      await updateWidgetData(github, stillCurrent: stillActive);
      try {
        await _appUpdates(github, account, plugin);
      } catch (e, stack) {
        ErrorLog.add(e, stack);
      }
      try {
        await _weeklyDigest(github, account, plugin);
      } catch (e, stack) {
        ErrorLog.add(e, stack);
      }
      return true;
    } catch (_) {
      return false;
    }
  });
}

/// New notifications of one account, on its own channel with its own badge.
Future<void> _checkAccount(GitHubService github, AuthAccount account,
    FlutterLocalNotificationsPlugin plugin) async {
  final login = account.label;
  final items = await github.getNotifications(refresh: true);
  String mark(Map<String, dynamic> n) => '${n['id']}@${n['updated_at']}';
  final key = '${_seenKey}_$login';
  final seen = (await _storage.read(key: key) ?? '').split(',').toSet();
  final fresh = items.where((n) => !seen.contains(mark(n))).toList();
  final channel = 'github_$login';
  final channelName = 'GitHub alerts ($login)';
  final unread = items.where((n) => n['unread'] != false).length;
  for (final n in fresh.take(5)) {
    final repo = (n['repository']?['full_name'] ?? 'GitHub').toString();
    await plugin.show(
      id: '$login/${n['id']}'.hashCode & 0x7fffffff,
      title: repo,
      body: (n['subject']?['title'] ?? 'New notification').toString(),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(channel, channelName,
            groupKey: '$login/$repo',
            number: unread,
            actions: _actionsFor(n)),
      ),
      payload: alertPayload(n, account: account.id),
    );
    await plugin.show(
      id: '$login/$repo'.hashCode & 0x7fffffff,
      title: repo,
      body: 'GitHub alerts',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(channel, channelName,
            groupKey: '$login/$repo', setAsGroupSummary: true),
      ),
      payload: jsonEncode({
        'url': 'https://github.com/notifications',
        'account': account.id,
      }),
    );
  }
  await _storage.write(key: key, value: items.map(mark).join(','));
}

/// Android shows at most three buttons.
List<AndroidNotificationAction> _actionsFor(Map<String, dynamic> n) {
  final type = n['subject']?['type'];
  const reply = AndroidNotificationAction('reply', 'Reply',
      inputs: [AndroidNotificationActionInput(label: 'Reply')]);
  // Approving and merging happen in the app only, behind its lock and a
  // confirmation.
  return [
    if (type == 'Issue' || type == 'PullRequest') reply,
    const AndroidNotificationAction('done', 'Mark as done'),
    const AndroidNotificationAction('mute', 'Mute'),
  ];
}

/// Tells me about new failures of runs I started.
Future<void> _failedRuns(GitHubService github, AuthAccount account,
    FlutterLocalNotificationsPlugin plugin) async {
  final seenKey = '${_runsSeenKey}_${account.label}';
  if (await _storage.read(key: _runsKey) != 'true') return;
  final me = (await github.getAuthenticatedUser())['login'];
  // Capped to protect the rate limit.
  final repos = <String>{
    for (final r in (await github.getUserRepos(perPage: 10)))
      r['full_name'].toString(),
    for (final r in (await github.getStarred()).take(5))
      r['full_name'].toString(),
  };
  final stored = await _storage.read(key: seenKey);
  final seen = (stored ?? '').split(',').toSet();
  final failed = <String>[];
  for (final full in repos) {
    final parts = full.split('/');
    final List<Map<String, dynamic>> runs;
    try {
      runs = await github.getWorkflowRuns(parts[0], parts[1]);
    } catch (_) {
      continue;
    }
    for (final run in runs) {
      if (run['conclusion'] != 'failure' || run['actor']?['login'] != me) {
        continue;
      }
      final mark = '${run['id']}@${run['run_attempt']}';
      failed.add(mark);
      // The first pass only records what already failed.
      if (stored == null || seen.contains(mark)) continue;
      await plugin.show(
      id: run['id'].hashCode & 0x7fffffff,
      title: 'Build failed: $full',
      body: (run['display_title'] ?? run['name'] ?? '').toString(),
      notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('builds', 'Build failures',
              actions: [
                AndroidNotificationAction('rerun', 'Re-run failed jobs')
              ]),
        ),
        payload:
            jsonEncode({'url': run['html_url'], 'account': account.id}),
      );
    }
  }
  await _storage.write(key: seenKey, value: failed.join(','));
}

Future<FlutterLocalNotificationsPlugin> _plugin() async {
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
    onDidReceiveBackgroundNotificationResponse: alertAction,
  );
  return plugin;
}

class AlertsService {
  /// Opens the page behind a tapped notification. Call once at start-up:
  /// it covers taps while the app runs and the tap that launched it.
  /// [onOpen] gets the web address, the thread id and the owning account.
  static Future<void> listenForTaps(
      void Function(String url, String? thread, String? account)
          onOpen) async {
    void handle(NotificationResponse? r) {
      if (r == null) return;
      // Buttons ("Mark as done", "Mute") are handled by [alertAction].
      if (r.actionId != null && r.actionId!.isNotEmpty) return;
      final p = readAlertPayload(r.payload);
      final url = p.url;
      if (url != null && url.isNotEmpty) onOpen(url, p.thread, alertAccount(r.payload));
    }

    try {
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: handle,
        onDidReceiveBackgroundNotificationResponse: alertAction,
      );
      final launch = await plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        handle(launch!.notificationResponse);
      }
    } catch (e, stack) {
      ErrorLog.add(e, stack);
    }
  }

  /// Stops the periodic tasks and, while [signedIn], starts them afresh so
  /// no run keeps working for an account that was left.
  static Future<void> restart({required bool signedIn}) async {
    try {
      await Workmanager().initialize(alertsDispatcher);
      await Workmanager().cancelByUniqueName(_task);
      await Workmanager().cancelByUniqueName(_widgetTask);
      if (!signedIn) return;
      await scheduleWidgetUpdates();
      if (await isEnabled()) await _registerAlerts();
    } catch (e, stack) {
      ErrorLog.add(e, stack);
    }
  }

  static Future<void> _registerAlerts() => Workmanager().registerPeriodicTask(
        _task,
        _task,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
      );

  /// Takes down everything shown, e.g. after an account is removed.
  static Future<void> clearShown() async {
    try {
      await FlutterLocalNotificationsPlugin().cancelAll();
    } catch (_) {}
  }

  static Future<bool> isEnabled() async =>
      await _storage.read(key: _enabledKey) == 'true';

  static Future<bool> buildAlerts() async =>
      await _storage.read(key: _runsKey) == 'true';

  static Future<void> setBuildAlerts(bool on) =>
      _storage.write(key: _runsKey, value: '$on');

  /// Returns the resulting state: false if permission was refused.
  static Future<bool> setEnabled(bool on) async {
    await Workmanager().initialize(alertsDispatcher);
    if (on) {
      final plugin = await _plugin();
      final granted = await plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      if (granted == false) return false;
      await _registerAlerts();
    } else {
      await Workmanager().cancelByUniqueName(_task);
    }
    await _storage.write(key: _enabledKey, value: '$on');
    return on;
  }
}
