import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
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
    final g = Gs.of(context);
    return Scaffold(
      backgroundColor: g.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gs.l, Gs.l, Gs.l, Gs.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Notifications', style: g.title),
                  const SizedBox(height: Gs.m),
                  GsTabs(
                    labels: const ['All', 'Participating'],
                    selected: _participatingOnly ? 1 : 0,
                    onChanged: (i) {
                      setState(() {
                        _participatingOnly = i == 1;
                        _load(refresh: true);
                      });
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: GsRefresh(
                onRefresh: () async {
                  setState(() => _load(refresh: true));
                },
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 120),
                        children: [
                          for (var i = 0; i < 4; i++) ...[
                            const GsSkeleton(height: 72),
                            const SizedBox(height: Gs.s),
                          ],
                        ],
                      );
                    }
                    if (snapshot.hasError) {
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 120),
                        children: [
                          GsState(
                            friendlyError(snapshot.error),
                            onRetry: () => setState(() => _load(refresh: true)),
                          ),
                        ],
                      );
                    }
                    final items = snapshot.data ?? [];
                    if (items.isEmpty) {
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 120),
                        children: const [GsState('All caught up!')],
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 120),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: Gs.s),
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
                            padding: const EdgeInsets.only(right: Gs.l),
                            decoration: BoxDecoration(
                              color: Gs.accent,
                              borderRadius: BorderRadius.circular(Gs.radius),
                            ),
                            child: const Icon(Icons.done_all_rounded,
                                color: Gs.onAccent),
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
                          child: GsRow(
                            card: true,
                            glyph: GsGlyph.bell,
                            iconColor: unread ? Gs.accent : g.muted,
                            title:
                                (subject['title'] ?? 'Notification').toString(),
                            subtitle: (repo['full_name'] ?? '').toString(),
                            onTap: () async {
                              await openNotification(
                                  context, widget.github, item);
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
      ),
    );
  }
}
