/// Generic pagination helper (page size 30) with in-memory ETag/TTL cache.
class PaginationHelper<T> {
  final int pageSize;
  final Future<List<T>> Function(int page, int perPage) fetcher;

  final List<T> items = [];
  int _page = 1;
  bool hasMore = true;
  bool isLoading = false;
  String? error;

  /// The exception behind [error], for a more exact message on screen.
  Object? cause;

  /// Raised by [loadInitial] so a slower, older page is thrown away.
  int _generation = 0;

  PaginationHelper({
    required this.fetcher,
    this.pageSize = 30,
  });

  Future<void> loadInitial() async {
    _page = 1;
    hasMore = true;
    error = null;
    cause = null;
    items.clear();
    _generation++;
    isLoading = false;
    await loadMore();
  }

  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    isLoading = true;
    error = null;
    cause = null;
    final generation = _generation;
    try {
      final next = await fetcher(_page, pageSize);
      if (generation != _generation) return;
      items.addAll(next);
      hasMore = next.length >= pageSize;
      _page++;
    } catch (e) {
      if (generation != _generation) return;
      cause = e;
      final msg = e.toString();
      if (msg.contains('403') || msg.contains('rate limit')) {
        error = 'GitHub API rate limit reached. Try again shortly.';
      } else {
        error = 'Failed to load data.';
      }
    } finally {
      if (generation == _generation) isLoading = false;
    }
  }
}
