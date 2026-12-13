import 'package:flutter/material.dart';
import '../data/pagination_helper.dart';
import '../ui/components.dart';
import '../ui/tokens.dart';
import 'common.dart';

/// A list that loads one page at a time, with a "Load more" button.
/// Give it a new [key] to start again with a different query.
class PagedList<T> extends StatefulWidget {
  final Future<List<T>> Function(int page, bool refresh) fetch;

  /// Must match the page size [fetch] asks GitHub for.
  final int pageSize;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String empty;
  final List<Widget> header;
  final EdgeInsets padding;
  final double spacing;

  /// Narrows the loaded items without fetching again.
  final bool Function(T item)? where;

  const PagedList({
    super.key,
    required this.fetch,
    required this.pageSize,
    required this.itemBuilder,
    this.empty = 'Nothing here yet',
    this.header = const [],
    this.padding = const EdgeInsets.all(Gs.l),
    this.spacing = 10,
    this.where,
  });

  @override
  State<PagedList<T>> createState() => PagedListState<T>();
}

class PagedListState<T> extends State<PagedList<T>>
    with AutomaticKeepAliveClientMixin {
  /// Loaded pages stay when the person switches tabs.
  @override
  bool get wantKeepAlive => true;

  bool _refresh = false;
  late final PaginationHelper<T> _pages = PaginationHelper<T>(
    pageSize: widget.pageSize,
    fetcher: (page, _) => widget.fetch(page, _refresh),
  );

  @override
  void initState() {
    super.initState();
    _run(_pages.loadInitial());
  }

  Future<void> _run(Future<void> load) async {
    if (mounted) setState(() {});
    await load;
    if (mounted) setState(() {});
  }

  /// Starts again from page 1, skipping the memory cache.
  Future<void> reload() {
    _refresh = true;
    return _run(_pages.loadInitial());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final where = widget.where;
    final items =
        where == null ? _pages.items : _pages.items.where(where).toList();
    final Widget footer;
    if (_pages.isLoading) {
      footer = const GsSkeleton(height: 64);
    } else if (_pages.error != null) {
      footer = GsState(friendlyError(_pages.cause),
          onRetry: () => _run(_pages.loadMore()));
    } else if (_pages.hasMore) {
      footer = GsButton('Load more',
          primary: false, onTap: () => _run(_pages.loadMore()));
    } else if (items.isEmpty) {
      footer = GsState(widget.empty);
    } else {
      footer = const SizedBox.shrink();
    }
    final head = widget.header.length;
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: widget.padding,
      itemCount: head + items.length + 1,
      itemBuilder: (context, i) {
        if (i < head) return widget.header[i];
        if (i - head == items.length) return footer;
        return Padding(
          padding: EdgeInsets.only(bottom: widget.spacing),
          child: widget.itemBuilder(context, items[i - head]),
        );
      },
    );
  }
}
