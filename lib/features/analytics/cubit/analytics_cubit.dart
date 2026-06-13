import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/analytics_model.dart';
import '../data/analytics_service.dart';
import '../../safety_alerts/data/alert_model.dart';
import '../../safety_alerts/data/alerts_repository.dart';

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
  AnalyticsCubit() : super(const AnalyticsInitial());

  Future<void> loadAnalytics({required String token}) async {
    emit(const AnalyticsLoading());

    try {
      // Fetch both endpoints concurrently. Alerts failure is non-fatal.
      final results = await Future.wait([
        AnalyticsService.fetchDashboardStats(token: token),
        _fetchRecentEvents(token: token),
      ]);

      final stats        = results[0] as OfficerDashboardStats;
      final recentEvents = results[1] as List<AlertModel>;

      emit(AnalyticsLoaded(stats: stats, recentEvents: recentEvents));
    } catch (e) {
      debugPrint('AnalyticsCubit.loadAnalytics error: $e');
      emit(const AnalyticsError(
        'خطأ في تحميل بيانات التحليلات. تحقق من اتصالك بالإنترنت.',
      ));
    }
  }

  /// Switches the chart between daily / weekly / monthly WITHOUT re-fetching.
  void setChartPeriod(ChartPeriod period) {
    final current = state;
    if (current is AnalyticsLoaded) {
      emit(current.copyWith(chartPeriod: period));
    }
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
