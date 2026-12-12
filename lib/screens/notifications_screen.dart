import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'open_notification.dart';

class NotificationsScreen extends StatefulWidget {
  final GitHubService github;

  const NotificationsScreen({super.key, required this.github});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _participatingOnly = false;
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load({bool refresh = false}) {
    _future = widget.github.getNotifications(
      participating: _participatingOnly,
      refresh: refresh,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 14,
              20,
              18,
            ),
            decoration: const BoxDecoration(
              color: AppColors.obsidian,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(28),
                bottomRight: Radius.circular(28),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Notifications',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _filterChip('All', !_participatingOnly, () {
                      setState(() {
                        _participatingOnly = false;
                        _load(refresh: true);
                      });
                    }),
                    const SizedBox(width: 8),
                    _filterChip('Participating', _participatingOnly, () {
                      setState(() {
                        _participatingOnly = true;
                        _load(refresh: true);
                      });
                    }),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.orange,
              onRefresh: () async {
                setState(() => _load(refresh: true));
              },
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.orange),
                    );
                  }
                  if (snapshot.hasError) {
                    return ErrorView(
                      error: snapshot.error,
                      onRetry: () => setState(() => _load(refresh: true)),
                    );
                  }
                  final items = snapshot.data ?? [];
                  if (items.isEmpty) {
                    return ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('All caught up!')),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final subject = item['subject'] ?? {};
                      final repo = item['repository'] ?? {};
                      final unread = item['unread'] == true;
                      final id = item['id']?.toString() ?? '$index';
                      return Dismissible(
                        key: ValueKey(id),
                        direction: unread
                            ? DismissDirection.endToStart
                            : DismissDirection.none,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: AppColors.orange,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(Icons.done_all_rounded,
                              color: AppColors.white),
                        ),
                        confirmDismiss: (_) async {
                          final ok = await runAction(
                            context,
                            () => widget.github.markNotificationRead(id),
                          );
                          if (ok && mounted) {
                            setState(() => _load(refresh: true));
                          }
                          // The reload removes the row.
                          return false;
                        },
                        child: ListTile(
                        tileColor: AppColors.surface(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        leading: CircleAvatar(
                          backgroundColor: unread
                              ? AppColors.orangeSoft
                              : AppColors.white,
                          child: Icon(
                            Icons.notifications_rounded,
                            color: unread
                                ? AppColors.orange
                                : AppColors.subtext(context),
                            size: 20,
                          ),
                        ),
                        title: Text(
                          (subject['title'] ?? 'Notification').toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight:
                                unread ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 14,
                            color: AppColors.text(context),
                          ),
                        ),
                        subtitle: Text(
                          (repo['full_name'] ?? '').toString(),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: AppColors.subtext(context),
                          ),
                        ),
                        onTap: () async {
                          await openNotification(context, widget.github, item);
                          if (!unread || !context.mounted) return;
                          final ok = await runAction(
                            context,
                            () => widget.github.markNotificationRead(id),
                          );
                          if (ok && mounted) {
                            setState(() => _load(refresh: true));
                          }
                        },
                      ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.orange : AppColors.obsidianSurface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
