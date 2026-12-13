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

  /// Items side by side; more than one makes a grid.
  final int columns;

  /// Fetches the next page on reaching the end, without a button press.
  final bool endless;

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
    this.columns = 1,
    this.endless = false,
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
    final columns = widget.columns;
    final rows = (items.length + columns - 1) ~/ columns;
    final list = ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: widget.padding,
      itemCount: head + rows + 1,
      itemBuilder: (context, i) {
        if (i < head) return widget.header[i];
        if (i - head == rows) return footer;
        final first = (i - head) * columns;
        return Padding(
          padding: EdgeInsets.only(bottom: widget.spacing),
          child: columns == 1
              ? widget.itemBuilder(context, items[first])
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var c = 0; c < columns; c++) ...[
                      if (c > 0) SizedBox(width: widget.spacing),
                      Expanded(
                        child: first + c < items.length
                            ? widget.itemBuilder(context, items[first + c])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
    if (!widget.endless) return list;
    return NotificationListener<ScrollEndNotification>(
      onNotification: (n) {
        // Errors wait for Retry, so a rate limit is not hammered.
        if (n.metrics.axis == Axis.vertical &&
            n.metrics.extentAfter < 400 &&
            _pages.error == null &&
            !_pages.isLoading &&
            _pages.hasMore) {
          _run(_pages.loadMore());
        }
        return false;
      },
      child: list,
    );
  }
}
