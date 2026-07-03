import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/database/key_value_cache_dao.dart';
import '../data/analytics_model.dart';
import '../data/analytics_service.dart';
import '../../safety_alerts/data/alert_model.dart';
import '../../safety_alerts/data/alerts_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Injectable fetch seams (default to the real static services)
// ─────────────────────────────────────────────────────────────────────────────

typedef StatsFetcher =
    Future<OfficerDashboardStats> Function({required String token});
typedef EventsFetcher =
    Future<List<AlertModel>> Function({required String token});

/// Cache key for the officer analytics dashboard blob.
const String kAnalyticsCacheKey = 'analytics:officer';

// ─────────────────────────────────────────────────────────────────────────────
//  Chart Period Enum
// ─────────────────────────────────────────────────────────────────────────────

/// The time window shown in the Alerts Trend chart.
enum ChartPeriod { daily, weekly, monthly }

// ─────────────────────────────────────────────────────────────────────────────
//  States
// ─────────────────────────────────────────────────────────────────────────────

abstract class AnalyticsState {
  const AnalyticsState();
}

class AnalyticsInitial extends AnalyticsState {
  const AnalyticsInitial();
}

class AnalyticsLoading extends AnalyticsState {
  const AnalyticsLoading();
}

class AnalyticsLoaded extends AnalyticsState {
  /// Stats from GET /api/dashboard/officerDashboard
  final OfficerDashboardStats stats;

  /// The two most-recent alerts (sorted newest-first).
  /// Empty list = no alerts available (show fallback message in UI).
  final List<AlertModel> recentEvents;

  /// Currently selected chart period.
  final ChartPeriod chartPeriod;

  const AnalyticsLoaded({
    required this.stats,
    required this.recentEvents,
    this.chartPeriod = ChartPeriod.daily,
  });

  /// Helper — returns the stat points matching the current [chartPeriod].
  List<StatDataPoint> get activeChartData {
    switch (chartPeriod) {
      case ChartPeriod.daily:
        return stats.dailyStats;
      case ChartPeriod.weekly:
        return stats.weeklyStats;
      case ChartPeriod.monthly:
        return stats.monthlyStats;
    }
  }

  /// Creates a copy with a different [chartPeriod].
  AnalyticsLoaded copyWith({ChartPeriod? chartPeriod}) {
    return AnalyticsLoaded(
      stats: stats,
      recentEvents: recentEvents,
      chartPeriod: chartPeriod ?? this.chartPeriod,
    );
  }
}

class AnalyticsError extends AnalyticsState {
  final String message;
  const AnalyticsError(this.message);
}

// ─────────────────────────────────────────────────────────────────────────────
//  Cubit
// ─────────────────────────────────────────────────────────────────────────────

/// Fetches officer dashboard stats and the two most-recent safety alerts
/// concurrently using [Future.wait], then emits a single [AnalyticsLoaded].
///
/// If the Alerts API fails, stats still display and [recentEvents] is empty.
class AnalyticsCubit extends Cubit<AnalyticsState> {
  /// [cache], [fetchStats] and [fetchEvents] are injectable for tests; each
  /// defaults to the real implementation so `AnalyticsCubit()` is unchanged.
  AnalyticsCubit({
    KeyValueCacheDao? cache,
    StatsFetcher? fetchStats,
    EventsFetcher? fetchEvents,
  }) : _cache = cache ?? const KeyValueCacheDao(),
       _fetchStats = fetchStats ?? AnalyticsService.fetchDashboardStats,
       _fetchEvents = fetchEvents ?? _fetchRecentEvents,
       super(const AnalyticsInitial());

  final KeyValueCacheDao _cache;
  final StatsFetcher _fetchStats;
  final EventsFetcher _fetchEvents;

  /// Selected chart period, tracked so a background refresh can rebuild the
  /// [AnalyticsLoaded] state without dropping the user's chosen tab.
  ChartPeriod _chartPeriod = ChartPeriod.daily;

