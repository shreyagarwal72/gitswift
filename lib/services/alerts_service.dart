import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';
import 'auth_service.dart';
import 'github_service.dart';

const _enabledKey = 'gitswift_alerts';
const _seenKey = 'gitswift_alerts_seen';
const _task = 'gitswift_check_notifications';
const _storage = FlutterSecureStorage();

/// Runs in a background isolate. Android decides the exact timing, never more
/// often than every 15 minutes.
@pragma('vm:entry-point')
void alertsDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      final auth = AuthService();
      final token = await auth.getToken();
      if (token == null) return true;
      final items =
          await GitHubService(token: token, apiBase: await auth.getApiBase())
              .getNotifications(refresh: true);
      String mark(Map<String, dynamic> n) => '${n['id']}@${n['updated_at']}';
      final seen =
          (await _storage.read(key: _seenKey) ?? '').split(',').toSet();
      final fresh = items.where((n) => !seen.contains(mark(n))).toList();
      final plugin = await _plugin();
      for (final n in fresh.take(5)) {
        await plugin.show(
          n['id'].toString().hashCode & 0x7fffffff,
          (n['repository']?['full_name'] ?? 'GitHub').toString(),
          (n['subject']?['title'] ?? 'New notification').toString(),
          const NotificationDetails(
            android: AndroidNotificationDetails('github', 'GitHub alerts'),
          ),
        );
      }
      await _storage.write(key: _seenKey, value: items.map(mark).join(','));
      return true;
    } catch (_) {
      return false;
    }
  });
}

Future<FlutterLocalNotificationsPlugin> _plugin() async {
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(const InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
  ));
  return plugin;
}

class AlertsService {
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
