import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens and owns the app's local SQLite database (the offline-first cache).
///
/// A single connection is reused across the app. Tests can point it at an
/// in-memory database via [debugPathOverride] after swapping sqflite's global
/// `databaseFactory` for the FFI one.
class AppDatabase {
  AppDatabase._();

  static const String _dbName = 'salamtak_cache.db';

  /// v2 adds the [kv_cache] table backing the analytics dashboard cache.
  static const int _dbVersion = 2;

  static Database? _db;

  /// Test hook: when set (e.g. to `inMemoryDatabasePath`), it is used instead
  /// of the on-device databases path.
  @visibleForTesting
  static String? debugPathOverride;

  /// Returns the shared connection, opening (and creating) it on first use.
  static Future<Database> instance() async {
    if (_db != null) return _db!;
    final path = debugPathOverride ?? p.join(await getDatabasesPath(), _dbName);
    _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  static Future<void> _onCreate(Database db, int version) async {
    // Composite PK (feed, alertId): the same alert can be cached under several
    // scopes (e.g. a worker feed and an officer feed) without colliding.
    await db.execute('''
      CREATE TABLE alerts(
        feed        TEXT    NOT NULL,
        alertId     TEXT    NOT NULL,
        type        TEXT,
        rawType     TEXT,
        name        TEXT,
        timestamp   INTEGER,
        conf        INTEGER,
        missingItem TEXT,
        severity    TEXT,
        zoneId      INTEGER,
        imgImage    TEXT,
        message     TEXT,
        workerId    TEXT,
        cachedAt    INTEGER,
        PRIMARY KEY (feed, alertId)
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_alerts_feed_ts ON alerts(feed, conf, timestamp DESC)',
    );
    await _createKvCache(db);
  }

  /// Applies incremental schema changes when an already-installed database is
  /// opened at a newer [_dbVersion].
  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createKvCache(db);
    }
  }

  /// Generic key→JSON blob store. Backs structured caches that aren't a list of
  /// alerts — e.g. the officer analytics dashboard (`analytics:officer`). WI-4d.
  static Future<void> _createKvCache(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS kv_cache(
        key      TEXT    NOT NULL PRIMARY KEY,
        value    TEXT    NOT NULL,
        cachedAt INTEGER
      )
    ''');
  }

  /// Closes the connection (call on logout / in test teardown).
  static Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
