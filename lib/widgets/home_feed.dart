import 'package:flutter/material.dart';
import '../services/github_feed.dart';
import '../services/github_service.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';
import '../utils/feed_events.dart';
import '../utils/share_urls.dart';
import 'common.dart';

/// Activity from people and repositories the user follows. A few rows show at
/// first, so the rest of the home screen stays within reach.
class HomeFeed extends StatefulWidget {
  final GitHubService github;
  const HomeFeed({super.key, required this.github});

  @override
  State<HomeFeed> createState() => HomeFeedState();
}

class HomeFeedState extends State<HomeFeed>
    with AutomaticKeepAliveClientMixin {
  static const _step = 5;

  final _events = <FeedEvent>[];
  int _visible = _step;
  int _page = 0;
  bool _more = true;
  bool _loading = false;
  Object? _error;

  /// Bumped by [refresh], so a slower earlier answer is thrown away.
  int _generation = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  Future<void> refresh() {
    _generation++;
    _page = 0;
    _more = true;
    _loading = false;
    _visible = _step;
    return _fill(replace: true);
  }

  /// Fetches pages until there are enough rows to show: a page can hold only
  /// event types the feed skips.
  Future<void> _fill({bool replace = false}) async {
    if (_loading) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final gh = widget.github;
      final login =
          (await gh.getAuthenticatedUser())['login'].toString();
      final urls = GitHubUrls(gh.apiBase);
      final found = replace ? <FeedEvent>[] : [..._events];
      var page = _page;
      var more = _more;
      while (more && found.length < _visible) {
        final raw = await gh.getReceivedEvents(login, page: ++page);
        final seen = {for (final e in found) e.id};
        // New events shift the pages, so the same one can come twice.
        found.addAll(parseFeed(raw, urls).where((e) => !seen.contains(e.id)));
        more = raw.length == GitHubFeed.perPage && page < GitHubFeed.maxPages;
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _events
          ..clear()
          ..addAll(found);
        _page = page;
        _more = more;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _showMore() {
    setState(() => _visible += _step * 2);
    _fill();
  }

  static GsGlyph _glyph(FeedKind kind) => switch (kind) {
        FeedKind.starred => GsGlyph.star,
        FeedKind.forked => GsGlyph.branch,
        FeedKind.pushed => GsGlyph.commit,
        FeedKind.openedPull => GsGlyph.pr,
        FeedKind.openedIssue => GsGlyph.issue,
        FeedKind.released => GsGlyph.release,
        FeedKind.created => GsGlyph.add,
      };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final g = Gs.of(context);
    final now = DateTime.now();
    final shown = _events.take(_visible).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Feed', style: g.heading),
        const SizedBox(height: Gs.m),
        for (final e in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: Gs.s),
            child: GsRow(
              card: true,
              glyph: _glyph(e.kind),
              title: e.title,
              subtitle: [e.detail, feedAge(e.at, now)]
                  .where((s) => s.isNotEmpty)
                  .join(' · '),
              onTap: () => openLink(e.url),
            ),
          ),
        if (_loading)
          const GsSkeleton(height: 64)
        else if (_error != null)
          GsState(friendlyError(_error),
              onRetry: _events.isEmpty ? refresh : _fill)
        else if (_events.isEmpty)
          const GsState('Nothing in your feed yet')
        else if (_more || _events.length > _visible)
          GsButton('Show more', primary: false, onTap: _showMore),
      ],
    );
  }
}
