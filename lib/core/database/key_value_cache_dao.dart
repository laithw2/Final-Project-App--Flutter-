import 'package:sqflite/sqflite.dart';

import 'app_database.dart';

/// Generic string key → JSON-string value store, backed by the `kv_cache`
/// table. Used for structured caches that are not a list of alerts — currently
/// the officer analytics dashboard (`analytics:officer`).
///
/// Callers own the (de)serialization: [put] the `jsonEncode`d payload, [get]
/// the raw string back and `jsonDecode` it. This keeps the DAO domain-agnostic.
class KeyValueCacheDao {
  const KeyValueCacheDao();

  static const String _table = 'kv_cache';

  /// Inserts or replaces the [value] stored under [key], stamping the write time.
  Future<void> put(String key, String value) async {
    final db = await AppDatabase.instance();
    await db.insert(_table, {
      'key': key,
      'value': value,
      'cachedAt': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Returns the cached value for [key], or null when nothing is cached.
  Future<String?> get(String key) async {
    final db = await AppDatabase.instance();
    final rows = await db.query(
      _table,
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  /// Removes the entry under [key] (eviction / logout).
  Future<void> remove(String key) async {
    final db = await AppDatabase.instance();
    await db.delete(_table, where: 'key = ?', whereArgs: [key]);
  }
}
