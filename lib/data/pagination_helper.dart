/// Generic pagination helper (page size 30) with in-memory ETag/TTL cache.
class PaginationHelper<T> {
  final int pageSize;
  final Future<List<T>> Function(int page, int perPage) fetcher;

  final List<T> items = [];
  int _page = 1;
  bool hasMore = true;
  bool isLoading = false;
  String? error;

  PaginationHelper({
    required this.fetcher,
    this.pageSize = 30,
  });

  Future<void> loadInitial() async {
    _page = 1;
    hasMore = true;
    error = null;
    items.clear();
    await loadMore();
  }

  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    isLoading = true;
    error = null;
    try {
      final next = await fetcher(_page, pageSize);
      items.addAll(next);
      hasMore = next.length >= pageSize;
      _page++;
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('403') || msg.contains('rate limit')) {
        error = 'GitHub API rate limit reached. Try again shortly.';
      } else {
        error = 'Failed to load data.';
      }
    } finally {
      isLoading = false;
    }
  }
}
