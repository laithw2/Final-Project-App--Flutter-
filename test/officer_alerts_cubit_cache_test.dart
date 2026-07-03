import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:final_project/core/database/app_database.dart';
import 'package:final_project/features/safety_alerts/cubit/officer_alerts_cubit.dart';
import 'package:final_project/features/safety_alerts/data/alert_cache_dao.dart';
import 'package:final_project/features/safety_alerts/data/alert_model.dart';
import 'package:final_project/features/safety_alerts/data/alerts_repository.dart';

/// Fake officer repository — returns a fixed aggregated result, or fails to
/// simulate offline. `_loadPage1`/`fetchMoreAlerts` use only `getUnifiedAlerts`.
class _FakeOfficerRepo extends AlertsRepository {
  _FakeOfficerRepo(this.result, {this.fail = false});
  final List<AlertModel> result;
  final bool fail;

  @override
  Future<AggregatedResult> getUnifiedAlerts({
    required String token,
    required int page,
    required int limit,
    required AlertFilterMode filterMode,
    required AlertTypeFilter typeFilter,
  }) async {
    if (fail) throw Exception('offline');
    return AggregatedResult(alerts: result, hasReachedMax: true);
  }
}

AlertModel _alert(String id, {required DateTime ts}) => AlertModel(
  alertId: id,
  type: AlertType.ppe,
  rawType: 'PPE',
  name: 'n-$id',
  timestamp: ts,
  conf: false,
  message: 'm-$id',
);

/// Drains the microtask/event queue so buffered Cubit stream events arrive.
Future<void> _flush() => Future<void>.delayed(Duration.zero);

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
    'first load emits Loaded and populates the officer:all:all feed',
    () async {
      final cubit = OfficerAlertsCubit(
        repository: _FakeOfficerRepo([
          _alert('a1', ts: DateTime(2026, 1, 2)),
          _alert('a2', ts: DateTime(2026, 1, 1)),
        ]),
      );
      addTearDown(cubit.close);
      final states = <OfficerAlertsState>[];
      final sub = cubit.stream.listen(states.add);

      await cubit.loadAlerts(token: 't');
      await _flush();
      await sub.cancel();

      expect(cubit.state, isA<OfficerAlertsLoaded>());
      expect(
        (cubit.state as OfficerAlertsLoaded).alerts
            .map((a) => a.alertId)
            .toList(),
        ['a1', 'a2'],
      );
      expect(
        states.whereType<OfficerAlertsLoading>(),
        isNotEmpty,
      ); // cold → spinner
      expect(await const AlertCacheDao().countByFeed('officer:all:all'), 2);
    },
  );

  test('re-entry is cache-first and survives an offline refresh', () async {
    // Seed the cache with a successful first load.
    final seed = OfficerAlertsCubit(
      repository: _FakeOfficerRepo([
        _alert('a1', ts: DateTime(2026, 1, 2)),
        _alert('a2', ts: DateTime(2026, 1, 1)),
      ]),
    );
    await seed.loadAlerts(token: 't');
    await seed.close();

    // Re-entry with the network down.
    final offline = OfficerAlertsCubit(
      repository: _FakeOfficerRepo([], fail: true),
    );
    addTearDown(offline.close);
    final states = <OfficerAlertsState>[];
    final sub = offline.stream.listen(states.add);

    await offline.loadAlerts(token: 't');
    await _flush();
    await sub.cancel();

    expect(offline.state, isA<OfficerAlertsLoaded>());
    expect((offline.state as OfficerAlertsLoaded).alerts.length, 2);
    expect(states.whereType<OfficerAlertsLoading>(), isEmpty); // no spinner
    expect(states.whereType<OfficerAlertsError>(), isEmpty); // no error offline
  });

  test('cold cache offline emits Loading then Error', () async {
    final offline = OfficerAlertsCubit(
      repository: _FakeOfficerRepo([], fail: true),
    );
    addTearDown(offline.close);
    final states = <OfficerAlertsState>[];
    final sub = offline.stream.listen(states.add);

    await offline.loadAlerts(token: 't');
    await _flush();
    await sub.cancel();

    expect(states.whereType<OfficerAlertsLoading>(), isNotEmpty);
    expect(offline.state, isA<OfficerAlertsError>());
  });
}
