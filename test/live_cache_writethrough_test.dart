import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:final_project/core/database/app_database.dart';
import 'package:final_project/features/safety_alerts/cubit/alerts_notifier.dart';
import 'package:final_project/features/safety_alerts/cubit/officer_alerts_cubit.dart';
import 'package:final_project/features/safety_alerts/data/alert_cache_dao.dart';
import 'package:final_project/features/safety_alerts/data/alert_model.dart';
import 'package:final_project/features/safety_alerts/data/alerts_repository.dart';

/// WI-4d — a live alert arriving over the WebSocket is written through to the
/// cache, so it survives a background/foreground toggle or a screen re-entry.
///
/// The `assignWorker` write-through can't be unit-tested here: it calls the
/// real static `AlertsService.assignWorkerToAlert` HTTP method, which throws
/// offline before the cache write is reached. It is verified by inspection.
class _FakeWorkerRepo extends AlertsRepository {
  _FakeWorkerRepo(this.result);
  final List<AlertModel> result;

  @override
  Future<List<AlertModel>> getUnifiedWorkerAlerts({
    required String userId,
    required String token,
  }) async => result;
}

class _FakeOfficerRepo extends AlertsRepository {
  _FakeOfficerRepo(this.result);
  final List<AlertModel> result;

  @override
  Future<AggregatedResult> getUnifiedAlerts({
    required String token,
    required int page,
    required int limit,
    required AlertFilterMode filterMode,
    required AlertTypeFilter typeFilter,
  }) async => AggregatedResult(alerts: result, hasReachedMax: true);
}

AlertModel _alert(String id, {DateTime? ts}) => AlertModel(
  alertId: id,
  type: AlertType.ppe,
  rawType: 'PPE',
  name: 'n-$id',
  timestamp: ts ?? DateTime(2026, 1, 1),
  conf: false,
  message: 'm-$id',
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    AppDatabase.debugPathOverride = inMemoryDatabasePath;
    await AppDatabase.close();
  });

  tearDown(() async {
    await AppDatabase.close();
  });

  test(
    'worker pushRealTimeAlert writes the live alert through to cache',
    () async {
      final notifier = AlertsNotifier(repository: _FakeWorkerRepo([]));
      addTearDown(notifier.dispose);

      // loadAlerts sets the feed scope (worker:u1) used by the write-through.
      await notifier.loadAlerts(token: 't', userId: 'u1');
      notifier.pushRealTimeAlert(_alert('live1', ts: DateTime(2026, 2, 2)));

      // The write-through is fire-and-forget; drain the queue before asserting.
      await pumpEventQueue();

      final cached = await const AlertCacheDao().getByFeed('worker:u1');
      expect(cached.map((a) => a.alertId), contains('live1'));
    },
  );

  test(
    'officer pushLiveAlert writes the live alert through to cache',
    () async {
      final cubit = OfficerAlertsCubit(
        repository: _FakeOfficerRepo([_alert('a1')]),
      );
      addTearDown(cubit.close);

      // Load page 1 so the cubit is in the Loaded state (pushLiveAlert no-ops
      // otherwise) and the feed is officer:all:all.
      await cubit.loadAlerts(token: 't');
      cubit.pushLiveAlert(_alert('live2', ts: DateTime(2026, 2, 2)));

      await pumpEventQueue();

      final cached = await const AlertCacheDao().getByFeed('officer:all:all');
      expect(cached.map((a) => a.alertId), contains('live2'));
    },
  );
}
