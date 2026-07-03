import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:final_project/core/database/app_database.dart';
import 'package:final_project/core/database/key_value_cache_dao.dart';
import 'package:final_project/features/analytics/cubit/analytics_cubit.dart';
import 'package:final_project/features/analytics/data/analytics_model.dart';
import 'package:final_project/features/safety_alerts/data/alert_model.dart';

OfficerDashboardStats _stats({int falls = 3}) => OfficerDashboardStats(
  totalFalls: falls,
  totalPPE: 5,
  totalZone: 2,
  topAlertUser: 'ali',
  busiestDay: 'Sunday',
  mostFrequentType: 'PPE',
  userAlertsSummary: const [
    UserAlertSummary(username: 'ali', count: 8),
    UserAlertSummary(username: 'wesam', count: 1),
  ],
  dailyStats: const [StatDataPoint(label: 'Sat', count: 2)],
  weeklyStats: const [StatDataPoint(label: 'W1', count: 9)],
  monthlyStats: const [StatDataPoint(label: 'Jan', count: 40)],
);

AlertModel _event(String id) => AlertModel(
  alertId: id,
  type: AlertType.ppe,
  rawType: 'PPE',
  name: 'n-$id',
  timestamp: DateTime(2026, 1, 1),
  conf: false,
  message: 'm-$id',
);

/// Fetch seams that either return fixed data or throw to simulate offline.
Future<OfficerDashboardStats> Function({required String token}) _statsFetcher(
  OfficerDashboardStats value, {
  bool fail = false,
}) {
  return ({required String token}) async {
    if (fail) throw Exception('offline');
    return value;
  };
}

Future<List<AlertModel>> Function({required String token}) _eventsFetcher(
  List<AlertModel> value, {
  bool fail = false,
}) {
  return ({required String token}) async {
    if (fail) throw Exception('offline');
    return value;
  };
}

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

  test('OfficerDashboardStats.toJson round-trips through fromJson', () {
    final original = _stats();
    final restored = OfficerDashboardStats.fromJson(original.toJson());

    expect(restored.totalFalls, 3);
    expect(restored.totalPPE, 5);
    expect(restored.totalZone, 2);
    expect(restored.topAlertUser, 'ali');
    expect(restored.busiestDay, 'Sunday');
    expect(restored.mostFrequentType, 'PPE');
    expect(restored.userAlertsSummary.map((u) => u.username).toList(), [
      'ali',
      'wesam',
    ]);
    expect(restored.userAlertsSummary.first.count, 8);
    expect(restored.dailyStats.single.label, 'Sat');
    expect(restored.weeklyStats.single.count, 9);
    expect(restored.monthlyStats.single.label, 'Jan');
  });

  test('first load emits Loaded and populates the analytics cache', () async {
    final cubit = AnalyticsCubit(
      fetchStats: _statsFetcher(_stats()),
      fetchEvents: _eventsFetcher([_event('a1')]),
    );
    addTearDown(cubit.close);
    final states = <AnalyticsState>[];
    final sub = cubit.stream.listen(states.add);

    await cubit.loadAnalytics(token: 't');
    await _flush();
    await sub.cancel();

    expect(cubit.state, isA<AnalyticsLoaded>());
    expect((cubit.state as AnalyticsLoaded).stats.totalFalls, 3);
    expect((cubit.state as AnalyticsLoaded).recentEvents.single.alertId, 'a1');
    expect(states.whereType<AnalyticsLoading>(), isNotEmpty); // cold → spinner
    expect(await const KeyValueCacheDao().get(kAnalyticsCacheKey), isNotNull);
  });

  test('re-entry is cache-first and survives an offline refresh', () async {
    // Seed the cache with a successful first load.
    final seed = AnalyticsCubit(
      fetchStats: _statsFetcher(_stats(falls: 7)),
      fetchEvents: _eventsFetcher([_event('a1')]),
    );
    await seed.loadAnalytics(token: 't');
    await seed.close();

    // Re-entry with the network down.
    final offline = AnalyticsCubit(
      fetchStats: _statsFetcher(_stats(), fail: true),
      fetchEvents: _eventsFetcher([], fail: true),
    );
    addTearDown(offline.close);
    final states = <AnalyticsState>[];
    final sub = offline.stream.listen(states.add);

    await offline.loadAnalytics(token: 't');
    await _flush();
    await sub.cancel();

    expect(offline.state, isA<AnalyticsLoaded>());
    expect(
      (offline.state as AnalyticsLoaded).stats.totalFalls,
      7,
    ); // from cache
    expect(states.whereType<AnalyticsLoading>(), isEmpty); // no spinner
    expect(states.whereType<AnalyticsError>(), isEmpty); // no error offline
  });

  test('cold cache offline emits Loading then Error', () async {
    final offline = AnalyticsCubit(
      fetchStats: _statsFetcher(_stats(), fail: true),
      fetchEvents: _eventsFetcher([], fail: true),
    );
    addTearDown(offline.close);
    final states = <AnalyticsState>[];
    final sub = offline.stream.listen(states.add);

    await offline.loadAnalytics(token: 't');
    await _flush();
    await sub.cancel();

    expect(states.whereType<AnalyticsLoading>(), isNotEmpty);
    expect(offline.state, isA<AnalyticsError>());
  });
}
