import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/analytics_model.dart';
import '../data/analytics_service.dart';
import '../../safety_alerts/data/alert_model.dart';
import '../../safety_alerts/data/alerts_service.dart';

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
  /// Stats from GET /api/dashboard/officer
  final OfficerDashboardStats stats;

  /// The two most-recent alerts from GET /api/Alerts (sorted newest-first).
  /// Empty list = no alerts available (show fallback message in UI).
  final List<AlertModel> recentEvents;

  const AnalyticsLoaded({
    required this.stats,
    required this.recentEvents,
  });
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

  /// Fetches all officer alerts, sorts newest-first, and returns the first 2.
  /// Returns an empty list on any error so the dashboard can still load.
  static Future<List<AlertModel>> _fetchRecentEvents({
    required String token,
  }) async {
    try {
      final all = await AlertsService.fetchOfficerAlerts(token: token);
      // Ensure newest-first order, then take the first two.
      all.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return all.take(2).toList();
    } catch (e) {
      debugPrint('AnalyticsCubit._fetchRecentEvents error (non-fatal): $e');
      return [];
    }
  }
}
