/// Lightweight offline write queue for pending GitHub actions (stars, comments).
class QueuedAction {
  final String id;
  final String type; // 'star', 'comment'
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  QueuedAction({
    required this.id,
    required this.type,
    required this.payload,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}

class OfflineQueue {
  final List<QueuedAction> _pending = [];

  List<QueuedAction> get pending => List.unmodifiable(_pending);
  int get count => _pending.length;

  void enqueue(String type, Map<String, dynamic> payload) {
    _pending.add(
      QueuedAction(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        type: type,
        payload: payload,
      ),
    );
  }

  Future<int> flush(Future<void> Function(QueuedAction action) executor) async {
    var synced = 0;
    final remaining = <QueuedAction>[];
    for (final action in _pending) {
      try {
        await executor(action);
        synced++;
      } catch (_) {
        remaining.add(action);
      }
    }
    _pending
      ..clear()
      ..addAll(remaining);
    return synced;
  }

  void clear() => _pending.clear();
}
