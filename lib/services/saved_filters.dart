import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persisted issue/PR search filter preset.
class SavedFilter {
  final String name;
  final String query;

  const SavedFilter({required this.name, required this.query});

  Map<String, String> toJson() => {'name': name, 'query': query};

  factory SavedFilter.fromJson(Map<String, dynamic> json) => SavedFilter(
        name: (json['name'] ?? '').toString(),
        query: (json['query'] ?? '').toString(),
      );
}

/// Manages user-saved GitHub issue and pull request search filters.
class SavedFiltersService {
  static const _key = 'gitswift_saved_issue_filters';
  final FlutterSecureStorage _storage;

  const SavedFiltersService([
    this._storage = const FlutterSecureStorage(),
  ]);

  Future<List<SavedFilter>> load() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(SavedFilter.fromJson)
          .where((f) => f.name.isNotEmpty && f.query.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<SavedFilter> filters) async {
    await _storage.write(
      key: _key,
      value: jsonEncode(filters.map((f) => f.toJson()).toList()),
    );
  }

  Future<List<SavedFilter>> add(SavedFilter filter) async {
    final current = await load();
    current.removeWhere((f) => f.name.toLowerCase() == filter.name.toLowerCase());
    current.insert(0, filter);
    await save(current);
    return current;
  }

  Future<List<SavedFilter>> remove(String name) async {
    final current = await load();
    current.removeWhere((f) => f.name == name);
    await save(current);
    return current;
  }
}
