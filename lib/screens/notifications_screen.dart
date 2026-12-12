import 'package:flutter/material.dart';

import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/header.dart';
import '../ui/icons.dart';
import '../ui/octo_mascot.dart';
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
  // 0 = All, 1 = Participating, 2 = Mentions.
  int _tab = 0;
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load({bool refresh = false}) {
    _future = widget.github.getNotifications(
      participating: _tab == 1,
      refresh: refresh,
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Scaffold(
      backgroundColor: g.bg,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GsHeader(
            title: 'Notifications',
            titleSize: 32,
            bottom: GsSegmented(
              options: const ['All', 'Participating', 'Mentions'],
              selectedIndex: _tab,
              onChanged: (i) {
                if (i == _tab) return;
                setState(() {
                  final refetch = (i == 1) != (_tab == 1);
                  _tab = i;
                  if (refetch) _load(refresh: true);
                });
              },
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
                  const pad = EdgeInsets.fromLTRB(Gs.l, Gs.l, Gs.l, 120);
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return ListView(
                      padding: pad,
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
                      padding: pad,
                      children: [
                        GsState(
                          friendlyError(snapshot.error),
                          onRetry: () => setState(() => _load(refresh: true)),
                        ),
                      ],
                    );
                  }
                  var items = snapshot.data ?? [];
                  if (_tab == 2) {
                    items = items
                        .where(
                          (n) =>
                              n['reason'] == 'mention' ||
                              n['reason'] == 'team_mention',
                        )
                        .toList();
                  }
                  if (items.isEmpty) return _emptyState(g);
                  final byRepo = <String, List<Map<String, dynamic>>>{};
                  for (final n in items) {
                    final name = (n['repository']?['full_name'] ?? 'Other')
                        .toString();
                    byRepo.putIfAbsent(name, () => []).add(n);
                  }
                  return ListView(
                    padding: pad,
                    children: [
                      for (final entry in byRepo.entries) ...[
                        _repoStack(g, entry.key, entry.value),
                        const SizedBox(height: Gs.l),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _repoStack(Gs g, String repo, List<Map<String, dynamic>> items) {
    final unread = [
      for (final n in items)
        if (n['unread'] == true) n['id'].toString(),
    ];
    return GsGroup(
      label: unread.isEmpty ? repo : '$repo · ${unread.length} unread',
      action: unread.isEmpty
          ? null
          : GsIconButton(
              GsGlyph.checkAll,
              label: 'Mark all read in $repo',
              color: Gs.accent,
              onTap: () => _markAllRead(unread),
            ),
      children: [for (final item in items) _tile(g, item)],
    );
  }

  Future<void> _markAllRead(List<String> ids) async {
    await runAction(context, () async {
      for (final id in ids) {
        await widget.github.markNotificationRead(id);
      }
    });
    // Reload even after a failure: some may already be marked.
    if (mounted) setState(() => _load(refresh: true));
  }

  Widget _tile(Gs g, Map<String, dynamic> item) {
    final subject = item['subject'] ?? {};
    final unread = item['unread'] == true;
    final id = item['id'].toString();
    return Dismissible(
      key: ValueKey(id),
      direction: unread ? DismissDirection.endToStart : DismissDirection.none,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Gs.l),
        decoration: BoxDecoration(color: Gs.accent),
        child: const GsIcon(GsGlyph.checkAll, color: Gs.onAccent),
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
        glyph: GsGlyph.bell,
        iconColor: unread ? Gs.accent : g.muted,
        title: (subject['title'] ?? 'Notification').toString(),
        subtitle: (item['reason'] ?? '').toString().replaceAll('_', ' '),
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
  }

  /// Scrollable so pull-to-refresh still works on an empty list.
  Widget _emptyState(Gs g) {
    final message = _tab == 2
        ? 'No mentions right now.'
        : 'No unread notifications right now.';
    return LayoutBuilder(
      builder: (context, c) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: c.maxHeight,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 100),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const GsOctoMascot(
                    size: 190,
                    style: OctoStyle.onLight,
                    glow: true,
                  ),
                  const SizedBox(height: Gs.l),
                  Text('All caught up!', style: g.title.copyWith(fontSize: 24)),
                  const SizedBox(height: Gs.s),
                  Text(message, style: g.caption.copyWith(fontSize: 16)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