  /// Cache-first dashboard load (WI-4d):
  ///   1. Paint the cached dashboard instantly (no spinner) when present.
  ///   2. Refresh both endpoints in the background, re-emit, and re-cache.
  ///   3. On failure keep showing cached data — only error on a cold cache.
  Future<void> loadAnalytics({required String token}) async {
    // 1. Cache-first.
    final cached = await _readCache();
    if (cached != null) {
      emit(cached);
    } else {
      emit(const AnalyticsLoading());
    }

    // 2. Background refresh. Both endpoints concurrently; alerts failure is
    //    non-fatal (handled inside _fetchRecentEvents → empty list).
    try {
      final results = await Future.wait([
        _fetchStats(token: token),
        _fetchEvents(token: token),
      ]);

      final stats = results[0] as OfficerDashboardStats;
      final recentEvents = results[1] as List<AlertModel>;

      emit(
        AnalyticsLoaded(
          stats: stats,
          recentEvents: recentEvents,
          chartPeriod: _chartPeriod,
        ),
      );
      await _writeCache(stats, recentEvents);
    } catch (e) {
      debugPrint('AnalyticsCubit.loadAnalytics error: $e');
      // Keep cached data on screen; only surface an error with nothing cached.
      if (state is! AnalyticsLoaded) {
        emit(
          const AnalyticsError(
            'خطأ في تحميل بيانات التحليلات. تحقق من اتصالك بالإنترنت.',
          ),
        );
      }
    }
  }

  /// Switches the chart between daily / weekly / monthly WITHOUT re-fetching.
  void setChartPeriod(ChartPeriod period) {
    _chartPeriod = period;
    final current = state;
    if (current is AnalyticsLoaded) {
      emit(current.copyWith(chartPeriod: period));
    }
  }

  // ── Cache (de)serialization ─────────────────────────────────────────────

  /// Reads and decodes the cached dashboard, or null if absent/corrupt.
  Future<AnalyticsLoaded?> _readCache() async {
    final raw = await _cache.get(kAnalyticsCacheKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final stats = OfficerDashboardStats.fromJson(
        decoded['stats'] as Map<String, dynamic>,
      );
      final events = (decoded['recentEvents'] as List<dynamic>)
          .map((e) => AlertModel.fromMap((e as Map).cast<String, Object?>()))
          .toList();
      return AnalyticsLoaded(
        stats: stats,
        recentEvents: events,
        chartPeriod: _chartPeriod,
      );
    } catch (e) {
      debugPrint('AnalyticsCubit._readCache decode error: $e');
      return null;
    }
  }

  /// Serializes the dashboard to the KV cache for instant next-entry paint.
  Future<void> _writeCache(
    OfficerDashboardStats stats,
    List<AlertModel> recentEvents,
  ) async {
    final payload = jsonEncode({
      'stats': stats.toJson(),
      'recentEvents': recentEvents.map((e) => e.toMap()).toList(),
    });
    await _cache.put(kAnalyticsCacheKey, payload);
  }

  /// Fetches all officer alerts via the aggregator, sorts newest-first,
  /// and returns the first 2.
  /// Returns an empty list on any error so the dashboard can still load.
  static Future<List<AlertModel>> _fetchRecentEvents({
    required String token,
  }) async {
    try {
      const repo = AlertsRepository();
      final result = await repo.getUnifiedAlerts(
        token: token,
        page: 1,
        limit: 5, // Small limit — we only need the 2 most recent
        filterMode: AlertFilterMode.all,
        typeFilter: AlertTypeFilter.all,
      );
      // Already sorted newest-first by the repository; take the first two.
      return result.alerts.take(2).toList();
    } catch (e) {
      debugPrint('AnalyticsCubit._fetchRecentEvents error (non-fatal): $e');
      return [];
    }
  }
}
