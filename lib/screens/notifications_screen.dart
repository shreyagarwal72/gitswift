import '../ui/octo_state.dart';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import '../ui/surface.dart';
import '../ui/colors.dart';
import '../ui/motion.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/header.dart';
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
  // 0 = All, 1 = Participating, 2 = Mentions.
  int _tab = 0;
  bool _showRead = false;
  bool _compact = false;
  bool _savedOnly = false;
  int _pageCount = 1;
  int _loadGeneration = 0;
  bool _hasMore = false;
  bool _loadingMore = false;
  final _storage = const FlutterSecureStorage();
  // Kept on this device: GitHub's API has no saved notifications.
  Map<String, dynamic> _saved = {};
  Future<void> _savedWrite = Future<void>.value();
  late final Future<void> _savedLoad;
  late final Future<String> _savedKey =
      AuthService().activeAccount().then(AuthService.savedKey);
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _load();
    _savedLoad = _loadSaved();
  }

  Future<void> _loadSaved() async {
    try {
      final key = await _savedKey;
      final raw = await _storage.read(key: key);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _saved = Map<String, dynamic>.from(decoded);
        }
      }
    } catch (_) {
      // A corrupt local saved list should not prevent Inbox from opening.
      _saved = {};
    } finally {
      if (mounted) setState(() {});
    }
  }

  Future<void> _toggleSaved(Map<String, dynamic> item) async {
    // Wait for disk hydration so an early tap cannot overwrite saved items.
    await _savedLoad;
    final id = item['id'].toString();
    setState(() {
      if (_saved.remove(id) == null) _saved[id] = item;
    });
    final snapshot = jsonEncode(_saved);
    _savedWrite = _savedWrite.then((_) async {
      await _storage.write(key: await _savedKey, value: snapshot);
    });
    await _savedWrite;
  }

  void _load({bool refresh = false, bool more = false}) {
    if (more) {
      if (_loadingMore || !_hasMore) return;
      _loadingMore = true;
      final nextPage = _pageCount + 1;
      final generation = _loadGeneration;
      _future = _future.then((existing) async {
        final batch = await widget.github.getNotifications(
          participating: _tab == 1,
          all: _showRead,
          refresh: refresh,
          page: nextPage,
        );
        if (!mounted || generation != _loadGeneration) return existing;
        _pageCount = nextPage;
        _hasMore = batch.length >= 30;
        return [...existing, ...batch];
      }).whenComplete(() {
        if (mounted) setState(() => _loadingMore = false);
      });
      return;
    }
    _loadGeneration++;
    _pageCount = 1;
    _loadingMore = false;
    _hasMore = false;
    _future = _fetch(
        participating: _tab == 1,
        all: _showRead,
        refresh: refresh);
  }

  Future<List<Map<String, dynamic>>> _fetch({
    required bool participating,
    required bool all,
    required bool refresh,
  }) async {
    final items = await widget.github.getNotifications(
      participating: participating,
      all: all,
      refresh: refresh,
      page: 1,
    );
    _hasMore = items.length >= 30;
    return items;
  }

  Widget _moreButton() => GsButton('Load more',
      primary: false, onTap: () => setState(() => _load(more: true)));

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsPage(
      backgroundColor: g.bg,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GsHeader(
            title: 'Notifications',
            titleSize: _compact ? 20 : 32,
            trailing: Builder(
              builder: (_) => Row(mainAxisSize: MainAxisSize.min, children: [
                GsIconButton(
                  GsGlyph.star,
                  label: _savedOnly ? 'Show all' : 'Show saved',
                  color: _savedOnly ? Gs.accent : Colors.white,
                  onTap: () => setState(() => _savedOnly = !_savedOnly),
                ),
                GsIconButton(
                GsGlyph.eye,
                label: _showRead ? 'Hide read' : 'Show read',
                color: _showRead ? Gs.accent : Colors.white,
                onTap: () => setState(() {
                  _showRead = !_showRead;
                  _load(refresh: true);
                }),
              ),
              ]),
            ),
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
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) {
                final compact = n.metrics.pixels > 40;
                if (n.metrics.axis == Axis.vertical && compact != _compact) {
                  setState(() => _compact = compact);
                }
                return false;
              },
              child: GsRefresh(
              onRefresh: () async {
                setState(() => _load(refresh: true));
              },
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _future,
                builder: (context, snapshot) {
                  const pad = EdgeInsets.fromLTRB(Gs.l, Gs.l, Gs.l, 120);
                  if (!_savedOnly &&
                      snapshot.connectionState == ConnectionState.waiting &&
                      !(_loadingMore && snapshot.hasData)) {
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
                  if (!_savedOnly && snapshot.hasError) {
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
                  if (_savedOnly) {
                    items = [
                      for (final v in _saved.values)
                        Map<String, dynamic>.from(v)
                    ];
                  }
                  if (_tab == 2) {
                    items = items
                        .where(
                          (n) =>
                              n['reason'] == 'mention' ||
                              n['reason'] == 'team_mention',
                        )
                        .toList();
                  }
                  if (items.isEmpty) {
                    if (!_savedOnly && _hasMore) {
                      return ListView(padding: pad, children: [
                        const GsState('Nothing here in the pages loaded so far'),
                        const SizedBox(height: Gs.m),
                        _moreButton(),
                      ]);
                    }
                    return _emptyState(g);
                  }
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
                      if (!_savedOnly && _hasMore) _moreButton(),
                    ],
                  );
                },
              ),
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
      children: [
        for (final item in items)
          AnimatedSize(
            duration: GsMotion.of(context, GsMotion.fast),
            curve: GsMotion.standard,
            alignment: Alignment.topCenter,
            child: _pendingRead.contains(item['id'].toString())
                ? const SizedBox.shrink()
                : _tile(g, item),
          ),
      ],
    );
  }

  Future<void> _markAllRead(List<String> ids) async {
    await runAction(context, () async {
      Object? failure;
      for (final id in ids) {
        try {
          await widget.github.markNotificationRead(id);
        } catch (e) {
          failure ??= e;
        }
      }
      if (failure != null) throw failure;
    });
    // Reload even after a failure: some may already be marked.
    if (mounted) setState(() => _load(refresh: true));
  }

  Future<void> _threadMenu(Map<String, dynamic> item) async {
    final id = item['id'].toString();
    final choice = await showGsSheet<String>(
      context,
      Builder(
        builder: (sheet) => GsGroup(children: [
          GsRow(
              glyph: GsGlyph.star,
              title: _saved.containsKey(id) ? 'Remove from saved' : 'Save',
              onTap: () => Navigator.pop(sheet, 'save')),
          GsRow(
              glyph: GsGlyph.check,
              title: 'Mark as done',
              onTap: () => Navigator.pop(sheet, 'done')),
          GsRow(
              glyph: GsGlyph.close,
              title: 'Unsubscribe',
              onTap: () => Navigator.pop(sheet, 'mute')),
        ]),
      ),
      title: 'Notification',
    );
    if (choice == null || !mounted) return;
    if (choice == 'save') return _toggleSaved(item);
    final ok = await runAction(
      context,
      () => choice == 'done'
          ? widget.github.markThreadDone(id)
          : widget.github.muteThread(id),
      success: choice == 'done' ? 'Done' : 'Unsubscribed',
    );
    if (ok && mounted) setState(() => _load(refresh: true));
  }

  /// Rows swiped as read, hidden while they can still be undone.
  final Set<String> _pendingRead = {};

  void _markReadWithUndo(String id) {
    final github = widget.github;
    setState(() => _pendingRead.add(id));
    showGsToast(
      context,
      'Marked as read',
      onUndo: () {
        if (mounted) setState(() => _pendingRead.remove(id));
      },
      onExpire: () async {
        try {
          await github.markNotificationRead(id);
          if (mounted) setState(() => _load(refresh: true));
        } catch (e) {
          if (mounted) {
            setState(() => _pendingRead.remove(id));
            showGsToast(context, friendlyError(e), error: true);
          }
        }
      },
    );
  }

  Widget _tile(Gs g, Map<String, dynamic> item) {
    final subject = item['subject'] ?? {};
    final unread = item['unread'] == true;
    final id = item['id'].toString();
    return GestureDetector(
      onLongPress: () => _threadMenu(item),
      child: GsSwipeRow(
      key: ValueKey(id),
      rightLabel: _saved.containsKey(id) ? 'Unsave' : 'Save',
      onSwipeRight: () => _toggleSaved(item),
      leftLabel: 'Read',
      onSwipeLeft: unread ? () => _markReadWithUndo(id) : null,
      child: Row(children: [
        Expanded(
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
        ),
        GsIconButton(
          GsGlyph.more,
          label: 'Notification actions',
          color: g.muted,
          onTap: () => _threadMenu(item),
        ),
      ]),
    ),
    );
  }

  /// Scrollable so pull-to-refresh still works on an empty list.
  Widget _emptyState(Gs g) {
    final message = _savedOnly
        ? 'Notifications you save will appear here.'
        : _tab == 2
            ? 'No mentions right now.'
            : _showRead
                ? 'No notifications found.'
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
                  const GsOctoState(OctoMood.sleeping, size: 190),
                  const SizedBox(height: Gs.l),
                  Text('All caught up!', style: g.title.copyWith(fontSize: Gs.fsHero)),
                  const SizedBox(height: Gs.s),
                  Text(message, style: g.caption.copyWith(fontSize: Gs.fsHeading)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
