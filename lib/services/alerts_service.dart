import 'dart:convert';
import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:path_provider/path_provider.dart';
import 'app_lock_service.dart';
import 'error_log.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';
import 'auth_service.dart';
import 'github_service.dart';
import '../utils/github_link.dart';

const _enabledKey = 'gitswift_alerts';
const _seenKey = 'gitswift_alerts_seen';
const _task = 'gitswift_check_notifications';
const _storage = FlutterSecureStorage();

/// What a notification carries: its thread id and the page it opens.
String alertPayload(Map<String, dynamic> n) =>
    jsonEncode({'id': n['id'].toString(), 'url': notificationWebUrl(n)});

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
  final thread = readAlertPayload(response.payload).thread;
  if (thread == null) return;
  try {
    final auth = AuthService();
    final token = await auth.getToken();
    if (token == null) return;
    final github =
        GitHubService(token: token, apiBase: await auth.getApiBase());
    if (response.actionId == 'done') await github.markThreadDone(thread);
    if (response.actionId == 'mute') await github.muteThread(thread);
  } catch (e, stack) {
    ErrorLog.add(e, stack);
  }
}

/// Saves what the home screen widget shows: unread count, then pinned repos.
Future<void> updateWidgetData(GitHubService github,
    [List<Map<String, dynamic>>? notifications]) async {
  try {
    final items = notifications ?? await github.getNotifications(refresh: true);
    final unread = items.where((n) => n['unread'] != false).length;
    var pinned = <String>[];
    // Repo names stay off the home screen when the app is locked.
    if (!await AppLockService.isEnabled()) {
      try {
        final data = await github.getPinnedAndContributions();
        pinned = [
          for (final r in data['pinnedItems']['nodes'] as List)
            r['nameWithOwner'].toString()
        ];
      } catch (_) {}
    }
    await (await _widgetFile()).writeAsString(
        [items.length >= 30 ? '30+' : '$unread', ...pinned].join('\n'));
  } catch (_) {
    // The widget keeps its last values.
  }
}

Future<File> _widgetFile() async => File(
    '${(await getApplicationSupportDirectory()).path}/gs_widget.txt');

Future<void> clearWidgetData() async {
  try {
    final file = await _widgetFile();
    if (await file.exists()) await file.delete();
  } catch (_) {}
}

/// Once a week: releases published in the last 7 days by starred repos.
Future<void> _weeklyDigest(
    GitHubService github, FlutterLocalNotificationsPlugin plugin) async {
  const key = 'gitswift_digest_at';
  final now = DateTime.now();
  final last = DateTime.tryParse(await _storage.read(key: key) ?? '');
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
    1,
    'This week in your starred repos',
    '${lines.length} new releases',
    NotificationDetails(
      android: AndroidNotificationDetails('digest', 'Weekly release digest',
          styleInformation: BigTextStyleInformation(lines.join('\n'))),
    ),
  );
}

/// Runs in a background isolate. Android decides the exact timing, never more
/// often than every 15 minutes.
@pragma('vm:entry-point')
void alertsDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      final auth = AuthService();
      final token = await auth.getToken();
      if (token == null) return true;
      final github =
          GitHubService(token: token, apiBase: await auth.getApiBase());
      final items = await github.getNotifications(refresh: true);
      await updateWidgetData(github, items);
      String mark(Map<String, dynamic> n) => '${n['id']}@${n['updated_at']}';
      final seen =
          (await _storage.read(key: _seenKey) ?? '').split(',').toSet();
      final fresh = items.where((n) => !seen.contains(mark(n))).toList();
      final plugin = await _plugin();
      for (final n in fresh.take(5)) {
        final repo = (n['repository']?['full_name'] ?? 'GitHub').toString();
        await plugin.show(
          n['id'].toString().hashCode & 0x7fffffff,
          repo,
          (n['subject']?['title'] ?? 'New notification').toString(),
          NotificationDetails(
            android: AndroidNotificationDetails('github', 'GitHub alerts',
                groupKey: repo,
                actions: const [
                  AndroidNotificationAction('done', 'Mark as done'),
                  AndroidNotificationAction('mute', 'Mute'),
                ]),
          ),
          payload: alertPayload(n),
        );
        await plugin.show(
          repo.hashCode & 0x7fffffff,
          repo,
          'GitHub alerts',
          NotificationDetails(
            android: AndroidNotificationDetails('github', 'GitHub alerts',
                groupKey: repo, setAsGroupSummary: true),
          ),
          payload: jsonEncode({'url': 'https://github.com/notifications'}),
        );
      }
      await _storage.write(key: _seenKey, value: items.map(mark).join(','));
      try {
        await _weeklyDigest(github, plugin);
      } catch (e, stack) {
        ErrorLog.add(e, stack);
      }
      return true;
    } catch (_) {
      return false;
    }
  });
}

Future<FlutterLocalNotificationsPlugin> _plugin() async {
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
    onDidReceiveBackgroundNotificationResponse: alertAction,
  );
  return plugin;
}

class AlertsService {
  /// Opens the page behind a tapped notification. Call once at start-up:
  /// it covers taps while the app runs and the tap that launched it.
  /// [onOpen] gets the web address and the thread id.
  static Future<void> listenForTaps(
      void Function(String url, String? thread) onOpen) async {
    void handle(NotificationResponse? r) {
      if (r == null) return;
      // Buttons ("Mark as done", "Mute") are handled by [alertAction].
      if (r.actionId != null && r.actionId!.isNotEmpty) return;
      final p = readAlertPayload(r.payload);
      final url = p.url;
      if (url != null && url.isNotEmpty) onOpen(url, p.thread);
    }

    try {
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        const InitializationSettings(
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

  static Future<bool> isEnabled() async =>
      await _storage.read(key: _enabledKey) == 'true';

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
      await Workmanager().registerPeriodicTask(
        _task,
        _task,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } else {
      await Workmanager().cancelByUniqueName(_task);
    }
    await _storage.write(key: _enabledKey, value: '$on');
    return on;
  }
}
