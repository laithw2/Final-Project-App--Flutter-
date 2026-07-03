import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import 'alert_model.dart';

/// Local read/write cache for [AlertModel]s, scoped by a `feed` key such as
/// `'worker:<userId>'` or `'officer:ppe:known'`.
///
/// Backs the cache-first flow (WI-4): a screen reads cached rows instantly on
/// entry, then a background fetch [upsertAll]s fresh data. In the client-only
/// fallback (no backend delta), the fetch is full but dedupes here by
/// (feed, alertId), so re-entry never shows duplicates.
class AlertCacheDao {
  const AlertCacheDao();

  static const String _table = 'alerts';

  /// Upserts [alerts] into [feed], deduping by (feed, alertId) in one batch.
  /// An existing row (e.g. an alert whose `conf` flipped to true) is replaced.
  Future<void> upsertAll(String feed, List<AlertModel> alerts) async {
    if (alerts.isEmpty) return;
    final db = await AppDatabase.instance();
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = db.batch();
    for (final alert in alerts) {
      batch.insert(_table, {
        ...alert.toMap(),
        'feed': feed,
        'cachedAt': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  /// Reads cached alerts for [feed], newest-first, with an optional [conf]
  /// filter and [limit]/[offset] pagination (in-memory paging for WI-3).
  Future<List<AlertModel>> getByFeed(
    String feed, {
    bool? conf,
    int? limit,
    int offset = 0,
  }) async {
    final db = await AppDatabase.instance();
    final where = StringBuffer('feed = ?');
    final args = <Object?>[feed];
    if (conf != null) {
      where.write(' AND conf = ?');
      args.add(conf ? 1 : 0);
    }
    final rows = await db.query(
      _table,
      where: where.toString(),
      whereArgs: args,
      orderBy: 'timestamp DESC',
      limit: limit,
      offset: limit == null ? null : offset,
    );
    return rows.map(AlertModel.fromMap).toList();
  }

  /// Count of cached alerts for [feed] (optionally filtered by [conf]).
  Future<int> countByFeed(String feed, {bool? conf}) async {
    final db = await AppDatabase.instance();
    final clause = conf == null ? 'feed = ?' : 'feed = ? AND conf = ?';
    final args = conf == null ? <Object?>[feed] : <Object?>[feed, conf ? 1 : 0];
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $_table WHERE $clause',
      args,
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  /// Newest cached alert timestamp for [feed] — the incremental-sync cursor —
  /// or null when the feed has no cached rows.
  Future<DateTime?> newestTimestamp(String feed) async {
    final db = await AppDatabase.instance();
    final rows = await db.rawQuery(
      'SELECT MAX(timestamp) AS ts FROM $_table WHERE feed = ?',
      [feed],
    );
    final ms = Sqflite.firstIntValue(rows);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Removes all cached rows for [feed] (eviction / logout).
  Future<void> clearFeed(String feed) async {
    final db = await AppDatabase.instance();
    await db.delete(_table, where: 'feed = ?', whereArgs: [feed]);
  }
}
