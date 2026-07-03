import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:final_project/core/database/app_database.dart';
import 'package:final_project/features/safety_alerts/cubit/alerts_notifier.dart';
import 'package:final_project/features/safety_alerts/data/alert_cache_dao.dart';
import 'package:final_project/features/safety_alerts/data/alert_model.dart';
import 'package:final_project/features/safety_alerts/data/alerts_repository.dart';

/// Fake worker repository — returns a fixed list, or fails to simulate offline.
/// `loadAlerts` uses only `getUnifiedWorkerAlerts`, so overriding it is enough.
class _FakeWorkerRepo extends AlertsRepository {
  _FakeWorkerRepo(this.result, {this.fail = false});
  final List<AlertModel> result;
  final bool fail;

  @override
  Future<List<AlertModel>> getUnifiedWorkerAlerts({
    required String userId,
    required String token,
  }) async {
    if (fail) throw Exception('offline');
    return result;
  }
}

AlertModel _alert(String id, {bool conf = false, required DateTime ts}) {
  return AlertModel(
    alertId: id,
    type: AlertType.ppe,
    rawType: 'PPE',
    name: 'w-$id',
    timestamp: ts,
    conf: conf,
    message: 'm-$id',
  );
}

void main() {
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

  test(
    'first load fetches the network, renders, and populates the cache',
    () async {
      final notifier = AlertsNotifier(
        repository: _FakeWorkerRepo([
          _alert('a1', conf: false, ts: DateTime(2026, 1, 2)),
          _alert('a2', conf: true, ts: DateTime(2026, 1, 1)),
        ]),
      );
      addTearDown(notifier.dispose);

      await notifier.loadAlerts(token: 't', userId: 'u1');

      expect(notifier.status, AlertsStatus.loaded);
      expect(notifier.activeAlerts.map((a) => a.alertId).toList(), ['a1']);
      expect(notifier.confirmedHistory.map((a) => a.alertId).toList(), ['a2']);
      expect(await const AlertCacheDao().countByFeed('worker:u1'), 2);
    },
  );

  test('re-entry is cache-first and survives an offline refresh', () async {
    // Seed the cache with a first successful load.
    final seed = AlertsNotifier(
      repository: _FakeWorkerRepo([
        _alert('a1', conf: false, ts: DateTime(2026, 1, 2)),
        _alert('a2', conf: true, ts: DateTime(2026, 1, 1)),
      ]),
    );
    await seed.loadAlerts(token: 't', userId: 'u1');
    seed.dispose();

    // Simulate screen re-entry with the network DOWN.
    final offline = AlertsNotifier(repository: _FakeWorkerRepo([], fail: true));
    addTearDown(offline.dispose);
    final seenStatuses = <AlertsStatus>[];
    offline.addListener(() => seenStatuses.add(offline.status));

    await offline.loadAlerts(token: 't', userId: 'u1');

    // Cached data is shown, and the failed refresh does NOT flip to error.
    expect(offline.status, AlertsStatus.loaded);
    expect(offline.activeAlerts.length + offline.confirmedHistory.length, 2);
    // Cache-first means the loading spinner was never shown.
    expect(seenStatuses, isNot(contains(AlertsStatus.loading)));
  });

  test(
    'a cold, empty cache shows the loading state then errors when offline',
    () async {
      final offline = AlertsNotifier(
        repository: _FakeWorkerRepo([], fail: true),
      );
      addTearDown(offline.dispose);
      final seenStatuses = <AlertsStatus>[];
      offline.addListener(() => seenStatuses.add(offline.status));

      await offline.loadAlerts(token: 't', userId: 'u1');

      expect(
        seenStatuses,
        contains(AlertsStatus.loading),
      ); // no cache → spinner
      expect(offline.status, AlertsStatus.error); // nothing to fall back on
    },
  );
}
