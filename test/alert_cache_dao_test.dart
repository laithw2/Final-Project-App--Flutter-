import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:final_project/core/database/app_database.dart';
import 'package:final_project/features/safety_alerts/data/alert_cache_dao.dart';
import 'package:final_project/features/safety_alerts/data/alert_model.dart';

AlertModel _alert(
  String id, {
  bool conf = false,
  required DateTime ts,
  AlertType type = AlertType.ppe,
}) {
  return AlertModel(
    alertId: id,
    type: type,
    rawType: type.name.toUpperCase(),
    name: 'w-$id',
    timestamp: ts,
    conf: conf,
    message: 'm-$id',
  );
}

void main() {
  // Use the FFI (in-process) SQLite so the DAO can run off-device.
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    AppDatabase.debugPathOverride = inMemoryDatabasePath;
    await AppDatabase.close(); // fresh in-memory db per test
  });

  tearDown(() async {
    await AppDatabase.close();
  });

  test('toMap/fromMap round-trips every field', () {
    final ts = DateTime.fromMillisecondsSinceEpoch(1735723200000);
    final original = AlertModel(
      alertId: 'a1',
      type: AlertType.fall,
      rawType: 'FALL',
      name: 'Ali',
      timestamp: ts,
      conf: true,
      severity: 'high',
      zoneId: 7,
      message: 'msg',
      workerId: 'w9',
    );

    final restored = AlertModel.fromMap(original.toMap());

    expect(restored.alertId, 'a1');
    expect(restored.type, AlertType.fall);
    expect(restored.rawType, 'FALL');
    expect(restored.name, 'Ali');
    expect(restored.timestamp, ts);
    expect(restored.conf, isTrue);
    expect(restored.severity, 'high');
    expect(restored.zoneId, 7);
    expect(restored.message, 'msg');
    expect(restored.workerId, 'w9');
  });

  test(
    'upsertAll dedupes by (feed, alertId) and replaces on conf flip',
    () async {
      const dao = AlertCacheDao();
      const feed = 'worker:u1';
      final ts = DateTime(2026, 1, 1);

      await dao.upsertAll(feed, [_alert('a1', conf: false, ts: ts)]);
      await dao.upsertAll(feed, [_alert('a1', conf: true, ts: ts)]);

      final all = await dao.getByFeed(feed);
      expect(all, hasLength(1)); // deduped, not duplicated
      expect(all.first.conf, isTrue); // replaced with the newer row
    },
  );

  test(
    'getByFeed filters by conf, orders newest-first, and paginates',
    () async {
      const dao = AlertCacheDao();
      const feed = 'worker:u1';

      await dao.upsertAll(feed, [
        _alert('old', conf: true, ts: DateTime(2026, 1, 1)),
        _alert('mid', conf: true, ts: DateTime(2026, 1, 2)),
        _alert('new', conf: true, ts: DateTime(2026, 1, 3)),
        _alert('active', conf: false, ts: DateTime(2026, 1, 4)),
      ]);

      final history = await dao.getByFeed(feed, conf: true);
      expect(history.map((a) => a.alertId).toList(), ['new', 'mid', 'old']);

      final page1 = await dao.getByFeed(feed, conf: true, limit: 2);
      expect(page1.map((a) => a.alertId).toList(), ['new', 'mid']);

      final page2 = await dao.getByFeed(feed, conf: true, limit: 2, offset: 2);
      expect(page2.map((a) => a.alertId).toList(), ['old']);

      expect(await dao.countByFeed(feed, conf: true), 3);
      expect(await dao.countByFeed(feed), 4);
    },
  );

  test('newestTimestamp returns the max and feeds stay isolated', () async {
    const dao = AlertCacheDao();

    // Same alertId under two feeds → cached independently (composite PK).
    await dao.upsertAll('worker:u1', [_alert('a', ts: DateTime(2026, 1, 5))]);
    await dao.upsertAll('officer:ppe:known', [
      _alert('a', ts: DateTime(2026, 6, 1)),
    ]);

    expect(await dao.countByFeed('worker:u1'), 1);
    expect(await dao.countByFeed('officer:ppe:known'), 1);
    expect(await dao.newestTimestamp('worker:u1'), DateTime(2026, 1, 5));
    expect(await dao.newestTimestamp('nope'), isNull);
  });

  test('clearFeed removes only the given feed', () async {
    const dao = AlertCacheDao();
    await dao.upsertAll('worker:u1', [_alert('a', ts: DateTime(2026, 1, 1))]);
    await dao.upsertAll('worker:u2', [_alert('b', ts: DateTime(2026, 1, 1))]);

    await dao.clearFeed('worker:u1');

    expect(await dao.countByFeed('worker:u1'), 0);
    expect(await dao.countByFeed('worker:u2'), 1);
  });
}
