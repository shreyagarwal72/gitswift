class _CacheEntry {
  final dynamic data;
  final DateTime expiresAt;

  _CacheEntry(this.data, this.expiresAt);

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Lightweight in-memory TTL cache for fast GitHub session & API responses.
class CacheService {
  final Map<String, _CacheEntry> _store = {};
  final Duration defaultTtl;

  CacheService({this.defaultTtl = const Duration(minutes: 5)});

  T? get<T>(String key) {
    final entry = _store[key];
    if (entry == null || entry.isExpired) {
      _store.remove(key);
      return null;
    }
    return entry.data as T;
  }

  void set(String key, dynamic data, {Duration? ttl}) {
    _store[key] = _CacheEntry(
      data,
      DateTime.now().add(ttl ?? defaultTtl),
    );
  }

  void invalidate(String key) => _store.remove(key);

  void invalidatePrefix(String prefix) =>
      _store.removeWhere((key, _) => key.startsWith(prefix));

  void clear() => _store.clear();
}
